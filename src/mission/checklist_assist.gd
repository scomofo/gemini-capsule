## Read-only crew guidance over procedure data. Observes controls and simulation
## conditions; never runs ProcedureRunner actions or writes command/truth state.
extends Node

signal changed
## The mission owns the effects. Only an explicit Continue on a designated
## training step can request one, and the bus must confirm it before advancing.
signal training_requested(step_data: Dictionary)

const TITLES := {
	"TUTORIAL-FIRST-RUN": "Cockpit familiarization",
	"G4-PRELAUNCH-POWER-001": "Prelaunch power",
	"G4-LAUNCH-INSERTION-001": "Launch and insertion",
	"G4-ORBIT-ACE-RATECMD-001": "Orbit attitude control",
	"G4-RETRO-PREP-001": "Retro preparation",
	"G4-RETRO-FIRE-001": "Retrofire",
	"G4-ENTRY-CHUTE-001": "Entry and parachutes",
	"G4-ENTRY-ZERO-LIFT-001": "Manual zero-lift entry",
	"G4-OXYGEN-HIGH-RATE-CHECK-001": "Oxygen high-rate check",
	"G4-ELEC-BREAKER-PROTECT-001": "Breaker protection check",
	"G4-COMPUTER-ORBIT-ADJUST-001": "Computer orbit adjustment",
}
const CHANNEL_NAMES := {
	"mission.phase": "mission phase",
	"elec.bus.main.volts": "main bus voltage",
	"elec.bus.main.powered": "main bus powered",
	"elec.bus.common_control.powered": "Common Control power",
	"elec.bus.oams_squib_2.powered": "squib bus 2 powered",
	"elec.load.suit_fan.powered": "suit fan powered",
	"ecs.equipment_disconnect": "suit fan disconnected",
	"ecs.o2.disconnect_latched": "oxygen disconnect latched",
	"ecs.o2.high_rate_open": "high-rate oxygen valve open",
	"ecs.suit.recirculation_open": "suit recirculation valve open",
	"elec.bus.oams_squib_1.powered": "squib bus 1 powered",
	"elec.load.ace.powered": "attitude electronics powered",
	"elec.load.instr.powered": "instruments powered",
	"elec.load.computer.powered": "computer powered",
	"guid.comp.output_valid": "orbit adjustment available",
	"ace.active": "attitude control active",
	"guid.retro_att_ok": "retro attitude reached",
	"guid.att_error_deg": "retro attitude error",
	"guid.rate.pitch": "pitch rate",
	"guid.rate.roll": "roll rate",
	"guid.rate.yaw": "yaw rate",
	"seq.rcs_activated": "RCS activated",
	"seq.retro_bias_selected": "retro attitude reference selected",
	"seq.config": "spacecraft configuration",
	"seq.cmd.sep_spcft": "spacecraft separation command accepted",
	"seq.ind.jett_retro": "JETT RETRO light",
	"seq.ind.10_6k": "10.6K parachute cue",
	"seq.ind.40k": "40K altitude cue",
	"dyn.alt_m": "altitude",
	"dyn.speed_mps": "speed",
	"dyn.accel_g": "acceleration",
	"dyn.landed": "splashdown confirmed",
	"aero.blackout": "radio blackout",
	"retro.motor.retro_1.on": "retro motor 1 firing",
	"retro.complete": "retro burn complete",
	"retro.delta_v_mps": "retro velocity change",
	"prop.oams.qty_kg": "OAMS propellant remaining",
	"recovery.main": "main parachute deployed",
	"recovery.landing_att": "landing attitude established",
	"recovery.splashdown_get_s": "splashdown mission time",
	"present.menu.visible": "wrist menu open",
}
const EVENT_NAMES := {
	"liftoff": "liftoff", "beco": "first-stage engine cutoff", "seco": "second-stage engine cutoff",
	"sep_booster": "spacecraft separated from booster", "sep_oams_line": "OAMS lines separated",
	"sep_elec": "electrical connections separated", "sep_equip": "equipment adapter separated",
	"sep_retro": "retro section separated", "para_jett": "parachute jettisoned",
}

