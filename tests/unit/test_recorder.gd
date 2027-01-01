extends GutTest

const RECORDER := preload("res://src/operations/recorder.gd")
const STORE := preload("res://src/operations/recording/tape_store.gd")
const TAPE := preload("res://src/operations/recording/flight_tape.gd")

## Use real bus, clock, controls, guide, evaluation, command owners and
## checkpoint restore without loading the entire cabin mesh in each test.
var _runtime: SimRuntime
var _controls := {}
var _flight: Node
var _checkpoint_path: String
var _ops: Node
var recorder: RECORDER


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true
	_checkpoint_path = "user://recorder-%s-%s.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var rig := Node.new()
	add_child_autofree(rig)
	_runtime = SimRuntime.build(rig, "", false)
	_runtime.attach_training(rig)
	var button := preload("res://scenes/controls/pushbutton.tscn").instantiate()
	button.channel = "ctl.seq.man_fire_retro"
	button.guarded = true
	button.label = "MAN FIRE RETRO"
	rig.add_child(button)
	var power := preload("res://scenes/controls/toggle_switch.tscn").instantiate()
	power.channel = "ctl.seq.retro_power_arm"
	power.labels = PackedStringArray(["SAFE", "ARM"])
	power.label = "RETRO PWR"
	rig.add_child(power)
	_controls = {"ManFireRetro": button, "RetroPowerArm": power}
	_runtime.controls = _controls
	_runtime.sequencer.start("orbit_coast")
	var assist := preload("res://src/mission/checklist_assist.gd").new()
	rig.add_child(assist)
	var guide := preload("res://src/presentation/cockpit_guide.gd").new()
	rig.add_child(guide)
	guide.setup(assist, _controls, null, null, false, [{"title": "Retrofire", "path": "res://assets/data/missions/gemini_4/procedures/retrofire.json"}])
	_flight = preload("res://src/presentation/flight_tools.gd").new()
	rig.add_child(_flight)
	_flight.setup(self, guide, assist)
	recorder = RECORDER.new()
	rig.add_child(recorder)
	recorder.setup(self)


func after_each() -> void:
	await get_tree().process_frame
	for name in DirAccess.get_files_at("user://"):
		if name.begins_with(_checkpoint_path.get_file()):
			DirAccess.remove_absolute("user://" + name)


func _load_flight(path: String) -> bool:
	recorder.begin_restore()
	if not _runtime.load_checkpoint(path):
		recorder.cancel_restore()
		return false
	_flight.restored()
	recorder.restored()
	return true


func _reject() -> void:
	_controls.ManFireRetro.set_guard_open(true)
	_controls.ManFireRetro.press()
	SimClock.advance(0.02)
	_controls.ManFireRetro.release()
	SimClock.advance(0.04)


func test_replay_and_scrub_leave_flight_truth_untouched() -> void:
	SimClock.advance(0.4)
	_reject()
	SimClock.advance(0.4)
	var epoch := Bus.command_epoch
	var now := SimClock.get_seconds
	var data := recorder.tape.data
	assert_eq(data.issues.size(), 1)
	assert_eq(data.events[0].kind, "Guard")
	assert_eq(data.events[1].channel, "ctl.seq.man_fire_retro")
	assert_almost_eq(data.events[1].time, 0.4, 0.0001)
	assert_eq(data.events[2].kind, "Rejected")
	assert_string_contains(data.events[2].text, "RETRO PWR")
	assert_string_contains(data.events[2].text, "Manual ignition")
	assert_eq(data.events[3].value, false)
	recorder.seek(0.20)
	assert_eq(recorder._selected, -1)
	recorder._play.pressed.emit()
	recorder._process(0.21)
	assert_eq(recorder._selected, 1)
	assert_true(recorder._playing)
	recorder._issue.pressed.emit()
	assert_eq(recorder._selected, 2)
	assert_false(recorder._playing)
	assert_true(recorder._retry.visible)
	recorder._prev.pressed.emit()
	assert_eq(recorder._selected, 1)
	recorder._next.pressed.emit()
	assert_eq(recorder._selected, 2)
	assert_eq(Bus.command_epoch, epoch)
	assert_eq(SimClock.get_seconds, now)
	assert_eq(SimClock.rate, 1.0)


func test_retry_requires_confirmation_and_restores_pre_press_without_rejection_or_false_press() -> void:
	SimClock.advance(0.2)
	assert_true(_flight.save(_checkpoint_path))
	var press_get := SimClock.get_seconds
	var manual := FileAccess.get_file_as_string(_checkpoint_path)
	_reject()
	SimClock.advance(0.5)
	var before := SimClock.get_seconds
	recorder._find_rejection()
	recorder._try_again()
	assert_eq(before, SimClock.get_seconds)
	recorder._cancel.pressed.emit()
	assert_eq(before, SimClock.get_seconds)
	recorder._try_again()
	recorder._try_again()
	assert_almost_eq(SimClock.get_seconds, press_get, 0.0001)
	assert_true(_controls.ManFireRetro.guard_open)
	assert_false(_controls.ManFireRetro.value)
	assert_false(Bus.get_value("ctl.seq.man_fire_retro"))
	assert_true(recorder.tape.data.events.is_empty())
	assert_eq(_flight.instructor.get_mistakes().size(), 0)
	SimClock.advance(0.04)
	assert_false(Bus.get_value("seq.cmd.retro_fire"))
	assert_eq(_flight.instructor.get_mistakes().size(), 0)
	assert_eq(FileAccess.get_file_as_string(_checkpoint_path), manual)
	assert_eq(_flight.retry_count(), 0)


