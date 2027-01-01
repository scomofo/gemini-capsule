## Explicit event warp. Keep the normal clock, staging and integration policy.
## The crew can interrupt any run. Check handoffs inside the simulation frame.
extends Node

const REPORT := preload("res://src/mission/flight_report.gd")
const LENGTHS := ["Practice", "One orbit", "Historical"]
# Extra preparation is a training aid for multi-hour unattended transfers.
# Check actual switches before removing the re-entry batteries from the bus.
const LONG_TRANSFER_S := 6.0 * 3600.0
const LONG_COAST := [
	["Sect1Pwr", "ON"], ["Sect1Cntl", "ON"], ["Stack1A", "ON"], ["Stack1B", "ON"], ["Stack1C", "ON"],
	["Sect2Pwr", "ON"], ["Sect2Cntl", "ON"], ["Stack2A", "ON"], ["Stack2B", "ON"], ["Stack2C", "ON"],
	["SquibBatt1", "ON"], ["SquibBatt2", "ON"], ["SquibBatt3", "ON"], ["BusTie1", "ON"],
	["MainBatt1", "OFF"], ["MainBatt2", "OFF"], ["MainBatt3", "OFF"], ["MainBatt4", "OFF"],
	["CtlPwrOams", "OFF"], ["CtlPwrRcsA", "OFF"], ["CtlPwrRcsB", "OFF"], ["PlatformMode", "OFF"], ["ComputerOn", "OFF"]
]
var main: Node
var assist: Node
var duration := 0
var target := -1.0
var event := ""
var _phase := ""
var _epoch := 0
var _step := -1
var _path := ""
var _own_rate := 0.0
var _checked_epoch := -1
var _setup_step := {}


func setup(owner_main: Node, preset: int) -> void:
	main = owner_main
	assist = main._guide.assist
	duration = clampi(preset, 0, 2)
	_plan()
	SimClock.ticked.connect(_after_tick)
	SimClock.paused_changed.connect(_paused)
	SimClock.rate_changed.connect(_rate_changed)


func _exit_tree() -> void:
	cancel("")
	SimClock.ticked.disconnect(_after_tick)
	SimClock.paused_changed.disconnect(_paused)
	SimClock.rate_changed.disconnect(_rate_changed)


func _plan() -> void:
	assist.coast_until = -1.0
	assist.coast_setup = Callable()
	_checked_epoch = -1
	if duration == 1:
		var separated = Bus.get_value("mission.event_get.sep_booster")
		assist.coast_until = (maxf(0, float(separated)) if separated != null else 0.0) + 5400.0
	elif duration == 2:
		assist.coast_until = float(Bus.get_value("mission.retrofire_get_s", -1)) - 300.0
		assist.coast_setup = long_coast_step


## The instructor observes positions using the same channel mapping as the
## normal checklist. No electrical switches are operated by time warp.
func long_coast_step() -> Dictionary:
	if _checked_epoch == Bus.command_epoch:
		return _setup_step
	_checked_epoch = Bus.command_epoch
	_setup_step = {}
	for setting in LONG_COAST:
		var st := {"action": "set_control", "section": "Long coast · Preserve power",
				"target": setting[0], "value": setting[1]}
		if not assist._satisfied(st):
			_setup_step = st
			break
	return _setup_step


func needs_power_plan(at: float) -> bool:
	if main._sequencer.phase != "orbit_coast":
		return false
	if assist.coast_pending():
		return duration == 2
	return at - SimClock.get_seconds > LONG_TRANSFER_S


func use_power_guide() -> void:
	# The crew requested the long transfer from a practice start. PREP can
	# join a live orbit without FULL's prelaunch requirement.
	if not assist.coast_pending():
		duration = 2
		_plan()
		main._guide.select_index(main.CHECKLISTS.find(main.PROCEDURE_DIR + "retro_prep.json"))
	main._ops.close()
	main._guide.show_view("checklist")


func restore(state: Dictionary) -> void:
	duration = 0
	if state.get("duration") is float or state.get("duration") is int:
		duration = clampi(int(state.duration), 0, 2)
	_plan()
	if state.get("warp") == true:
		SimClock.rate = 1.0


func _paused(value: bool) -> void:
	if value:
		cancel("Paused")


func _rate_changed(value: float) -> void:
	if active() and value != _own_rate:
		# Manual clock changes supersede a scheduled run.
		event = ""
		target = -1.0


func active() -> bool:
	return not event.is_empty()


func cancel(why := "Time warp cancelled") -> void:
	if not active():
		return
	event = ""
	target = -1.0
	SimClock.rate = 1.0
	if not why.is_empty():
		main._flight.notify(why + " · 1×")


func caption() -> String:
	return "%s  ·  %s remaining  ·  %d×" % [event, REPORT.stamp(ceilf(maxf(0, target - SimClock.get_seconds))), SimClock.rate]


