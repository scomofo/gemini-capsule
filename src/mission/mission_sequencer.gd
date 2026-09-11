## Mission phase state machine (ARCHITECTURE.md §10.2, MISSION_PROCEDURE_
## TESTING.md §9). Phases and their transitions come from mission.json;
## each transition is a transaction: precondition, one-shot events,
## configuration. One-shot events are latched so a restore around a phase
## boundary can never duplicate a separation or a retro firing.
##
## Reads:  ctl.seq.* controls named in the phase table, dyn.alt_m
## Writes: mission.phase, mission.phase_get_s (GET at entry),
##         mission.event.<id> (bool, latched), seq.config, dyn.accel_g via
##         Dynamics during the scripted ascent
class_name MissionSequencer
extends Node

signal phase_changed(from: String, to: String)
signal event_fired(id: String)

var mission: Mission
var dynamics: Dynamics
var phase: String = "prelaunch"
var phase_entry_get: float = 0.0
var fired: Dictionary = {}     # event id -> true
var _pending_liftoff: bool = false


func _ready() -> void:
	if mission == null:
		mission = Mission.load_default()
	SimClock.add_ticker(tick, SimClock.Stage.MISSION)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


## Start the mission at [param start_phase]: "prelaunch" (on the pad) or
## "orbit_coast" (direct orbit start).
func start(start_phase: String = "prelaunch", hold_s: float = 10.0) -> void:
	fired.clear()
	if start_phase == "prelaunch":
		mission.start_on_pad(dynamics, hold_s)
	else:
		mission.start_in_orbit(dynamics)
		for e in ["liftoff", "beco", "seco", "sep_booster"]:
			fired[e] = 0.0
	_enter(start_phase)
	_publish()


## Automatic-event injection point (ground command, booster timeline).
func inject_event(id: String) -> void:
	if id == "liftoff" and phase == "prelaunch":
		_fire("liftoff")
		SimClock.get_seconds = 0.0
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
		dynamics.driven = false      # propagator takes over from the scripted state
	# One-shot events are part of the transaction of entering the phase.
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
	var spec: Dictionary = mission.phases().get(phase, {})
	var t := SimClock.get_seconds
	# Scripted ascent drives the truth state.
	if phase == "launch" and dynamics:
		var s := mission.ascent_state(t)
		dynamics.set_state_eci(s["r"], s["v"], s["q"])
		dynamics.accel_g = s["accel_g"]
	elif dynamics and dynamics.accel_g != 0.0 and phase != "launch":
		dynamics.accel_g = 0.0
	_timed_events(spec, t)
	# Crew-latched events within the phase, and configuration changes tied
	# to events (e.g. SEP ADAPT -> equipment section gone).
	for id in spec.get("events_on_control", {}):
		if int(Bus.get_value(spec["events_on_control"][id], 0)) == 1:
			_fire(id)
	for id in spec.get("event_config", {}):
		if fired.has(id) and dynamics and dynamics.config != spec["event_config"][id]:
			Bus.set_value("seq.config", spec["event_config"][id])
			dynamics.set_configuration(spec["event_config"][id])
	# Transition.
	if spec.has("on") and spec.get("next", "") != "":
		if _condition_met(spec["on"], t):
			_enter(spec["next"])
			# Events due at entry (e.g. retro_1 at 0 s) fire in this same step.
			_timed_events(mission.phases().get(phase, {}), t)
	_publish()


## Timed one-shot events within the phase (relative to phase entry;
## absolute GET during launch).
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
		# A GET stored in mission.json (e.g. retrofire_get_s); missing = never.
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
	Bus.set_value("seq.next_event_get_s", next_scheduled_get())


## GET of the earliest scheduled (time-keyed) event or transition in the
## current phase that has not happened yet, or -1. SimClock never lets a
## coarse coast step cross it.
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
