## Mission phase state machine (ARCHITECTURE.md §10.2, MISSION_PROCEDURE_
## TESTING.md §9). Phases and their transitions come from mission.json;
## each transition is a transaction: precondition, one-shot events,
## configuration. One-shot events are latched so a restore around a phase
## boundary can never duplicate a separation or a retro firing.
##
## Reads: crew-qualified seq.cmd.* controls named in the phase table, dyn.alt_m
## Writes: mission.phase, mission.phase_get_s, mission.retrofire_get_s,
##         mission.event.<id> (bool, latched), seq.config, dyn.accel_g via
##         Dynamics during the scripted ascent.
class_name MissionSequencer
extends Node

signal phase_changed(from: String, to: String)
signal event_fired(id: String)

## SEDR 300 Vol I §IV: S/C 3/4 sequence-panel preparation cues occur at
## TR-5 minutes and TR-30 seconds. SequenceControl owns the amber/green state;
## these offsets only tell SimClock that those cue instants are hard coast
## boundaries so accelerated time cannot first observe them one coarse step late.
const SC34_RETRO_CUE_OFFSETS_S := [300.0, 30.0]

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
	if spec.has("on") and spec.get("next", "") != "":
		if _condition_met(spec["on"], t):
			_enter(spec["next"])
			_timed_events(mission.phases().get(phase, {}), t)
	_publish()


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

	# SequenceControl derives the S/C 3/4 TR-5 and TR-30 telelight cues from
	# mission.retrofire_get_s. Advertise those instants to SimClock too so a
	# 1000x coast lands exactly on the cue boundary rather than crossing it with
	# a one-second coast step. They are not mission events and are not latched.
	if int(mission.data.get("spacecraft", 0)) in [3, 4] and mission.data.has("retrofire_get_s"):
		var tr := float(mission.data["retrofire_get_s"])
		var now := SimClock.get_seconds
		for offset_s in SC34_RETRO_CUE_OFFSETS_S:
			var get_at := tr - float(offset_s)
			if get_at <= now:
				continue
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
