extends GutTest

const GUIDE := preload("res://src/presentation/cockpit_guide.gd")
const ASSIST := preload("res://src/mission/checklist_assist.gd")
const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")
const SWITCH_BREAKER := preload("res://scenes/controls/switch_breaker.tscn")
const CIRCUIT_BREAKER := preload("res://scenes/controls/circuit_breaker.tscn")
const NOTE_PATH := "user://guide_test_note.json"
const ACTION_PATH := "user://guide_test_action.json"

class ReadingRig extends Node3D:
	var focused: ControlBase
	var releases := 0
	func focus_control(control: ControlBase) -> bool:
		focused = control
		return true
	func release_mouse_look() -> void:
		releases += 1

var viewport: SubViewport
var rig: ReadingRig
var camera: Camera3D
var control: ControlBase
var assist: Node
var guide: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_write(NOTE_PATH, {"id": "GUIDE-TEST", "title": "Power check", "steps": [
		{"action": "note", "text": "Read this instruction, then continue."},
		{"action": "set_control", "target": "MainBatt1", "value": "ON"},
		{"action": "note", "text": "Power selected."}]})
	_write(ACTION_PATH, {"id": "ACTION-TEST", "title": "Switch check", "steps": [
		{"action": "set_control", "target": "MainBatt1", "value": "ON"}]})
	viewport = SubViewport.new()
	viewport.size = Vector2i(1024, 600)
	viewport.handle_input_locally = true
	add_child_autofree(viewport)
	rig = ReadingRig.new()
	viewport.add_child(rig)
	camera = Camera3D.new()
	rig.add_child(camera)
	control = TOGGLE.instantiate()
	control.label = "MAIN BATTERY 1"
	control.channel = "ctl.elec.main_batt_1"
	viewport.add_child(control)
	assist = ASSIST.new()
	viewport.add_child(assist)


func after_each() -> void:
	for path in [NOTE_PATH, ACTION_PATH]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await get_tree().process_frame


func _write(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))


func _build(xr := false) -> void:
	guide = GUIDE.new()
	viewport.add_child(guide)
	guide.setup(assist, {"MainBatt1": control}, rig, camera, xr,
		[{"title": "Power check", "path": NOTE_PATH}, {"title": "Switch check", "path": ACTION_PATH}])


