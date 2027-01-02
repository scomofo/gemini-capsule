## Flight telemetry is indexed by elapsed simulation seconds. Liftoff resets
## GET, so using GET as the replay cursor would mix pad and ascent samples.
extends RefCounted

const COMMAND := preload("res://src/mission/command_feedback.gd")
const REPORT := preload("res://src/mission/flight_report.gd")
const MAX_RETRIES := 16
const MAX_SAMPLES := 48000
const MAX_EVENTS := 120000
enum { TIME, GET, PHASE, ALTITUDE, SPEED, LOAD, FUEL }
const OUTCOMES := {
	"ctl.seq.jett_fairing": "Fairing and scanner cover stayed attached.",
	"ctl.seq.man_fire_retro": "Manual ignition was not commanded.",
	"ctl.seq.arm_auto_retro": "Automatic retrofire was not armed.",
	"ctl.seq.sep_spcft": "Spacecraft remained attached.",
	"ctl.seq.ind_retro_att": "Retro attitude bias was not selected.",
	"ctl.seq.o2_hi_rate": "High-rate oxygen stayed closed.",
	"ctl.seq.rcs_activate": "RCS activation was not confirmed.",
	"ctl.seq.sep_oams": "OAMS lines remained attached.",
	"ctl.seq.sep_elec": "Electrical connections remained intact.",
	"ctl.seq.sep_adapt": "Equipment adapter remained attached.",
	"ctl.seq.jett_retro": "Retro section remained attached.",
	"ctl.seq.hi_alt_drogue": "Drogue command was not accepted.",
	"ctl.seq.emerg_drogue": "Emergency drogue command was not accepted.",
	"ctl.seq.para": "Parachute command was not accepted.",
	"ctl.seq.landing_att": "Landing attitude did not change.",
	"ctl.seq.para_jett": "Parachute remained attached.",
	"ctl.comp.start": "Computer did not start.",
	"ctl.timer.start": "Event timer did not start.",
	"ctl.timer.reset": "Event timer did not load its preset.",
	"ctl.timer.stop": "Timer stop was not confirmed.",
}

var main: Node
var data: Dictionary
var suspended := false
var _elapsed := 0.0
var _pending := {}
var _controls := {}
var _guards := {}
var _new_axes := {}
var _need_sample := false
var _next_sample := 0.0
var _blackout := false
var _save_after_tick := false

signal archive_requested


func attach(scene: Node) -> void:
	main = scene
	for id in scene._controls:
		var control: Node = scene._controls[id]
		if control is ControlBase and not control.channel.is_empty():
			_controls[control.channel] = id
			if "guarded" in control and control.guarded:
				_guards[id] = control.guard_open
	start()
	Bus.value_changed.connect(_observe)
	SimClock.add_ticker(_begin_tick, SimClock.Stage.INPUT)
	SimClock.ticked.connect(_finish_tick)


func detach() -> void:
	Bus.value_changed.disconnect(_observe)
	SimClock.remove_ticker(_begin_tick)
	SimClock.ticked.disconnect(_finish_tick)


func start() -> void:
	var phase: String = Bus.get_value("mission.phase", "")
	data = {
		"id": str(int(Time.get_unix_time_from_system() * 1000000.0)) + str(Time.get_ticks_usec() % 10000).pad_zeros(4),
		"date": Time.get_datetime_string_from_system(false, true),
		"origin": phase, "duration": 0.0, "landed": false, "score": 0.0, "peak": 0.0,
		"rejected": 0, "omitted": 0, "samples": [], "events": [], "issues": [], "retries": {}
	}
	_elapsed = 0.0
	_pending.clear()
	_new_axes.clear()
	for axis in ["ctl.hand_controller.pitch", "ctl.hand_controller.yaw", "ctl.hand_controller.roll",
		"ctl.maneuver.x", "ctl.maneuver.y", "ctl.maneuver.z"]:
		if not Bus.has_channel(axis):
			_new_axes[axis] = true
	_blackout = Bus.get_value("aero.blackout", false)
	_need_sample = false
	_save_after_tick = false
	for id in _guards:
		_guards[id] = main._controls[id].guard_open
	suspended = false
	_sample()


func _begin_tick(dt: float) -> void:
	if not suspended:
		_elapsed += dt


func _observe(channel: String, value: Variant) -> void:
	if suspended:
		return
	if channel.begins_with("ctl."):
		if channel.contains(".fault."):
			return
		# The desktop rig publishes six untouched neutral axes on its first
		# render frame. Keep subsequent returns to centre as real inputs.
		if _new_axes.erase(channel) and is_zero_approx(float(value)):
			return
		var control_id: String = _controls.get(channel, "")
		var name := channel.trim_prefix("ctl.").replace(".", " ").capitalize()
		var detail := str(value)
		if not control_id.is_empty() and not (channel.begins_with("ctl.hand_controller.") or channel.begins_with("ctl.maneuver.")):
			var c: Node = main._controls[control_id]
			name = c.label
			if _guards.has(control_id):
				_check_guard(control_id)
			if "labels" in c and "position_index" in c and c.position_index >= 0 and c.position_index < c.labels.size():
				detail = c.labels[c.position_index]
			elif "closed" in c:
				detail = "Closed" if value else "Open"
			elif value is bool:
				detail = "Pressed" if value else "Released"
		_event("Input", name + " · " + detail, channel, value)
		# Capture while the physical input is visible and *before* the command
		# owner samples it. Only a subsequently rejected press keeps the copy.
		if value is bool and value and COMMAND.CONFIRMATIONS.has(channel) and not control_id.is_empty():
			var snapshot: Dictionary = main._runtime.snapshot()
			snapshot.bus[channel] = false
			snapshot.controls[control_id]["value"] = false
			snapshot.clock.rate = 1.0
			snapshot.guidance = main._flight.checkpoint_guidance().duplicate(true)
			_pending[channel] = snapshot
	elif channel.begins_with("mission.event.") and value:
		var key := channel.trim_prefix("mission.event.")
		_event("Event", REPORT.EVENTS.get(key, key.capitalize()), channel, value)
		if key in ["splashdown", "para_jett"]:
			_save_after_tick = true
	elif channel == "mission.phase":
		_event("Phase", REPORT.phase_name(value), channel, value)
	elif channel == "aero.blackout" and value != _blackout:
		_blackout = value
		_event("Event", "Radio blackout" if value else "Blackout ended", channel, value)
	elif channel == "sim.faults.active":
		var active := PackedStringArray()
		for id in value:
			active.append(str(id).capitalize())
		_event("Fault", "Faults cleared" if active.is_empty() else ", ".join(active), channel, str(value))


