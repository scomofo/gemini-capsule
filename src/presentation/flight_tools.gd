## Session tools for the crew. Milestone saves happen at completed tick
## boundaries, after the sequence, electrical and dynamics owners agree.
extends Node

const REPORT := preload("res://src/mission/flight_report.gd")
const INSTRUCTOR := preload("res://src/mission/flight_instructor.gd")
const SAVES := ["launch", "orbit_coast", "retro_prep", "coast_to_entry", "reentry", "chute_descent", "main_descent"]
const DRILLS := {
	"oams_thruster_runaway": "emergency_thruster_runaway",
	"electrical_bus_overload": "emergency_bus_overload",
	"ecs_cabin_leak": "emergency_ecs_cabin_leak",
}
var _main: Node
var _rt: SimRuntime
var _guide: Node
var _assist: Node
var instructor := INSTRUCTOR.new()
var _phase := ""
var _saves: Array = []
var _selected := 0
var _alignment: Variant
var _surprise_at := -1.0
var _interrupted: Dictionary = {}
var _drill := ""
var _drill_progress: Dictionary = {}
var _random := RandomNumberGenerator.new()
var _notice := ""
var _notice_until := 0


func setup(main: Node, guide: Node, assist: Node) -> void:
	_main = main
	_rt = main._runtime
	_guide = guide
	_assist = assist
	add_child(instructor)
	instructor.setup(_rt.controls, assist)
	_phase = _rt.sequencer.phase
	for phase in SAVES:
		if FileAccess.file_exists(_path(phase)) or FileAccess.file_exists(_path(phase) + ".bak"):
			_saves.append(phase)
	_saves.sort_custom(func(a, b): return FileAccess.get_modified_time(_path(a)) > FileAccess.get_modified_time(_path(b)))
	SimClock.ticked.connect(_after_tick)


func _exit_tree() -> void:
	if SimClock.ticked.is_connected(_after_tick):
		SimClock.ticked.disconnect(_after_tick)


func _path(phase: String) -> String:
	return _main._checkpoint_path + ".auto-" + phase + ".json"


func timeline() -> String:
	return REPORT.timeline(_rt, _assist)


func debrief() -> String:
	var report := REPORT.debrief(_rt, instructor.get_mistakes(), _alignment)
	if _main.get("_ops") != null:
		var result: String = _main._ops.pages.Emergencies.last
		if not result.is_empty():
			report += "\n\nEmergency training\n" + result
	return report


func hint() -> Dictionary:
	return instructor.hint()


func control_note(id: String) -> String:
	return instructor.control_note(id)


func show_help() -> void:
	_main.show_shortcuts()


func notify(text: String) -> void:
	_notice = text
	_notice_until = Time.get_ticks_msec() + 4500


func notice() -> String:
	return _notice if Time.get_ticks_msec() < _notice_until else ""


func _bookmark() -> Dictionary:
	return {"path": _assist.path, "progress": _assist.guide_state()}


func _resume(bookmark: Dictionary) -> bool:
	if not bookmark.get("progress") is Dictionary:
		return false
	# Only a catalog entry is eligible, never a path supplied by a save file.
	for index in _guide.catalog.size():
		if _guide.catalog[index].path == bookmark.get("path", ""):
			_guide.select_index(index)
			_assist.resume_guide(bookmark.progress)
			_guide.refresh()
			return true
	return false


func checkpoint_guidance() -> Dictionary:
	var state := _bookmark()
	state.mistakes = instructor.get_mistakes()
	state.alignment = _alignment
	state.interrupted = _interrupted
	state.drill = _drill
	state.drill_progress = _drill_progress
	state.surprise_at = _surprise_at
	state.fast_wait = _assist.fast_forwarding
	if _main.get("_ops") != null:
		state.operations = _main._ops.snapshot()
	if _main.get("_ancillary") != null:
		state.ancillary = _main._ancillary.snapshot()
	return state


func save(path: String) -> bool:
	var state := checkpoint_guidance()
	if not _rt.save_checkpoint(path, "simulation_checkpoint", state):
		notify("Save failed · " + _rt.last_checkpoint_error)
		return false
	return true


func restored() -> void:
	_assist.cancel_fast_forward()
	_phase = _rt.sequencer.phase
	var state := _rt.restored_guidance
	instructor.reset()
	if state.get("mistakes") is Array:
		instructor.restore_mistakes(state.mistakes)
	_alignment = state.get("alignment") if state.get("alignment") is float or state.get("alignment") is int else null
	_surprise_at = -1
	_interrupted = state.interrupted if state.get("interrupted") is Dictionary else {}
	_drill = str(state.get("drill", ""))
	_drill_progress = state.drill_progress if state.get("drill_progress") is Dictionary else {}
	if not DRILLS.has(_drill):
		_drill = ""
		_drill_progress = {}
		var due = state.get("surprise_at")
		if _phase == "orbit_coast" and (due is float or due is int) and SimClock.get_seconds <= due and due <= SimClock.get_seconds + 120.0:
			_surprise_at = due
	if state.get("fast_wait", false) == true:
		SimClock.rate = 1.0
	if not _resume(state):
		_guide.restart()
	notify("Flight restored · " + REPORT.phase_name(_phase) + (" · Surprise fault armed" if _surprise_at >= 0 else ""))