var proc: Dictionary = {}
var path: String = ""
var layout: CockpitLayout
var step: int = 0  # Next step, zero based; completion is exactly steps.size().
var enabled: bool = true:
	set(value):
		if enabled == value:
			return
		enabled = value
		if is_node_ready():
			# A disabled guide observes no actions. Resume starts a fresh
			# observation window rather than reusing stale edges or holds.
			_enter_step()
			_publish()

const PHASE_NAMES := {
	"prelaunch": "Prelaunch", "launch": "Launch", "insertion": "Orbital insertion",
	"orbit_coast": "Orbital coast", "retro_prep": "Retro preparation", "retrofire": "Retrofire",
	"coast_to_entry": "Coast to re-entry", "reentry": "Re-entry",
	"chute_descent": "Drogue descent", "main_descent": "Main parachute descent", "splashdown": "Splashdown",
}

var _rows: Dictionary = {}
var _entered_step: int = -1
var _elapsed: float = 0.0
var _start_altitude: Variant
var _blackout_start_get: Variant
var _phases: Dictionary = {}
var _aero: Dictionary = {}
var _hand_held: float = 0.0
var _hand_hold_met := false
var _press_seen := false
var _released_since_entry := false
var _preconditions_met := false
var _published: Dictionary = {}


func configure_waits(mission: Mission, aero_config: Dictionary) -> void:
	_phases = mission.phases()
	_aero = aero_config


func _ready() -> void:
	_ensure_layout()
	Bus.value_changed.connect(_on_bus_value_changed)
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)
	if Bus.value_changed.is_connected(_on_bus_value_changed):
		Bus.value_changed.disconnect(_on_bus_value_changed)


func _ensure_layout() -> void:
	if layout == null:
		layout = CockpitLayout.load_default()
	if _rows.is_empty():
		for row in layout.rows:
			_rows[row["id"]] = row


func load(file_path: String) -> void:
	path = file_path
	load_data(ProcedureRunner.load_json(path))


## Also useful for a caller's in-memory guide; this does not execute its actions.
func load_data(data: Dictionary) -> void:
	_ensure_layout()
	proc = data.duplicate(true)
	_blackout_start_get = null
	step = 0
	# When reopening a running exercise (including F9), resume at the active
	# fault. Replaying its setup could require resetting a still-tripped breaker.
	if proc.get("training", false):
		var steps: Array = proc.get("steps", [])
		for i in steps.size():
			if steps[i].get("action") == "inject_fault" and _satisfied(steps[i]):
				step = i
				break
	_preconditions_met = false
	_enter_step()
	_check_preconditions()
	_publish()


func current() -> Dictionary:
	var steps: Array = proc.get("steps", [])
	return steps[step] if step >= 0 and step < steps.size() else {}


func title() -> String:
	return str(proc.get("title", TITLES.get(proc.get("id", ""), _humanize(str(proc.get("id", "Checklist"))))))


func warning() -> String:
	if proc.is_empty() or _preconditions_met:
		return ""
	for condition in proc.get("preconditions", []):
		if not _condition_holds(condition):
			if condition.get("expect", "") == "phase" and condition.has("equals"):
				var required := str(condition["equals"])
				var actual := str(Bus.get_value("mission.phase", "unknown"))
				return "Before starting: this checklist needs %s; current phase is %s." % [
					PHASE_NAMES.get(required, _humanize(required)), PHASE_NAMES.get(actual, _humanize(actual))]
			return "Before starting: " + describe_step(condition)
	return ""


func status() -> String:
	if proc.is_empty(): return "empty"
	if not enabled: return "disabled"
	if not warning().is_empty(): return "blocked"
	if current().is_empty(): return "complete"
	var action := str(current().get("action", ""))
	if action == "note": return "note"
	if _training_step(current()):
		return "action" if can_acknowledge() else "waiting"
	if action in ["set_channel", "load_checkpoint"]: return "blocked"
	if action in ["wait_until", "advance_time", "inject_mission_event"] or current().has("expect"):
		return "waiting"
	if action not in ["set_control", "press_control", "pull_control", "pull_breaker", "push_breaker", "set_hand_controller"]:
		return "blocked"
	return "action"


