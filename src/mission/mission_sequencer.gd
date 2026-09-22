## Mission phase state machine (ARCHITECTURE.md §10.2, MISSION_PROCEDURE_
## TESTING.md §9). Phases and their transitions come from mission.json;
## each transition is a transaction: precondition, one-shot events,
## configuration. One-shot events are latched so a restore around a phase
## boundary can never duplicate a separation or a retro firing.
## Optional branches take priority over a phase's default next transition;
## only the first satisfied branch may transition in a fixed tick.
##
## Reads: crew-qualified seq.cmd.* controls named in the phase table, dyn.alt_m
## Writes: mission.phase, mission.phase_get_s, mission.retrofire_get_s,
##         mission.event.<id> (bool, latched), seq.config, dyn.accel_g via
##         Dynamics during the scripted ascent.
class_name MissionSequencer
extends Node

signal phase_changed(from: String, to: String)
signal event_fired(id: String)

var mission: Mission
var dynamics: Dynamics
var phase: String = "prelaunch"
var phase_entry_get: float = 0.0
var fired: Dictionary = {}
var _pending_liftoff: bool = false


func _ready() -> void:
	if mission == null:
		mission = Mission.load_default()
	SimClock.add_ticker(tick, SimClock.Stage.MISSION)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


## Place mission/dynamics at a phase start. This does not reset subsystem
## latches; a new mission run requires the normal fresh SimRuntime/Bus setup.
func start(start_phase: String = "prelaunch", hold_s: float = 10.0) -> void:
	# Replacing a phase start must also replace this owner's published event
	# history; otherwise an earlier direct orbit start leaves false separation
	# confirmation behind when starting unseparated insertion on the same node.
	for id in fired:
		Bus.set_value("mission.event.%s" % id, false)
		Bus.set_value("mission.event_get.%s" % id, null)
	fired.clear()
	if start_phase == "prelaunch":
		mission.start_on_pad(dynamics, hold_s)
	elif start_phase == "insertion":
		# A direct insertion start is the unseparated SECO boundary, not an
		# already-separated orbit preset. Use the same ascent state handed to
		# propagation during a pad start; the SEP crew command remains required.
		mission.start_on_pad(dynamics, 0.0)
		var launch: Dictionary = mission.phases()["launch"]
		SimClock.get_seconds = float(launch["events"]["seco"])
		var s := mission.ascent_state(SimClock.get_seconds)
		dynamics.set_state_eci(s["r"], s["v"], s["q"])
		fired["liftoff"] = 0.0
		fired["beco"] = float(launch["events"]["beco"])
		fired["seco"] = SimClock.get_seconds
	else:
		mission.start_in_orbit(dynamics)
		for e in ["liftoff", "beco", "seco", "sep_booster"]:
			fired[e] = 0.0
	for id in fired:
		Bus.set_value("mission.event.%s" % id, true)
		Bus.set_value("mission.event_get.%s" % id, fired[id])
	_enter(start_phase)
	if start_phase == "insertion":
		dynamics._publish()
	_publish()


func inject_event(id: String) -> void:
	if id == "liftoff" and phase == "prelaunch":
		SimClock.get_seconds = 0.0
		_fire("liftoff")
		_enter("launch")
	else:
		_fire(id)


func _enter(p: String) -> void:
	var from := phase
	phase = p
	phase_entry_get = SimClock.get_seconds
	var spec: Dictionary = mission.phases().get(p, {})
	if spec.has("config") and dynamics:
		Bus.set_value("seq.config", spec["config"])
		if dynamics.mass_props.has_configuration(spec["config"]):
			dynamics.set_configuration(spec["config"])
	if p == "insertion" and dynamics:
		dynamics.driven = false
	for id in spec.get("one_shot", []):
		_fire(id)
	phase_changed.emit(from, p)
	_publish()


func _fire(id: String) -> void:
	if fired.has(id):
		return
	fired[id] = SimClock.get_seconds
	Bus.set_value("mission.event.%s" % id, true)
	Bus.set_value("mission.event_get.%s" % id, SimClock.get_seconds)
	event_fired.emit(id)


func tick(_dt: float) -> void:
	_apply_abort_commands()
	var spec: Dictionary = mission.phases().get(phase, {})
	var t := SimClock.get_seconds
	if phase == "launch" and dynamics:
		var s := mission.ascent_state(t)
		dynamics.set_state_eci(s["r"], s["v"], s["q"])
		dynamics.accel_g = s["accel_g"]
	elif dynamics and dynamics.accel_g != 0.0 and phase != "launch":
		dynamics.accel_g = 0.0
	_timed_events(spec, t)
	for id in spec.get("events_on_control", {}):
		if int(Bus.get_value(spec["events_on_control"][id], 0)) == 1:
			_fire(id)
	for id in spec.get("event_config", {}):
		if fired.has(id) and dynamics and dynamics.config != spec["event_config"][id]:
			Bus.set_value("seq.config", spec["event_config"][id])
			dynamics.set_configuration(spec["event_config"][id])
	var destination := ""
	var transition_events: Array = []
	for branch: Dictionary in spec.get("branches", []):
		if branch.has("on") and branch.get("next", "") != "" and _condition_met(branch["on"], t):
			destination = str(branch["next"])
			transition_events = branch.get("one_shot", [])
			break
	if destination == "" and spec.has("on") and spec.get("next", "") != "":
		if _condition_met(spec["on"], t):
			destination = str(spec["next"])
	if destination != "":
		for id in transition_events:
			_fire(id)
		_enter(destination)
		_timed_events(mission.phases().get(phase, {}), t)
	_publish()


