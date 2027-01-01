## Pure display calculations. GET travels with the flight, including a
## checkpoint restore. No test timeout is a flight prediction.
extends RefCounted

const FLIGHT := preload("res://src/mission/mission_guide.gd")
const EVENTS := {
	"liftoff": "Liftoff", "beco": "First-stage cutoff", "seco": "Second-stage cutoff",
	"sep_booster": "Spacecraft separation", "sep_equip": "Adapter separation",
	"retro_1": "Retro ignition · Motor 1", "retro_3": "Retro motor 3",
	"retro_2": "Retro motor 2", "retro_4": "Retro motor 4", "sep_retro": "Retro jettison",
	"entry_interface": "Entry interface", "blackout_start": "Radio blackout", "blackout_end": "Blackout ended",
	"drogue": "Drogue", "emergency_drogue": "Emergency drogue",
	"main": "Main chute", "landing_att": "Landing attitude", "splashdown": "Splashdown",
	"para_jett": "Chute release"
}
## MSC-G-R-65-3, Table 4-I. See reference/incoming/sc4/SOURCE_LOCATORS.md.
const FLOWN_SPLASH_GET := 97 * 3600 + 56 * 60 + 12


static func phase_name(phase: String) -> String:
	return FLIGHT.PHASE_NAMES.get(phase, phase.capitalize())


static func stamp(seconds: float) -> String:
	var s := roundi(absf(seconds))
	return "%s%02d:%02d:%02d" % ["−" if seconds < 0 else "", floori(s / 3600.0), floori(s / 60.0) % 60, s % 60]


static func _due(name: String, at: float) -> String:
	return "%s · %s remaining" % [name, stamp(ceilf(maxf(0.0, at - SimClock.get_seconds)))]


## Descent changes during entry and canopy deployment. Use only an observed
## downward speed, describe the assumption and never advance the checklist.
static func _descent(name: String, target: float) -> String:
	var alt = Bus.get_value("dyn.alt_m")
	var rate = Bus.get_value("dyn.descent_mps")
	if alt == null or alt <= target or rate == null or rate <= 0 or not is_finite(rate):
		return name
	var seconds: float = (alt - target) / rate
	if not is_finite(seconds) or seconds > 3600.0:
		return name
	return "%s\nAbout %s at %.1f m/s descent" % [name, stamp(ceilf(seconds)), rate]


static func _upcoming(rt: SimRuntime, events: Dictionary) -> String:
	var seq := rt.sequencer
	var spec: Dictionary = rt.mission.phases().get(seq.phase, {})
	match seq.phase:
		"prelaunch": return "Liftoff · Crew command"
		"launch":
			for event in ["beco", "seco"]:
				if not seq.fired.has(event):
					return _due(EVENTS[event], spec.events[event])
		"insertion": return "Separate spacecraft · Crew command"
		"orbit_coast": return "Retro preparation · Arm retro power"
		"retro_prep":
			if not seq.fired.has("sep_equip"):
				return "Equipment separation · Crew command"
			if Bus.get_value("seq.auto_retro_armed", false):
				return _due("Auto retrofire", rt.mission.data.retrofire_get_s)
			return "Retrofire · Crew command"
		"retrofire", "abort_retrofire":
			var left = Bus.get_value("seq.jett_retro_remaining_s")
			if left != null and left > 0:
				var cue := _due("JETT RETRO cue", SimClock.get_seconds + left)
				for id in spec.get("events", {}):
					if not seq.fired.has(id) and EVENTS.has(id):
						return _due(EVENTS[id], seq.phase_entry_get + spec.events[id]) + "\n" + cue
				return cue
			return "Jettison retro section · Crew command"
		"coast_to_entry": return _descent("Entry interface · Below %.0f m" % spec.on.lt, spec.on.lt)
		"reentry":
			var active: bool = Bus.get_value("aero.blackout", false)
			if active or not events.has("blackout_end"):
				var cue := "Blackout ends as heating falls" if active else "Radio blackout"
				var heat = Bus.get_value("aero.heating_proxy")
				var limit := float(rt.dynamics.aero.cfg.get("blackout_heating_proxy", 0.0))
				if heat != null and limit > 0.0:
					cue += "\nHeating at %d%% of threshold" % roundi(100.0 * heat / limit)
				return cue
			if FaultInjection.engaged("drogue_circuit"):
				return _descent("Emergency drogue · Watch the 10.6K lamp", 10600.0 * 0.3048)
			return _descent("HI ALT DROGUE · Below 15240 m", 15240.0)
		"chute_descent": return _descent("PARA · Watch the 10.6K lamp", 10600.0 * 0.3048)
		"main_descent", "emergency_main_descent":
			if not seq.fired.has("main"):
				return _due("Main deployment", seq.phase_entry_get + spec.events.main)
			if not Bus.get_value("recovery.main_full_open", false):
				var main: Dictionary = rt.dynamics.aero.cfg.chutes.main
				return _due("Main fully open", seq.fired.main + main.disreef_after_s + main.inflate_s)
			if not seq.fired.has("landing_att"):
				return "Landing attitude · Crew command"
			return _descent("Splashdown", spec.on.lt)
		"splashdown":
			return "Mission complete" if seq.fired.has("para_jett") else "Release chute · Crew command"
	return phase_name(spec.get("next", "Awaiting crew"))