func progress() -> Dictionary:
	var total: int = proc.get("steps", []).size()
	return {"current": mini(step + 1, total), "completed": clampi(step, 0, total),
		"total": total, "done": not proc.is_empty() and step >= total, "warning": warning()}


func get_rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var steps: Array = proc.get("steps", [])
	for i in steps.size():
		result.append({"index": i, "number": i + 1, "text": describe_step(steps[i]),
			"target": _control_target(steps[i]), "action": steps[i].get("action", "expect"),
			"state": "completed" if i < step else ("current" if i == step else "upcoming")})
	return result


func _training_step(st: Dictionary) -> bool:
	return proc.get("training", false) and st.get("action") in ["inject_fault", "clear_fault"]


func can_acknowledge() -> bool:
	if not enabled or not warning().is_empty():
		return false
	var st := current()
	if _training_step(st):
		return not SimClock.paused and not SimClock.controls_locked() and not _satisfied(st) \
			and not training_requested.get_connections().is_empty()
	return st.get("action", "") == "note"


## Continue cannot bypass a physical check or an unconfirmed training request.
func acknowledge() -> bool:
	if not can_acknowledge():
		return false
	var st := current()
	if _training_step(st):
		training_requested.emit(st.duplicate(true))
		if not _satisfied(st):
			return false
	step += 1
	_enter_step()
	if _training_step(st):
		# Resolve immediate confirmations (e.g. a gauge reset) before a
		# following press/release can arrive between simulation ticks.
		tick(0.0)
	else:
		_publish()
	return true


func _enter_step() -> void:
	step = clampi(step, 0, proc.get("steps", []).size())
	_entered_step = step
	_elapsed = 0.0
	_start_altitude = Bus.get_value("dyn.alt_m")
	_hand_held = 0.0
	_hand_hold_met = false
	_press_seen = false
	var row: Dictionary = _rows.get(current().get("target", ""), {})
	_released_since_entry = not ProcedureRunner._truthy(Bus.get_value(row.get("channel", "")))


func _check_preconditions() -> void:
	if _preconditions_met:
		return
	for condition in proc.get("preconditions", []):
		if not _condition_holds(condition):
			return
	_preconditions_met = true
	_enter_step()


func _on_bus_value_changed(channel: String, value: Variant) -> void:
	# One blackout can span several checklist steps. Only time an onset we saw.
	if channel == "aero.blackout":
		_blackout_start_get = SimClock.get_seconds if value else null
	if not enabled or not _preconditions_met or _entered_step != step:
		return
	var st := current()
	if st.get("action", "") == "set_hand_controller" and st.has("for_s") \
			and not _hand_hold_met and channel.begins_with("ctl.hand_controller."):
		if not _hand_matches(st):
			_hand_held = 0.0
	if st.get("action", "") not in ["press_control", "pull_control"]:
		return
	var row: Dictionary = _rows.get(st.get("target", ""), {})
	if channel != row.get("channel", ""):
		return
	if not ProcedureRunner._truthy(value):
		_released_since_entry = true
	elif _released_since_entry:
		_press_seen = true


func _condition_holds(st: Dictionary) -> bool:
	var channel := "mission.phase" if st.get("expect", "") == "phase" else str(st.get("target", ""))
	# Missing observations are not evidence for an expected false/zero state.
	if not Bus.has_channel(channel):
		return false
	var value: Variant = Bus.get_value(channel)
	if value == null:
		return false
	if st.has("equals"):
		return value == st["equals"]
	if st.has("is_true"):
		return ProcedureRunner._truthy(value) == ProcedureRunner._truthy(st["is_true"])
	if st.has("approx"):
		return absf(float(value) - float(st["approx"])) <= float(st.get("tolerance", 1e-6))
	if st.has("gt"): return float(value) > float(st["gt"])
	if st.has("lt"): return float(value) < float(st["lt"])
	if st.has("between"):
		return float(value) >= float(st["between"][0]) and float(value) <= float(st["between"][1])
	return false


func _hand_matches(st: Dictionary, released: bool = false) -> bool:
	var axes := 0
	for axis in ["pitch", "yaw", "roll"]:
		if not released and not st.has(axis): continue
		axes += 1
		var channel: String = "ctl.hand_controller." + axis
		if not Bus.has_channel(channel): return false
		var wanted := 0.0 if released else float(st[axis])
		if absf(float(Bus.get_value(channel)) - wanted) > 0.025: return false
	return axes > 0