func test_history_compare_best_and_csv_survive_a_new_recording() -> void:
	_reject()
	SimClock.advance(0.3)
	var first := recorder.tape.data
	Bus.set_value("mission.event.splashdown", true)
	SimClock.advance(0.02)
	recorder._save_record()
	assert_true(first.landed)
	var fresh := STORE.new(_checkpoint_path)
	assert_eq(fresh.catalog.size(), 1)
	assert_eq(fresh.best.orbit_coast.id, first.id)
	var copy := fresh.read(first.id)
	assert_eq(copy.events, first.events)
	assert_eq(copy.samples, first.samples)
	assert_eq(copy.retries.size(), 1)
	assert_true(fresh.read("../bad").is_empty())
	var csv := fresh.export_csv(copy)
	assert_true(FileAccess.file_exists(csv))
	var contents := FileAccess.get_file_as_string(csv)
	for text in ["elapsed_s", "speed_mps", "acceleration_g", "oams_and_rcs_kg", "ctl.seq.man_fire_retro", "Rejected", "Summary"]:
		assert_string_contains(contents, text)
	recorder.restored()
	SimClock.advance(0.3)
	recorder._pick_comparison(1)
	assert_eq(recorder._comparison.id, first.id)
	assert_ne(recorder._source.id, first.id)
	assert_string_contains(recorder._summary.text, "Comparison")
	recorder._pick_record(1)
	assert_eq(recorder._source.id, first.id)
	assert_true(recorder._comparison.is_empty())
	var saved_duration: float = recorder._source.duration
	SimClock.advance(0.26)
	assert_eq(recorder._source.duration, saved_duration)
	recorder._reset_view()
	assert_almost_eq(recorder._source.duration, 0.56, 0.0001)


func test_get_reset_and_checkpoint_load_keep_absolute_cursor_monotonic() -> void:
	SimClock.advance(0.4)
	SimClock.get_seconds = 0.0
	Bus.set_value("mission.event.liftoff", false)
	Bus.set_value("mission.event.liftoff", true)
	SimClock.advance(0.2)
	var event: Dictionary = recorder.tape.data.events[0]
	assert_eq(event.get_s, 0.0)
	assert_almost_eq(event.time, 0.4, 0.0001)
	assert_almost_eq(recorder.tape.data.duration, 0.6, 0.0001)
	recorder.begin_restore()
	_controls.RetroPowerArm.set_position_index(1)
	recorder.cancel_restore()
	assert_eq(recorder.tape.data.events.size(), 1)
	_controls.RetroPowerArm.set_position_index(0)
	assert_eq(recorder.tape.data.events.size(), 2)
	assert_string_contains(recorder.tape.data.events[1].text, "SAFE")


func test_released_between_ticks_has_no_rejection_and_accepted_press_needs_no_retry() -> void:
	_controls.ManFireRetro.set_guard_open(true)
	_controls.ManFireRetro.press()
	_controls.ManFireRetro.release()
	SimClock.advance(0.04)
	assert_true(recorder.tape.data.issues.is_empty())
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	_controls.RetroPowerArm.set_position_index(1)
	for n in range(1, 5):
		Bus.set_value("ctl.seq.retro_squib_%d" % n, 1)
	SimClock.advance(0.04)
	_controls.ManFireRetro.press()
	SimClock.advance(0.02)
	assert_true(Bus.get_value("seq.cmd.retro_fire"))
	assert_eq(recorder.tape.data.rejected, 0)
	assert_true(recorder.tape.data.retries.is_empty())


func test_fresh_orbit_has_real_first_sample_and_ignores_only_initial_neutral_axes() -> void:
	var first: Array = recorder.tape.data.samples[0]
	assert_gt(first[TAPE.ALTITUDE], 100000.0)
	assert_gt(first[TAPE.SPEED], 7000.0)
	assert_gt(first[TAPE.FUEL], 0.0)
	Bus.set_value("ctl.hand_controller.yaw", 0.0)
	Bus.set_value("ctl.maneuver.x", 0.0)
	assert_true(recorder.tape.data.events.is_empty())
	Bus.set_value("ctl.hand_controller.pitch", -0.35)
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	Bus.set_value("ctl.maneuver.x", 1.0)
	Bus.set_value("ctl.maneuver.x", 0.0)
	var events: Array = recorder.tape.data.events
	assert_eq(events.size(), 4)
	assert_eq(events[0].value, -0.35)
	assert_eq(events[1].value, 0.0)
	assert_eq(events[2].value, 1.0)
	assert_eq(events[3].value, 0.0)