static func timeline(rt: SimRuntime, assist: Node = null) -> String:
	var seq := rt.sequencer
	var events := seq.fired.duplicate()
	if assist:
		events.merge(assist.blackout_events())
	var lines := PackedStringArray([
		"GET %s · %s" % [SimClock.get_display(), phase_name(seq.phase)],
		"Next   " + _upcoming(rt, events),
	])
	if assist and assist.has_method("coast_pending") and assist.coast_pending():
		lines[1] = "Next   " + _due("Retro preparation", assist.coast_until)
	if assist and Bus.get_value("aero.blackout", false):
		lines.append(assist.blackout_status())
	elif events.has("blackout_start") and events.has("blackout_end"):
		lines.append("Blackout duration   " + stamp(events.blackout_end - events.blackout_start))
	var next_get := float(Bus.get_value("seq.next_event_get_s", -1.0))
	# The clock also schedules the retro timer contact when manual firing
	# is selected. In that case ignition is still waiting for the crew.
	var manual_retro: bool = seq.phase == "retro_prep" and not Bus.get_value("seq.auto_retro_armed", false)
	if next_get > SimClock.get_seconds and not manual_retro:
		lines.append("Scheduled event at " + stamp(next_get))
	lines.append("")
	lines.append("Flight log · GET")
	var history: Array = []
	for id in events:
		if EVENTS.has(id) or id.begins_with("abort"):
			history.append(id)
	history.sort_custom(func(a, b): return events[a] < events[b])
	var preset: bool = seq.fired.get("sep_booster", -1) == 0
	for id in history:
		if preset and events[id] == 0:
			continue
		var label: String = EVENTS.get(id, id.capitalize())
		if id == "retro_3" and (FaultInjection.engaged("retro_3_out") or FaultInjection.engaged("retro_3_partial")):
			label += " · No thrust" if FaultInjection.engaged("retro_3_out") else " · Half thrust"
		lines.append("%s   %s" % [stamp(events[id]), label])
	if preset:
		lines.insert(lines.find("Flight log · GET") + 1, "Practice orbit start")
	elif history.is_empty():
		lines.append("Waiting for launch")
	lines.append("")
	lines.append("Remaining milestones")
	var first := true
	for id in EVENTS:
		if id == "emergency_drogue" or events.has(id):
			continue
		if id in ["blackout_start", "blackout_end"] and (seq.fired.has("drogue") or seq.fired.has("emergency_drogue")):
			continue
		if id == "drogue" and seq.fired.has("emergency_drogue"):
			continue
		if seq.fired.has("abort_initiated") and (id in ["beco", "seco", "sep_booster"] or id.begins_with("retro_")):
			continue
		lines.append("• " + EVENTS[id])
		first = false
	if first:
		lines.append("None")
	return "\n".join(lines)