func _satisfied(st: Dictionary) -> bool:
	if _training_step(st):
		if not Bus.has_channel("sim.faults.active"):
			return false
		var active: bool = st.get("target", "") in Bus.get_value("sim.faults.active")
		return active == (st.action == "inject_fault")
	if st.get("action", "") in ["load_checkpoint", "set_channel"]:
		return false
	if (not st.has("action") and st.has("expect")) or st.get("action", "") == "wait_until":
		return _condition_holds(st)
	match st.get("action", ""):
		"set_control":
			var row: Dictionary = _rows.get(st.get("target", ""), {})
			if row.is_empty() or not Bus.has_channel(row["channel"]): return false
			var value: Variant = Bus.get_value(row["channel"])
			var wanted: Variant = st.get("value")
			if wanted is String:
				var params := CockpitLayout.parse_params(row["params"])
				var labels: String = params.get("labels", "")
				var idx: int = labels.split("|").find(wanted) if labels != "" else -1
				if idx < 0 or value == null:
					return false
				# Controls with a values map publish values[position], not the index.
				var values: PackedStringArray = str(params.get("values", "")).split("|", false)
				var expected := int(values[idx]) if idx < values.size() else idx
				return int(value) == expected
			return value == wanted
		"press_control", "pull_control":
			# hold_s is the automation runner's hold. Real pointer clicks use a
			# wall-clock spring return, so an observed fresh edge is the action.
			return _press_seen
		"pull_breaker", "push_breaker":
			var row: Dictionary = _rows.get(st.get("target", ""), {})
			return not row.is_empty() and Bus.has_channel(row["channel"]) \
				and Bus.get_value(row["channel"]) == (st["action"] == "push_breaker")
		"advance_time":
			return _elapsed + 1e-9 >= maxf(0.0, float(st.get("seconds", 0.0)))
		"inject_mission_event":
			return bool(Bus.get_value("mission.event." + str(st.get("event", "")), false))
		"set_hand_controller":
			if st.has("for_s"):
				return _hand_hold_met and _hand_matches(st, true)
			return _hand_matches(st)
		"set_rate_gyro":
			return true   # logical crew action performed by the runner; no placed cockpit node to point at
	return false


func tick(dt: float) -> void:
	if proc.is_empty() or not enabled:
		return
	var entering := _entered_step != step or not _preconditions_met
	if _entered_step != step:
		_enter_step()
	_check_preconditions()
	if not _preconditions_met:
		_publish()
		return
	# The interval leading up to a new step/prerequisite is not its wait time.
	var elapsed_dt := 0.0 if entering else maxf(dt, 0.0)
	_elapsed += elapsed_dt
	var st := current()
	if st.get("action", "") == "set_hand_controller" and st.has("for_s") and not _hand_hold_met:
		_hand_held = _hand_held + elapsed_dt if _hand_matches(st) else 0.0
		_hand_hold_met = _hand_held + 1e-9 >= maxf(0.0, float(st["for_s"]))
	var steps: Array = proc.get("steps", [])
	while step < steps.size() and _satisfied(steps[step]):
		step += 1
		_enter_step()
	_publish()


func _control_target(st: Dictionary) -> String:
	return str(st.get("target", "")) if st.get("action", "") in ["set_control", "press_control", "pull_control", "pull_breaker", "push_breaker"] else ""