func _press_key(code: Key, logical_only := false, shifted := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = 0 if logical_only else code
		event.unicode = code + 32 if code >= KEY_A and code <= KEY_Z else 0
		event.pressed = down
		event.shift_pressed = shifted
		viewport.push_input(event, true)


func test_visible_named_selection_and_manual_note_continue() -> void:
	_build()
	assert_true(guide.is_shown(), "new crew can discover the guide immediately")
	assert_eq(guide._selector.get_item_text(0), "Power check")
	assert_string_contains(guide._action.text, "Read this instruction")
	assert_true(guide._continue.visible)
	assert_eq(guide._mode.text, "READ & CONTINUE")
	assert_eq(guide._progress_bar.value, 0.0)
	guide.acknowledge()
	assert_eq(assist.step, 1)
	assert_false(guide._continue.visible, "unmet physical actions have no skip button")
	assert_eq(guide._mode.text, "SET & VERIFY")
	assert_eq(guide._progress_bar.value, 1.0)
	guide.acknowledge()
	assert_eq(assist.step, 1, "public wrist callback also cannot skip an unmet action")


func test_new_instruction_returns_to_top_but_live_refresh_preserves_reading() -> void:
	_build()
	await wait_process_frames(3)
	guide._scroll.scroll_vertical = 120
	var reading_position: int = guide._scroll.scroll_vertical
	assert_gt(reading_position, 0, "exercise an actually scrolled guide")
	var epoch := Bus.command_epoch
	guide.refresh()
	assert_eq(guide._scroll.scroll_vertical, reading_position)
	assert_eq(Bus.command_epoch, epoch, "presentation refresh cannot operate controls")
	guide.acknowledge()
	assert_eq(assist.step, 1)
	assert_eq(guide._scroll.scroll_vertical, 0, "the new action is visible without hunting")
	control.set_position_index(1)
	assist.tick(0.02)
	guide.acknowledge()
	guide.refresh()
	assert_eq(guide._mode.text, "CHECKLIST COMPLETE")
	assert_eq(guide._progress_bar.value, guide._progress_bar.max_value)


func test_live_state_and_find_do_not_actuate_or_advance_the_clock() -> void:
	_build()
	guide.select_index(1)
	var epoch := Bus.command_epoch
	var time := SimClock.get_seconds
	guide.inspect_current()
	assert_same(rig.focused, control)
	assert_eq(Bus.command_epoch, epoch, "reading does not write crew commands")
	assert_eq(SimClock.get_seconds, time)
	assert_string_contains(guide._reader.text, "Current: OFF")
	assert_string_contains(guide._reader.text, "Positions: OFF / ON")
	control.set_position_index(1)
	guide.refresh()
	assert_string_contains(guide._reader.text, "Current: ON", "reader follows the physical control")


func test_reader_only_describes_a_guard_when_the_control_has_one() -> void:
	_build()
	# MAIN BATT 1 uses the normal toggle prefab, whose dormant guard_open
	# property must not imply that a physical guard is installed.
	var row: Dictionary = {}
	for item in CockpitLayout.load_default().rows:
		if item["id"] == "MainBatt1":
			row = item
	var params := CockpitLayout.parse_params(row["params"])
	for key in params:
		control.set(key, CockpitLayout.coerce(control, key, params[key]))
	guide.read_control("MainBatt1")
	assert_false(guide._reader.text.contains("Guard:"))
	assert_string_contains(guide._reader.text, "TEST / OFF / ON", "uses the installed row's actual positions")
	# No current inventory row enables guarded=true. Exercise the actual
	# configurable guard prefab without inventing a new historical control.
	var guarded: ControlBase = TOGGLE.instantiate()
	guarded.guarded = true
	guarded.label = "GUARDED TEST CONTROL"
	viewport.add_child(guarded)
	guide.controls["GuardedFixture"] = guarded
	guide.read_control("GuardedFixture")
	assert_string_contains(guide._reader.text, "Guard: CLOSED")
	guarded.actuate(1)
	guide.refresh()
	assert_string_contains(guide._reader.text, "Guard: OPEN", "reader follows actual guard actuation")


func test_reader_words_lever_breakers_on_off_and_push_pull_breakers_pushed_pulled() -> void:
	_build()
	var lever: ControlBase = SWITCH_BREAKER.instantiate()
	lever.label = "LEVER TEST"
	viewport.add_child(lever)
	guide.controls["LeverFixture"] = lever
	guide.read_control("LeverFixture")
	assert_string_contains(guide._reader.text, "Current: ON / CLOSED")
	assert_string_contains(guide._reader.text, "Lever up for ON · down for OFF")
	assert_false(guide._reader.text.contains("Pull"), "a lever is not pulled")
	lever.actuate(-1)
	guide.refresh()
	assert_string_contains(guide._reader.text, "Current: OFF / OPEN")
	var push_pull: ControlBase = CIRCUIT_BREAKER.instantiate()
	push_pull.label = "PUSH-PULL TEST"
	viewport.add_child(push_pull)
	guide.controls["PushPullFixture"] = push_pull
	guide.read_control("PushPullFixture")
	assert_string_contains(guide._reader.text, "Current: PUSHED / CLOSED")
	assert_string_contains(guide._reader.text, "Push to close · Pull to open")


func test_selector_restart_and_rows_follow_actual_model_progress() -> void:
	_build()
	guide.next_checklist()
	assert_eq(assist.path, ACTION_PATH)
	control.set_position_index(1)
	assist.tick(0.02)
	guide.refresh()
	assert_string_contains(guide._action.text, "complete")
	guide.select_index(0)
	guide.acknowledge()
	assist.tick(0.02)
	guide.refresh()
	assert_eq(assist.step, 2)
	assert_string_contains(guide._rows.get_child(0).text, "DONE")
	guide.restart()
	assert_eq(assist.step, 0)
	assert_string_contains(guide._action.text, "Read this instruction")


func test_switching_guides_keeps_notes_and_completion_until_explicit_restart() -> void:
	_build()
	guide.acknowledge()
	guide.select_index(1)
	guide.select_index(0)
	assert_eq(assist.step, 1, "browsing another procedure must not lose an acknowledged note")
	control.set_position_index(1)
	assist.tick(0.02)
	guide.acknowledge()
	assert_true(assist.progress()["done"])
	assert_true(guide._next.visible, "completion gives a visible next-guide action")
	guide._next.pressed.emit()
	guide.select_index(0)
	assert_true(assist.progress()["done"], "completed guidance stays complete when reopened")
	guide.restart()
	assert_eq(assist.step, 0, "only Restart rewinds the selected guide")
	guide.select_index(1)
	guide.reset_progress()
	guide.select_index(0)
	assert_eq(assist.step, 0, "restoring flight truth invalidates every old reading position")


func test_verified_action_returns_from_reader_to_the_new_step_on_desktop_and_xr() -> void:
	for xr in [false, true]:
		control.set_position_index(0)
		_build(xr)
		guide.acknowledge()
		guide.inspect_current()
		assert_eq(guide._reader_id, "MainBatt1")
		if not xr:
			assert_false(guide._current_card.visible)
			assert_true(guide._reader_box.visible, "Find gives the available reading area to the control")
		control.set_position_index(1)
		assist.tick(0.02)
		guide.refresh()
		assert_eq(assist.step, 2)
		assert_eq(guide._reader_id, "", "the old reader cannot obscure the next instruction")
		if xr:
			assert_string_contains(guide._xr_text.text, "Power selected")
		else:
			assert_true(guide._current_card.visible)
		guide.free()


func test_paused_wait_has_visible_resume_without_skipping_a_condition() -> void:
	_build()
	assist.load_data({"steps": [{"action": "wait_until", "target": "mission.event.beco", "is_true": true}]})
	SimClock.paused = true
	guide.refresh()
	assert_string_contains(guide._progress.text, "PAUSED")
	assert_true(guide._resume.visible)
	var time := SimClock.get_seconds
	guide._resume.pressed.emit()
	assert_false(SimClock.paused)
	assert_eq(assist.step, 0, "Resume cannot satisfy an unobserved flight event")
	assert_eq(SimClock.get_seconds, time, "Resume does not jump mission time")


func test_sidebar_fits_small_and_large_windows_and_consumes_pointer_input() -> void:
	_build()
	for dimensions in [Vector2i(1024, 600), Vector2i(1280, 720)]:
		viewport.size = dimensions
		for width in [320.0, 386.0, 560.0]:
			guide._width = width
			guide._layout_desktop()
			await get_tree().process_frame
			await get_tree().process_frame
			assert_true(Rect2(Vector2.ZERO, Vector2(dimensions)).encloses(guide._panel.get_rect()), "sidebar %s stays inside %s" % [guide._panel.get_rect(), dimensions])
	assert_eq(guide._panel.mouse_filter, Control.MOUSE_FILTER_STOP)
	assert_false(guide._panel.mouse_force_pass_scroll_events, "scroll does not reach cockpit controls behind the panel")
	assert_eq(guide._continue.focus_mode, Control.FOCUS_NONE)
	guide.toggle()
	assert_true(guide._reopen.visible, "collapsed guide keeps its visible reopen button")
	guide.toggle()
	assert_gt(rig.releases, 1, "opening releases captured mouse look")
	guide.toggle()
	guide.next_checklist()
	assert_true(guide.is_shown(), "NEXT GUIDE opens the selected guide when collapsed")


func test_opening_tutorial_instruction_fits_the_small_window_without_scrolling() -> void:
	_build()
	assist.load("res://assets/data/tutorials/first_run.json")
	await wait_process_frames(4)
	assert_true(guide._scroll.get_global_rect().encloses(guide._current_card.get_global_rect()), "the welcome instruction must be fully visible at 1024×600")


func test_authentic_and_capture_suppression_preserve_selection_without_hidden_focus() -> void:
	_build()
	guide.select_index(1)
	guide.set_capture_visible(false)
	assert_false(guide._panel.visible)
	assert_false(guide._reopen.visible)
	guide.set_capture_visible(true)
	assert_true(guide._panel.visible)
	assert_eq(guide.selected_index, 1)
	Bus.set_value("present.comfort.authentic", true)
	guide.inspect_current()
	assert_false(guide._panel.visible)
	assert_null(rig.focused, "authentic mode cannot invisibly move the view")
	Bus.set_value("present.comfort.authentic", false)
	assert_true(guide._panel.visible)


func test_deferred_layout_does_not_use_a_detached_flight_viewport() -> void:
	_build()
	guide._panel.minimum_size_changed.emit()
	viewport.remove_child(guide)
	await get_tree().process_frame
	assert_false(guide.is_inside_tree())
	guide.free()


func test_xr_card_is_camera_mounted_readable_and_keeps_headset_view_unchanged() -> void:
	_build(true)
	var original := camera.transform
	var fov := camera.fov
	guide.read_control("MainBatt1")
	assert_same(guide._xr_card.get_parent(), camera)
	assert_not_null(guide._xr_card.get_node("Card").mesh, "XR uses an actual 3D card, not an invisible canvas overlay")
	assert_string_contains(guide._xr_text.text, "MAIN BATTERY 1")
	assert_string_contains(guide._xr_text.text, "Current: OFF")
	assert_eq(camera.transform, original)
	assert_eq(camera.fov, fov)
	assert_null(rig.focused, "XR reading never invokes desktop focusing")
	assert_eq(guide._xr_text.font_size, 54, "control reader uses enlarged text")
	await get_tree().process_frame
	assert_lte(guide._xr_text.get_aabb().size.y, 0.475, "enlarged physical state readout fits the card")
	guide.set_capture_visible(false)
	assert_false(guide._xr_card.visible)


func test_starting_warning_is_visible_and_does_not_offer_skip() -> void:
	_build()
	assist.load_data({"id": "PHASE-GATED", "title": "Orbit check", "preconditions": [
		{"expect": "phase", "equals": "orbit_coast"}], "steps": [{"action": "note", "text": "Orbit check starts here."}]})
	Bus.set_value("mission.phase", "prelaunch")
	guide.refresh()
	assert_string_contains(guide._action.text, "Before starting")
	assert_false(guide._continue.visible)


func test_wrong_phase_offers_a_confirmed_new_flight_without_skipping_the_gate() -> void:
	_build()
	Bus.set_value("mission.phase", "orbit_coast")
	Bus.set_value("elec.bus.main.powered", true)
	var path := "res://assets/data/missions/gemini_4/procedures/prelaunch_power.json"
	assist.load(path)
	guide.refresh()
	var requests: Array = []
	guide.start_flight_requested.connect(func(phase, file): requests.append([phase, file]))
	var epoch := Bus.command_epoch
	var time := SimClock.get_seconds
	assert_string_contains(guide._action.text, "current phase is Orbital coast")
	assert_true(guide._start_flight.visible)
	assert_eq(guide._start_flight.text, "Start on launch pad")
	assert_false(guide._continue.visible)
	guide._start_flight.pressed.emit()
	assert_true(guide._start_confirmation.visible)
	assert_string_contains(guide._start_message.text, "Unsaved flight progress")
	_press_key(KEY_N)
	assert_true(requests.is_empty(), "N cannot confirm a new flight or bypass a phase check")
	guide._cancel_start.pressed.emit()
	assert_false(guide._start_confirmation.visible)
	assert_true(requests.is_empty())
	guide._start_flight.pressed.emit()
	guide._confirm_start.pressed.emit()
	guide.confirm_flight_start()
	assert_eq(requests, [["prelaunch", path]], "only confirmation requests one new flight from its owner")
	assert_eq(assist.step, 0)
	assert_eq(Bus.get_value("mission.phase"), "orbit_coast", "the guide never manufactures a phase match")
	assert_eq(Bus.command_epoch, epoch)
	assert_eq(SimClock.get_seconds, time)


func test_new_flight_confirmation_cancels_when_the_guide_or_prerequisites_change() -> void:
	_build()
	Bus.set_value("mission.phase", "orbit_coast")
	assist.load("res://assets/data/missions/gemini_4/procedures/prelaunch_power.json")
	guide.request_flight_start()
	guide.select_index(0)
	assert_false(guide._start_confirmation.visible)
	assert_eq(guide.offered_start_phase(), "")
	assist.load("res://assets/data/missions/gemini_4/procedures/prelaunch_power.json")
	guide.request_flight_start()
	Bus.set_value("mission.phase", "prelaunch")
	Bus.set_value("elec.bus.main.powered", false)
	assist.tick(0.0)
	guide.refresh()
	assert_false(guide._start_confirmation.visible, "a satisfied gate no longer offers a reset")
	assert_eq(guide._pending_start_phase, "")
	assert_false(guide._start_flight.visible)
	assert_string_contains(guide._action.text, "SECT 1 PWR")


func test_xr_flight_start_confirmation_is_readable_and_can_be_cancelled() -> void:
	_build(true)
	Bus.set_value("mission.phase", "orbit_coast")
	assist.load("res://assets/data/missions/gemini_4/procedures/prelaunch_power.json")
	guide.refresh()
	assert_string_contains(guide._xr_text.text, "START FLT")
	guide.start_or_confirm_flight()
	assert_string_contains(guide._xr_text.text, "Unsaved flight progress")
	assert_string_contains(guide._xr_text.text, "CANCEL")
	await get_tree().process_frame
	assert_lte(guide._xr_text.get_aabb().size.y, 0.475, "new-flight warning fits the existing reading card")
	guide.cancel_flight_start()
	assert_eq(guide._pending_start_phase, "")


func test_explicit_toggle_opens_with_saved_authentic_mode_without_changing_preferences() -> void:
	Bus.set_value("present.comfort.authentic", true)
	_build()
	var epoch := Bus.command_epoch
	var time := SimClock.get_seconds
	assert_false(guide.is_shown(), "automatic opening respects the saved authentic preference")
	assert_true(guide._reopen.visible, "the hidden panel keeps an accessible opening button")
	guide.toggle()
	assert_true(guide.is_shown(), "an explicit checklist request must produce a visible response")
	assert_true(guide._panel.visible)
	assert_true(Bus.get_value("present.comfort.authentic"), "opening a checklist does not change the preference")
	assert_eq(Bus.command_epoch, epoch)
	assert_eq(SimClock.get_seconds, time)
	guide.toggle()
	assert_false(guide.is_shown())


func test_real_key_events_toggle_select_and_continue_once_with_either_key_encoding() -> void:
	_build()
	var epoch := Bus.command_epoch
	var time := SimClock.get_seconds
	for logical_only in [false, true]:
		guide.select_index(0)
		guide.restart()
		_press_key(KEY_C, logical_only)
		assert_false(guide.is_shown(), "C closes exactly once, including key release")
		_press_key(KEY_N, logical_only)
		assert_eq(assist.step, 0, "hidden notes are not acknowledged by a stray N")
		_press_key(KEY_C, logical_only)
		assert_true(guide._panel.visible, "C reopens through the viewport input route")
		_press_key(KEY_N, logical_only)
		assert_eq(assist.step, 1, "N acknowledges one visible note")
		_press_key(KEY_N, logical_only)
		assert_eq(assist.step, 1, "N cannot skip a physical control action")
		_press_key(KEY_C, logical_only, true)
		assert_eq(guide.selected_index, 1, "Shift+C selects exactly one guide")
		assert_true(guide.is_shown())
	assert_eq(Bus.command_epoch, epoch, "checklist keys issue no spacecraft commands")
	assert_eq(SimClock.get_seconds, time)


func test_shortcuts_leave_text_focus_modifier_chords_and_key_repeats_alone() -> void:
	_build()
	for modifier in ["ctrl_pressed", "alt_pressed", "meta_pressed", "echo"]:
		var event := InputEventKey.new()
		event.keycode = KEY_C
		event.physical_keycode = KEY_C
		event.pressed = true
		event.set(modifier, true)
		viewport.push_input(event, true)
		assert_true(guide.is_shown(), modifier + " must not toggle the checklist")
	var field := LineEdit.new()
	viewport.add_child(field)
	field.grab_focus()
	_press_key(KEY_C)
	assert_true(guide.is_shown(), "typing into a focused field is handled by the GUI")
	assert_eq(field.text, "c")
	field.release_focus()


func test_authentic_xr_open_and_next_guide_respect_capture_suppression() -> void:
	Bus.set_value("present.comfort.authentic", true)
	_build(true)
	assert_false(guide._xr_card.visible)
	_press_key(KEY_C, true)
	assert_true(guide._xr_card.visible, "the same explicit opening reaches the XR card")
	guide.read_control("MainBatt1")
	assert_string_contains(guide._xr_text.text, "CONTROL READER")
	assert_null(rig.focused, "XR reading still leaves the camera pose alone")
	guide.set_capture_visible(false)
	_press_key(KEY_C, true, true)
	_press_key(KEY_N, true)
	assert_false(guide._xr_card.visible)
	assert_eq(guide.selected_index, 0, "screenshot suppression blocks guide shortcuts")
	assert_eq(assist.step, 0)
	guide.set_capture_visible(true)
	assert_true(guide._xr_card.visible)
	_press_key(KEY_C, true)
	assert_false(guide._xr_card.visible)
	_press_key(KEY_C, true, true)
	assert_true(guide._xr_card.visible, "NEXT GUIDE explicitly opens even with Authentic saved")
	assert_eq(guide.selected_index, 1)
	assert_true(Bus.get_value("present.comfort.authentic"))


func test_xr_tutorial_text_fits_inside_the_reading_card() -> void:
	_build(true)
	guide.catalog[0]["title"] = "Start here: cockpit familiarization"
	assist.load("res://assets/data/tutorials/first_run.json")
	for index in assist.proc["steps"].size():
		assist.step = index
		guide.refresh()
		assert_eq(guide._xr_text.font_size, 42, "checklist uses enlarged text")
		await get_tree().process_frame
		var text_bounds: AABB = guide._xr_text.get_aabb()
		assert_lte(text_bounds.size.x, 0.58, "step %d: wrapped text fits card width" % index)
		assert_lte(text_bounds.size.y, 0.475, "step %d: text fits card height at the intended type size" % index)
	assert_true(guide._xr_text.no_depth_test)
	assert_true(guide._xr_card.get_node("Card").material_override.no_depth_test)


func test_audio_button_explains_availability_and_delegates_without_advancing_checklist() -> void:
	_build()
	var requests := []
	guide.archive_toggle = func(): requests.append(true)
	Bus.set_value("audio.archive.available", true)
	guide.refresh()
	assert_false(guide._preview_button.disabled)
	assert_string_contains(guide._audio_status.text, "No recording at this mission time")
	var step: int = assist.step
	var epoch := Bus.command_epoch
	guide._preview_button.pressed.emit()
	assert_eq(requests.size(), 1)
	assert_eq(assist.step, step)
	assert_eq(Bus.command_epoch, epoch)
	Bus.set_value("audio.archive.preview", true)
	guide.refresh()
	assert_eq(guide._preview_button.text, "Stop archive sample")
	assert_string_contains(guide._audio_status.text, "Independent of this flight")
	Bus.set_value("audio.archive.preview", false)
	Bus.set_value("audio.archive.available", false)
	guide.refresh()
	assert_true(guide._preview_button.disabled)
	assert_string_contains(guide._audio_status.text, "Recording missing")