static func range_km(lat: float, lon: float, target: Dictionary) -> float:
	var phi := deg_to_rad(lat)
	var other := deg_to_rad(float(target.lat_deg))
	var delta := deg_to_rad(lon - float(target.lon_deg))
	var h := pow(sin((phi - other) * 0.5), 2) + cos(phi) * cos(other) * pow(sin(delta * 0.5), 2)
	return 2 * (Orbit.RE / 1000.0) * asin(sqrt(clampf(h, 0.0, 1.0)))


static func debrief(rt: SimRuntime, mistakes: Array, alignment: Variant) -> String:
	var evaluation: Node = rt.systems.flight_evaluation
	var stats: Dictionary = evaluation.snapshot()
	var fired := rt.sequencer.fired
	var landed := fired.has("splashdown")
	var lines := PackedStringArray([
		"Flight complete" if fired.has("para_jett") else ("Splashdown" if landed else "Flight in progress"),
		"%.0f / 100 · %s" % [evaluation.calculate_score(), evaluation.calculate_rating()] if landed else "Rating available at splashdown",
		"Duration   " + stamp(stats.total_time_s),
		"Peak load   %.2f g" % stats.max_g,
		"Mean attitude rate   %.2f°/s" % evaluation.get_avg_att_error(),
		"Retro alignment   " + ("%.2f° error" % alignment if alignment != null else "No measurement"),
		"Propellant used",
		"OAMS   %.2f kg     RCS   %.2f kg" % [stats.prop_used_oams_kg, stats.prop_used_rcs_kg],
	])
	if fired.has("retro_1") and Bus.get_value("retro.complete", false):
		var dv := float(Bus.get_value("retro.delta_v_mps", 0.0))
		lines.append("Measured retro Δv   %.1f m/s" % dv)
		if not fired.has("abort_salvo") and (dv < 100 or dv > 112):
			lines.append("Outside the nominal 100–112 m/s band. Motor times below show commands only.")
	if not stats.fault_response_times.is_empty():
		lines.append("Last fault resolved in %.1f s" % stats.fault_response_times.back())
	lines.append("")
	lines.append("Crew review · %d rejected commands" % mistakes.size())
	for note in mistakes:
		lines.append("• " + str(note))
	for note in stats.debrief_notes:
		lines.append("• " + str(note))
	if mistakes.is_empty() and stats.debrief_notes.is_empty():
		lines.append("No recorded issues")
	lines.append("")
	lines.append("Gemini IV comparison · GET")
	var flown: Dictionary = rt.mission.data.retrofire_flown
	for pair in [["retro_1", "Ignition", flown.motor_1_get_s], ["splashdown", "Splashdown", FLOWN_SPLASH_GET]]:
		var actual := stamp(fired[pair[0]]) if fired.has(pair[0]) else "Pending"
		lines.append("%s   %s\nGemini IV   %s" % [pair[1], actual, stamp(pair[2])])
	if fired.has("retro_1") and not fired.has("abort_salvo"):
		lines.append("After first ignition · Flight / Gemini IV")
		for n in [3, 2, 4]:
			var id := "retro_%d" % n
			var actual := "%.1f s" % (fired[id] - fired.retro_1) if fired.has(id) else "Pending"
			lines.append("Motor %d   %s / %.1f s" % [n, actual, flown["motor_%d_get_s" % n] - flown.motor_1_get_s])
	if fired.has("sep_retro") and fired.has("retro_1"):
		lines.append("Jettison after ignition   %.1f s\nGemini IV   %.1f s" % [fired.sep_retro - fired.retro_1, flown.sep_retro_s])
	if landed and Bus.get_value("dyn.lat_deg") != null and Bus.get_value("dyn.lon_deg") != null:
		var lat := float(Bus.get_value("dyn.lat_deg"))
		var lon := float(Bus.get_value("dyn.lon_deg"))
		var target: Dictionary = rt.mission.data.landing_target
		lines.append("Landing   %.2f°, %.2f°" % [lat, lon])
		lines.append("%.1f km from reference (%.2f°, %.2f°)" % [range_km(lat, lon, target), target.lat_deg, target.lon_deg])
	lines.append("Practice flights can have a shorter orbit and a different ground track.")
	return "\n".join(lines)