## Sampled at the guide's refresh rate. Changing telemetry must not emit
## changed on every physics tick. A procedure timeout is never an event ETA.
func wait_feedback() -> Dictionary:
	if not enabled or not _preconditions_met or _entered_step != step:
		return {}
	var st := current()
	var feedback: Dictionary
	match st.get("action", ""):
		"wait_until":
			feedback = _condition_feedback(st)
			if bool(Bus.get_value("aero.blackout", false)):
				var blackout := "Radio blackout active"
				if _blackout_start_get != null:
					var seconds := floori(SimClock.get_seconds - float(_blackout_start_get) + 1e-9)
					blackout = "Radio blackout · %s elapsed" % _minutes_seconds(maxi(0, seconds))
				feedback.text += "\n" + blackout
		"set_hand_controller":
			if not st.has("for_s") or _hand_hold_met:
				return {}
			feedback = _countdown(float(st.for_s) - _hand_held, _hand_held)
		"advance_time":
			# step_text already includes the remaining seconds.
			var duration := maxf(float(st.get("seconds", 0.0)), SimClock.FIXED_DT)
			feedback = {"text": "", "fraction": _elapsed / duration}
		_:
			return {}
	if SimClock.paused:
		feedback.text = "Paused" if feedback.text.is_empty() else feedback.text + " · Paused"
	return feedback


func _condition_feedback(st: Dictionary) -> Dictionary:
	var target := str(st.get("target", ""))
	var phase: Dictionary = _phases.get(Bus.get_value("mission.phase", ""), {})
	var transition: Dictionary = phase.get("on", {})
	if st.get("expect") == "phase" and phase.get("next") == st.get("equals"):
		if transition.has("get_s"):
			return _countdown(float(transition.get_s) - SimClock.get_seconds, _elapsed)
		if transition.get("channel") == "dyn.alt_m" and transition.has("lt"):
			return _altitude_feedback(float(transition.lt))
	match target:
		"mission.event.beco":
			if st.get("is_true", false) and phase.get("events", {}).has("beco"):
				return _countdown(float(phase.events.beco) - SimClock.get_seconds, _elapsed)
		"seq.ind.jett_retro":
			var remaining = Bus.get_value("seq.jett_retro_remaining_s")
			if remaining != null:
				return _countdown(remaining, _elapsed)
		"recovery.main_full_open":
			var fired = Bus.get_value("mission.event_get.main")
			if fired != null and _aero.has("chutes"):
				var main: Dictionary = _aero.chutes.main
				var opens := float(fired) + float(main.disreef_after_s) + float(main.inflate_s)
				return _countdown(opens - SimClock.get_seconds, _elapsed)
		"aero.blackout":
			var heat = Bus.get_value("aero.heating_proxy")
			var threshold := float(_aero.get("blackout_heating_proxy", 0.0))
			if heat != null and st.get("is_true", false) and threshold > 0.0:
				var fraction := clampf(float(heat) / threshold, 0.0, 1.0)
				return {"text": "Heating at %d%% of threshold" % floori(fraction * 100.0), "fraction": fraction}
		"dyn.alt_m":
			if st.has("lt"):
				return _altitude_feedback(float(st.lt))
		"dyn.accel_g":
			var accel = Bus.get_value(target)
			if accel != null and float(st.get("gt", 0.0)) > 0.0:
				return {"text": "Acceleration %.3f g" % accel,
					"fraction": clampf(float(accel) / float(st.gt), 0.0, 1.0)}
		"guid.retro_att_ok":
			var error = Bus.get_value("guid.att_error_deg")
			if error != null:
				return {"text": "Attitude error %.1f°" % error}
		"guid.rate.roll":
			var roll = Bus.get_value(target)
			if roll != null:
				return {"text": "Roll rate %.1f°/s" % roll}
		"retro.complete":
			var delta_v = Bus.get_value("retro.delta_v_mps")
			if delta_v != null:
				return {"text": "Velocity change %.1f m/s" % delta_v}
	return _elapsed_feedback()


func _elapsed_feedback() -> Dictionary:
	return {"text": "%s elapsed" % _minutes_seconds(floori(_elapsed + 1e-9))}


func _altitude_feedback(goal: float) -> Dictionary:
	var altitude = Bus.get_value("dyn.alt_m")
	if altitude == null:
		return _elapsed_feedback()
	var result := {"text": "Altitude %.0f m · %.0f m to go" % [altitude, maxf(0.0, float(altitude) - goal)]}
	if _start_altitude != null and _start_altitude > goal:
		result.fraction = clampf(inverse_lerp(_start_altitude, goal, altitude), 0.0, 1.0)
	return result


func _countdown(remaining: float, elapsed: float) -> Dictionary:
	if remaining <= 1e-9:
		return _elapsed_feedback()
	return {"text": "%s remaining" % _minutes_seconds(ceili(remaining - 1e-9)),
		"fraction": elapsed / (elapsed + remaining)}