func _option(rows: Array, name: String, at: float) -> void:
	if assist.coast_pending() and at > assist.coast_until:
		return
	if at > SimClock.get_seconds + 0.02:
		rows.append({"label": name, "at": at})


func options(sky := true) -> Array:
	var rows := []
	var phase: String = main._sequencer.phase
	if phase not in ["orbit_coast", "retro_prep"]:
		return rows
	if phase == "retro_prep":
		if Bus.get_value("seq.auto_retro_armed", false):
			_option(rows, "Automatic ignition", float(Bus.get_value("mission.retrofire_get_s", 0)))
		return rows
	_option(rows, "Retro preparation", assist.coast_until)
	var prep := float(Bus.get_value("mission.retrofire_get_s", 0)) - 300.0
	if not is_equal_approx(prep, float(assist.coast_until)):
		_option(rows, "Historical retro preparation", prep)
	for cue in main._runtime.systems.historical_comms.cues:
		if cue.start_get_s > SimClock.get_seconds + 1:
			_option(rows, "Radio · " + cue.id, cue.start_get_s)
			break
	if sky:
		var tracking = load("res://src/operations/tracking.gd")
		var times: Dictionary = tracking.next_events(main)
		for key in ["aos", "los", "sunrise", "sunset"]:
			if times.has(key):
				var label: String = {"aos": "Signal acquired", "los": "Signal lost"}.get(key, key.capitalize())
				_option(rows, label, times[key])
	rows.sort_custom(func(a, b): return a.at < b.at)
	return rows


func blocked(at := -1.0) -> String:
	if SimClock.paused:
		return "Resume the flight first."
	if main._sequencer.phase not in ["orbit_coast", "retro_prep"]:
		return "Use the checklist wait for this phase."
	if Bus.get_value("sim.faults.count", 0) > 0:
		return "Resolve the active fault."
	if assist.proc.get("training", false) or main._ops.pages.Emergencies.recovering:
		return "Finish the drill before coasting."
	if main._sequencer.phase == "retro_prep":
		if not Bus.get_value("seq.auto_retro_armed", false):
			return "Retro preparation needs crew input."
		if at - SimClock.get_seconds > LONG_TRANSFER_S:
			return "Too early for an extended coast on entry power. Use manual retrofire in a practice flight."
	for axis in assist.FLIGHT_AXES:
		if absf(float(Bus.get_value(axis, 0.0))) > 0.025:
			return "Centre the flight controls."
	if main._sequencer.phase == "orbit_coast" and assist.proc.get("id") == assist.FLIGHT.FULL \
			and assist.warning().is_empty() and not assist.coast_pending():
		return "The next flight step needs crew input."
	if needs_power_plan(at):
		var st := long_coast_step()
		if not st.is_empty():
			return "Long coast · " + assist.describe_step(st)
		if not Bus.get_value("elec.bus.main.powered", false) or not Bus.get_value("elec.bus.common_control.powered", false):
			return "Verify the main and common control buses before departure."
	return ""


func start(row: Dictionary) -> bool:
	if active() or not row.has_all(["at", "label"]) or not (row.at is float or row.at is int) \
			or row.at <= SimClock.get_seconds or not is_finite(row.at) or not row.label is String or row.label.is_empty():
		return false
	var issue := blocked(row.at)
	if not issue.is_empty():
		main._flight.notify(issue)
		return false
	assist.cancel_fast_forward()
	target = row.at
	event = row.label
	if assist.coast_pending() and target > assist.coast_until:
		target = assist.coast_until
		event = "Retro preparation"
	_phase = main._sequencer.phase
	_epoch = Bus.command_epoch
	_step = assist.step
	_path = assist.path
	_update_speed()
	return true


func _update_speed() -> void:
	var remaining := target - SimClock.get_seconds
	var coarse: bool = Bus.get_value("sys.coast_ok", false)
	_own_rate = 1000.0 if coarse and remaining > 30.0 else (100.0 if coarse and remaining > 5 else 10.0)
	if SimClock.rate != _own_rate:
		SimClock.rate = _own_rate


func _after_tick(_delta: float) -> void:
	if duration == 1 and assist.coast_until == 5400.0 and main._sequencer.phase == "orbit_coast" \
			and float(Bus.get_value("mission.event_get.sep_booster", 0)) > 0:
		_plan()
	if not active():
		return
	if Bus.get_value("sim.faults.count", 0) > 0 or Bus.command_epoch != _epoch:
		cancel("Crew input or fault")
	elif main._sequencer.phase != _phase or _path != assist.path or _step != assist.step:
		cancel("Flight step changed")
	elif SimClock.get_seconds + 0.00001 >= target:
		cancel(event)
	elif _phase == "retro_prep" and not Bus.get_value("seq.auto_retro_armed", false):
		cancel("Timer offline")
	elif SimClock.rate > 10 and not Bus.get_value("sys.coast_ok", false):
		cancel("Coast ended")
	else:
		_update_speed()