func _after_tick(_dt: float) -> void:
	var current := _rt.sequencer.phase
	if current != _phase:
		_phase = current
		if current == "retrofire":
			_alignment = Bus.get_value("guid.att_error_deg")
		if current in SAVES and save(_path(current)):
			_saves.erase(current)
			_saves.push_front(current)
			_selected = 0
			notify("Checkpoint saved · " + REPORT.phase_name(current))
		if current == "splashdown":
			notify("Splashdown · Open Debrief to review your flight")
		if current != "orbit_coast":
			_surprise_at = -1
	if _surprise_at >= 0 and SimClock.get_seconds >= _surprise_at:
		_trigger_surprise()
	if _drill.is_empty():
		return
	# Clearing a fault can leave recovery steps to perform. Retain the
	# drill while the crew consults a different procedure.
	var in_drill: bool = _assist.proc.get("id") == DRILLS[_drill]
	if in_drill:
		_drill_progress = _assist.guide_state()
	if _rt.systems.fault_injection.is_fault_active(_drill):
		return
	if in_drill and _assist.status() == "complete":
		_resume(_interrupted)
		notify("Emergency drill complete")
	elif _phase == "orbit_coast":
		return
	_drill = ""
	_drill_progress = {}
	_interrupted = {}


func can_retry() -> bool:
	return not _saves.is_empty()


func retry_count() -> int:
	return _saves.size()


func retry_label() -> String:
	return "Retry · " + REPORT.phase_name(_saves[_selected]) if can_retry() else "No automatic saves yet"


func next_retry() -> void:
	if can_retry():
		_selected = (_selected + 1) % _saves.size()


func retry() -> void:
	if can_retry() and not _main._restart_pending:
		if not _main._load_flight(_path(_saves[_selected])):
			notify("Unable to restore checkpoint")


func surprise_label() -> String:
	if not _drill.is_empty():
		return "Resume emergency drill"
	if _surprise_at >= 0:
		return "Cancel surprise fault"
	return "Arm surprise fault" if _phase == "orbit_coast" else "Surprise fault · Orbit only"


func toggle_surprise() -> void:
	if _main.get("_ops") != null:
		var drill: Node = _main._ops.pages.Emergencies
		if drill.current != "" or drill.pending != "":
			_main._ops.open("Emergencies")
			return
	if not _drill.is_empty():
		_open_drill(_drill)
	elif _surprise_at >= 0:
		_surprise_at = -1
		notify("Surprise fault cancelled")
	elif _phase != "orbit_coast" or _assist.proc.get("training", false) or not _rt.systems.fault_injection.active_faults.is_empty():
		notify("Choose a normal orbit guide with no active faults")
	else:
		_surprise_at = SimClock.get_seconds + _random.randf_range(30, 120)
		notify("One surprise fault armed for this orbit")


func _open_drill(id: String) -> void:
	for i in _guide.catalog.size():
		if _guide.catalog[i].path.get_file().get_basename() == DRILLS[id]:
			if _assist.proc.get("id") != DRILLS[id]:
				_guide.select_index(i)
				if not _drill_progress.is_empty():
					_assist.resume_guide(_drill_progress)
			_guide.show_view("checklist")
			return


func _trigger_surprise() -> void:
	_surprise_at = -1
	var faults: Node = _rt.systems.fault_injection
	if _phase != "orbit_coast" or not faults.active_faults.is_empty() or _assist.proc.get("training", false):
		notify("Surprise fault cancelled · Flight conditions changed")
		return
	var choices := ["oams_thruster_runaway"]
	if Bus.get_value("elec.load.ace.powered", false):
		choices.append("electrical_bus_overload")
	if Bus.get_value("elec.bus.common_control.powered", false) and not Bus.get_value("ecs.o2.high_rate_open", false):
		choices.append("ecs_cabin_leak")
	var id: String = choices[_random.randi_range(0, choices.size() - 1)]
	var proc := ProcedureRunner.load_json("res://assets/data/missions/gemini_4/procedures/" + DRILLS[id] + ".json")
	for step in proc.steps:
		if step.get("action") == "inject_fault" and faults.inject_fault(id, step.params):
			_assist.cancel_fast_forward()
			SimClock.rate = 1.0
			_interrupted = _bookmark()
			_drill = id
			_open_drill(id)
			notify("Training fault · " + proc.title)
			return