func _minutes_seconds(seconds: int) -> String:
	return "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]


func step_text(index: int = -1) -> String:
	if index < 0 or index == step:
		if not warning().is_empty(): return warning()
		var st := current()
		if st.is_empty(): return "Checklist complete." if not proc.is_empty() else "Choose a checklist."
		if _training_step(st) and (SimClock.paused or SimClock.controls_locked()):
			return "Resume at 1× or 10× to run the training step."
		if st.get("action", "") == "set_hand_controller" and _hand_hold_met:
			return "Release the hand controller to neutral."
		if st.get("action", "") == "advance_time":
			return "%s (%d s remaining)" % [describe_step(st), ceili(maxf(0.0, float(st.get("seconds", 0.0)) - _elapsed))]
		return describe_step(st)
	var steps: Array = proc.get("steps", [])
	return describe_step(steps[index]) if index < steps.size() else ""


func describe_step(st: Dictionary) -> String:
	var action := str(st.get("action", ""))
	if action == "load_checkpoint": return "This step requires loading a checkpoint. Choose a crew checklist to continue."
	if action == "set_channel": return "This step requires a test-only command. Choose a crew checklist to continue."
	if st.has("text"): return str(st["text"])
	var target := _control_target(st)
	if not target.is_empty():
		var row: Dictionary = _rows.get(target, {})
		var label: String = row.get("label", _humanize(target))
		# A lever switch/breaker is set ON (up) or OFF, as SEDR 300 words it;
		# only a push-pull circuit_breaker is pulled and pushed.
		var lever: bool = row.get("type", "") == "switch_breaker"
		match action:
			"set_control": return "%s — %s" % [label, _control_value(row, st.get("value"))]
			"press_control":
				var covered: bool = str(CockpitLayout.parse_params(str(row.get("params", ""))).get("guarded", "")).to_lower() in ["1", "true", "yes", "on"]
				return "%s — %s" % [label, "LIFT COVER, PRESS" if covered else "PRESS"]
			"pull_control": return "%s — PULL" % label
			"pull_breaker": return "%s — %s" % [label, "OFF" if lever else "PULL"]
			"push_breaker": return "%s — %s" % [label, "ON" if lever else "PUSH"]
	if action == "wait_until":
		if st.get("expect") == "phase" and PHASE_NAMES.has(st.get("equals")):
			return "Wait for " + str(PHASE_NAMES[st.equals]).to_lower()
		if st.get("is_true", false):
			match st.get("target"):
				"aero.blackout": return "Wait for radio blackout to begin"
				"guid.retro_att_ok": return "Wait for retro alignment"
				"retro.complete": return "Wait for the retro burn to finish"
				"recovery.main_full_open": return "Wait for the main parachute to open fully"
			return "Wait for " + _channel_name(str(st.get("target", "")))
		return "Wait for " + _condition_text(st)
	if st.has("expect"):
		return "Verify " + _condition_text(st)
	match action:
		"note": return "Read this step, then choose Continue."
		"advance_time": return "Wait %s simulation seconds" % _number(st.get("seconds", 0.0))
		"inject_mission_event":
			var event := str(st.get("event", ""))
			return "Start liftoff with T; wait for launch." if event == "liftoff" else "Wait for " + str(EVENT_NAMES.get(event, _humanize(event)))
		"set_hand_controller":
			var parts := PackedStringArray()
			for axis in ["pitch", "yaw", "roll"]:
				if st.has(axis): parts.append("%s %s%%" % [axis, _number(float(st[axis]) * 100.0)])
			var text := "Hand controller: " + ", ".join(parts)
			if st.has("for_s"):
				if st.get("pitch", 0.0) == 0.1 and not st.has("yaw") and not st.has("roll"):
					text = "Hold Shift+K (or pitch +10%)"
				return "%s for %s s; then release." % [text, _number(st["for_s"])]
			return text + (" — release to neutral." if _all_axes_zero(st) else " — hold this input.")
		"set_rate_gyro":
			return "%s RATE GYRO - %s" % [str(st.get("axis", "")).to_upper(), "ON" if bool(st.get("enabled")) else "OFF"]
	return "This step cannot be followed interactively. Choose a crew checklist to continue."