func _release_ascent() -> void:
	if dynamics == null:
		return
	if phase == "launch":
		var s := mission.ascent_state(SimClock.get_seconds)
		dynamics.set_state_eci(s["r"], s["v"], s["q"])
	dynamics.driven = false
	dynamics.accel_g = 0.0


func _apply_abort_commands() -> void:
	if phase not in ["launch", "launch_shutdown", "insertion"]:
		return
	if phase == "launch" and bool(Bus.get_value("seq.cmd.boost_shutdown", false)) and not fired.has("boost_shutdown"):
		_release_ascent()
		_fire("boost_shutdown")
		_enter("launch_shutdown")
	if bool(Bus.get_value("seq.cmd.abort_request", false)) and not fired.has("abort_initiated"):
		_fire("abort_initiated")
	if bool(Bus.get_value("seq.cmd.abort_separation", false)) and not fired.has("abort_separation"):
		_release_ascent()
		# Ideal successful pyro chain; do not report normal Z13 booster SEP.
		for id in ["sep_oams_line", "sep_elec", "sep_equip", "abort_separation"]:
			_fire(id)
		_enter("abort_retrofire")


func _timed_events(spec: Dictionary, t: float) -> void:
	for id in spec.get("events", {}):
		var at := float(spec["events"][id])
		var due := t >= at if phase == "launch" else t - phase_entry_get >= at
		if due:
			_fire(id)


func _condition_met(on: Dictionary, t: float) -> bool:
	if on.has("any"):
		for c in on["any"]:
			if _condition_met(c, t):
				return true
		return false
	if on.has("all"):
		for c in on["all"]:
			if not _condition_met(c, t):
				return false
		return true
	if on.has("mission_get"):
		var key: String = on["mission_get"]
		return mission.data.has(key) and t >= float(mission.data[key])
	if on.has("event"):
		return fired.has(on["event"])
	if on.has("get_s"):
		return t >= float(on["get_s"])
	if on.has("after_s"):
		return t - phase_entry_get >= float(on["after_s"])
	if on.has("control"):
		return int(Bus.get_value(on["control"], 0)) == int(on.get("equals", 1))
	if on.has("channel"):
		var v := float(Bus.get_value(on["channel"], 0.0))
		if on.has("lt"):
			return v < float(on["lt"])
		if on.has("gt"):
			return v > float(on["gt"])
	return false


func _publish() -> void:
	Bus.set_value("mission.phase", phase)
	Bus.set_value("mission.phase_get_s", phase_entry_get)
	Bus.set_value("mission.retrofire_get_s", float(mission.data.get("retrofire_get_s", -1.0)))
	Bus.set_value("seq.next_event_get_s", next_scheduled_get())


func next_scheduled_get() -> float:
	var spec: Dictionary = mission.phases().get(phase, {})
	var soonest := -1.0
	for id in spec.get("events", {}):
		if fired.has(id):
			continue
		var at := float(spec["events"][id])
		var get_at := at if phase == "launch" else phase_entry_get + at
		soonest = get_at if soonest < 0.0 else minf(soonest, get_at)
	for get_at in _scheduled_gets(spec.get("on", {})):
		soonest = get_at if soonest < 0.0 else minf(soonest, get_at)
	for branch: Dictionary in spec.get("branches", []):
		if branch.get("next", "") == "":
			continue
		for get_at in _scheduled_gets(branch.get("on", {})):
			soonest = get_at if soonest < 0.0 else minf(soonest, get_at)
	return soonest


func _scheduled_gets(on: Dictionary) -> Array:
	var out := []
	for key in ["any", "all"]:
		for c in on.get(key, []):
			out.append_array(_scheduled_gets(c))
	if on.has("mission_get") and mission.data.has(on["mission_get"]):
		out.append(float(mission.data[on["mission_get"]]))
	if on.has("get_s"):
		out.append(float(on["get_s"]))
	if on.has("after_s"):
		out.append(phase_entry_get + float(on["after_s"]))
	return out


func snapshot() -> Dictionary:
	return {"phase": phase, "phase_entry_get": phase_entry_get, "fired": fired.duplicate()}


func restore(d: Dictionary) -> void:
	phase = d["phase"]
	phase_entry_get = float(d["phase_entry_get"])
	fired.clear()
	var f = d["fired"]
	if f is Array:
		for id in f:
			fired[id] = phase_entry_get
	else:
		for id in f:
			fired[id] = float(f[id])
	for id in fired:
		Bus.set_value("mission.event.%s" % id, true)
		Bus.set_value("mission.event_get.%s" % id, fired[id])
	var spec: Dictionary = mission.phases().get(phase, {})
	if spec.has("config"):
		Bus.set_value("seq.config", spec["config"])
	_publish()