func _check_guard(id: String) -> void:
	var c: Node = main._controls[id]
	if c.guard_open != _guards[id]:
		_guards[id] = c.guard_open
		_event("Guard", c.label + (" · Cover open" if c.guard_open else " · Cover closed"), c.channel, c.guard_open)


func _event(kind: String, description: String, channel: String, value: Variant) -> void:
	# Bound a pathological analog input stream. Drop old chunks together
	# and disclose the gap. The unique event number remains stable.
	if data.events.size() >= MAX_EVENTS:
		var remove := MAX_EVENTS / 4
		data.events = data.events.slice(remove)
		data.omitted += remove
		while not data.issues.is_empty() and data.issues[0] < data.omitted:
			data.retries.erase(data.issues.pop_front())
	data.events.append({"time": _elapsed, "get_s": SimClock.get_seconds, "kind": kind, "text": description,
			"channel": channel, "value": value, "phase": Bus.get_value("mission.phase", "")})
	if kind != "Input" or _controls.has(channel):
		_need_sample = true


func _finish_tick(_dt: float) -> void:
	if suspended:
		return
	data.duration = _elapsed
	for id in _guards:
		_check_guard(id)
	for channel in _pending:
		if not Bus.get_value(channel, false) or COMMAND.accepted(channel):
			continue
		var issue: Dictionary = main._flight.instructor._command_issue(channel)
		var label: String = main._controls[_controls[channel]].label
		var description := "%s · %s %s" % [label, issue.get("text", ""), OUTCOMES.get(channel, "Command not confirmed.")]
		_event("Rejected", description, channel, true)
		var index: int = data.omitted + data.events.size() - 1
		data.issues.append(index)
		data.rejected += 1
		if data.retries.size() >= MAX_RETRIES:
			data.retries.erase(data.retries.keys().front())
		data.retries[index] = _pending[channel]
	_pending.clear()
	var load_g := float(Bus.get_value("dyn.accel_g", 0.0))
	if load_g > data.peak:
		data.peak = load_g
	if _need_sample or _elapsed >= _next_sample - 1e-7:
		_sample()
	if _save_after_tick:
		_save_after_tick = false
		data.landed = true
		data.score = main._runtime.systems.flight_evaluation.calculate_score()
		archive_requested.emit()


func _sample() -> void:
	_need_sample = false
	var phase: String = Bus.get_value("mission.phase", "")
	var coast := phase in ["orbit_coast", "retro_prep"] and SimClock.rate > SimClock.INTERACTIVE_MAX_RATE
	_next_sample = _elapsed + (15.0 if coast else 0.2)
	# On a fresh start the sequencer has seeded the vehicle, but the first
	# dynamics tick has not published its channels yet.
	if data.samples.is_empty() and not Bus.has_channel("dyn.alt_m"):
		var vehicle: Dynamics = main._runtime.dynamics
		data.samples.append([_elapsed, SimClock.get_seconds, phase, vehicle.orbit.altitude(),
				vehicle.orbit.v.length(), vehicle.accel_g, vehicle.prop_oams + vehicle.prop_rcs_a + vehicle.prop_rcs_b])
		return
	var fuel := float(Bus.get_value("prop.oams.qty_kg", 0.0)) + float(Bus.get_value("prop.rcs_a.qty_kg", 0.0)) \
			+ float(Bus.get_value("prop.rcs_b.qty_kg", 0.0))
	if data.samples.size() >= MAX_SAMPLES:
		# Thin samples uniformly. Keep the separate, exact time of each input.
		data.samples = data.samples.slice(0, data.samples.size(), 2)
	data.samples.append([_elapsed, SimClock.get_seconds, phase, float(Bus.get_value("dyn.alt_m", 0.0)),
			float(Bus.get_value("dyn.speed_mps", 0.0)), float(Bus.get_value("dyn.accel_g", 0.0)), fuel])


## Last observation at or before the cursor. Event order disambiguates
## multiple inputs at the same simulation time.
static func before(rows: Array, time: float, event := false) -> int:
	var lo := 0
	var hi := rows.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		var at: float = rows[mid].time if event else rows[mid][TIME]
		if at <= time + 1e-8:
			lo = mid + 1
		else:
			hi = mid
	return lo - 1


static func timestamp(seconds: float) -> String:
	var cs := roundi(absf(seconds) * 100)
	return ("−" if seconds < 0 else "") + REPORT.stamp(floori(cs / 100.0)) + ".%02d" % (cs % 100)