func _all_axes_zero(st: Dictionary) -> bool:
	for axis in ["pitch", "yaw", "roll"]:
		if st.has(axis) and float(st[axis]) != 0.0: return false
	return true


func _control_value(row: Dictionary, value: Variant) -> String:
	if value is String: return value
	var params := CockpitLayout.parse_params(row.get("params", ""))
	var labels: PackedStringArray = str(params.get("labels", "")).split("|")
	if value is int or value is float:
		var idx := int(value)
		# Controls with a values map publish values[position], not the index.
		var values: PackedStringArray = str(params.get("values", "")).split("|", false)
		if not values.is_empty():
			idx = values.find(str(int(value)))
		if idx >= 0 and idx < labels.size() and not labels[idx].is_empty(): return labels[idx]
	return "ON" if value == true else ("OFF" if value == false else str(value))


func _channel_name(channel: String) -> String:
	if CHANNEL_NAMES.has(channel): return CHANNEL_NAMES[channel]
	for row in _rows.values():
		if row.get("channel", "") == channel: return str(row["label"])
	if channel.begins_with("mission.event."):
		var event := channel.trim_prefix("mission.event.")
		return str(EVENT_NAMES.get(event, _humanize(event)))
	# Channel descriptions provide readable names for registered future channels.
	if layout != null and layout.channels.has(channel):
		return str(layout.channels[channel].get("description", _humanize(channel))).split(";")[0]
	return _humanize(channel)


func _condition_text(st: Dictionary) -> String:
	var channel := "mission.phase" if st.get("expect", "") == "phase" else str(st.get("target", ""))
	var name := _channel_name(channel)
	var unit := ""
	if layout != null and layout.channels.has(channel):
		unit = str(layout.channels[channel].get("units", ""))
	if unit in ["-", "bool", "position", "fraction"]: unit = ""
	if channel.ends_with(".volts"): unit = "V"
	if channel.ends_with(".qty_kg"): unit = "kg"
	if channel == "recovery.splashdown_get_s": unit = "GET s"
	var suffix := " " + unit if not unit.is_empty() else ""
	if st.has("is_true"): return "%s: %s" % [name, "yes" if ProcedureRunner._truthy(st["is_true"]) else "no"]
	if st.has("equals"):
		var value: Variant = st["equals"]
		if channel == "mission.phase": return "%s: %s" % [name, PHASE_NAMES.get(value, _humanize(str(value)))]
		for row in _rows.values():
			if row.get("channel", "") == channel: return "%s: %s" % [name, _control_value(row, value)]
		if channel.begins_with("seq.ind.") and (value is int or value is float):
			return "%s: %s" % [name, ["OFF", "AMBER", "GREEN"][clampi(int(value), 0, 2)]]
		return "%s: %s%s" % [name, _humanize(value) if value is String else str(value), suffix]
	if st.has("between"): return "%s between %s and %s%s" % [name, _number(st["between"][0]), _number(st["between"][1]), suffix]
	if st.has("gt"): return "%s above %s%s" % [name, _number(st["gt"]), suffix]
	if st.has("lt"): return "%s below %s%s" % [name, _number(st["lt"]), suffix]
	if st.has("approx"): return "%s approximately %s%s" % [name, _number(st["approx"]), suffix]
	return name


func _humanize(value: String) -> String:
	return value.replace(".", " ").replace("_", " ").replace("-", " ").strip_edges().capitalize()


func _number(value: Variant) -> String:
	return String.num(float(value), 6).trim_suffix(".0")


func _publish() -> void:
	var info := progress()
	var next_control := _control_target(current()) if enabled and warning().is_empty() else ""
	var values := {"id": proc.get("id", ""), "title": title(), "step": info["current"],
		"current": info["current"], "total": info["total"], "done": info["done"],
		"next_control": next_control, "text": step_text() if enabled else "",
		"status": status(), "can_acknowledge": can_acknowledge()}
	for key in values:
		Bus.set_value("present.checklist." + key, values[key])
	if values != _published:
		_published = values.duplicate()
		changed.emit()
