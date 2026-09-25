## The entry scene on the desktop rig, headless: every control from
## controls.csv is built in front of the eye point, a direct orbit start is a
## powered spacecraft (main bus live, cabin lights on, ACE up), and the pad
## start stays cold.
extends GutTest

const MAIN := preload("res://scenes/main.tscn")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _key(code: int, pressed: bool = true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	return event


func after_each() -> void:
	for code in [KEY_SHIFT, KEY_K]:
		Input.parse_input_event(_key(code, false))
	var path := "user://checklist_main_test.json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _boot(phase: String) -> Node:
	var main = MAIN.instantiate()
	main.start_phase = phase
	add_child_autofree(main)
	SimClock.advance(0.5)
	return main


func test_orbit_start_is_powered_with_controls_in_reach() -> void:
	var main = _boot("orbit_coast")
	assert_eq(Bus.get_value("player.rig"), "desktop", "no runtime here: desktop rig")
	var cam: Camera3D = main.get_node("PlayerAnchor").get_child(0).get_node("Camera3D")
	assert_gt(main._controls.size(), 40, "controls built from controls.csv")
	# Each crew member reaches their own side: the pilot's FDI REF/MODE pair
	# sits at its drawn spot, outboard on the pilot's wing, 1.21 m from the
	# command pilot's eye but well within the pilot's.
	var pilot_eye := cam.global_position * Vector3(-1, 1, 1)
	var near := 0
	for c in main._controls.values():
		var reach := minf(c.global_position.distance_to(cam.global_position), c.global_position.distance_to(pilot_eye))
		if reach < 1.2:
			near += 1
	assert_eq(near, main._controls.size(), "every control within reach of a crew eye point")
	assert_gt(Bus.get_value("elec.bus.main.volts", 0.0), 20.0, "main bus live on a direct orbit start")
	assert_true(Bus.get_value("elec.cabin_lights.on", false), "cabin lights on")
	assert_true(main.get_node("CabinLight").visible, "cabin light follows the bus")
	assert_true(Bus.get_value("ace.active", false), "ACE powered")
	var att: Node = main._controls["AttControl"]
	assert_eq(att.labels[att.position_index], "RATE CMD", "RATE CMD selected")
	var stick: Node3D = main._controls.get("AttHandController")
	assert_not_null(stick, "the attitude hand controller stands on the centre console")
	assert_true(stick.is_in_group(Grabber.GROUP), "and can be grabbed")
	var t_handle: Node3D = main._controls.get("ManeuverController")
	assert_not_null(t_handle, "the maneuver T-handle stands at the command station")
	assert_true(t_handle.is_in_group(Grabber.GROUP))
	assert_not_null(main.get_node_or_null("Systems/ManeuverControl"), "crew translation reaches the OAMS TCAs")
	var hatch: Node3D = main._controls.get("HatchHandle")
	assert_not_null(hatch, "the hatch handle is on the command pilot's hatch")
	assert_eq(int(Bus.get_value("ctl.hatch.handle", -1)), 0, "latched at start")


func test_pad_start_is_cold() -> void:
	var main = _boot("prelaunch")
	assert_eq(Bus.get_value("mission.phase"), "prelaunch")
	assert_almost_eq(Bus.get_value("elec.bus.main.volts", 0.0), 0.0, 1e-6, "no batteries on the bus until the crew switches them")
	assert_false(main.get_node("CabinLight").visible)
	assert_eq(main._guide.selected_index, 1, "pad start opens the electrical checklist")
	assert_eq(Bus.get_value("present.checklist.next_control"), "Sect1Pwr")


func test_visible_guide_finds_actual_control_and_observes_crew_actions() -> void:
	var main = _boot("orbit_coast")
	var guide: Node = main._guide
	var assist: Node = main.get_node("Presentation/ChecklistAssist")
	assert_eq(guide.selected_index, 0, "every orbit start offers familiarization")
	assert_true(assist.can_acknowledge())
	for i in range(3):
		main._continue_checklist()
	assert_eq(Bus.get_value("present.checklist.next_control"), "MainBatt1")
	var rig: Node = main._rig
	var camera: Camera3D = rig.get_node("Camera3D")
	var initial_pose := camera.transform
	var command_epoch: int = Bus.command_epoch
	guide.inspect_current()
	assert_true(rig.is_inspecting())
	assert_lt(camera.fov, 90.0)
	assert_eq(camera.position, initial_pose.origin, "Find turns and magnifies from the same seat")
	assert_eq(Bus.command_epoch, command_epoch, "reading does not operate a control")
	# The orbit start leaves the main batteries OFF; OFF sits between TEST
	# (down) and ON (up), so the crew's down throw reaches TEST, not OFF.
	main._controls["MainBatt1"].actuate_far(-1)
	SimClock.advance(0.02)
	assert_eq(assist.step, 3, "TEST is not the requested OFF")
	main._controls["MainBatt1"].actuate_far(1)
	SimClock.advance(0.02)
	assert_eq(assist.step, 4, "actual OFF action advances to ON")
	main._controls["MainBatt1"].actuate_far(1)
	SimClock.advance(0.02)
	assert_eq(assist.step, 5, "actual ON action advances to the next note")
	rig.end_inspection()
	assert_eq(camera.transform, initial_pose)


func test_fine_keyboard_input_can_follow_ten_percent_orbit_practice() -> void:
	var main = _boot("orbit_coast")
	var input: Node = main.get_node("HandControllerInput")
	get_viewport().gui_release_focus()
	Input.parse_input_event(_key(KEY_K))
	Input.flush_buffered_events()
	assert_true(Input.is_key_pressed(KEY_K), "keyboard event is registered")
	input._process(0.0)
	assert_eq(Bus.get_value("ctl.hand_controller.pitch"), 1.0)
	Input.parse_input_event(_key(KEY_SHIFT))
	Input.flush_buffered_events()
	input._process(0.0)
	assert_almost_eq(Bus.get_value("ctl.hand_controller.pitch"), 0.1, 0.00001)
	Input.parse_input_event(_key(KEY_K, false))
	Input.parse_input_event(_key(KEY_SHIFT, false))
	Input.flush_buffered_events()
	input._process(0.0)
	assert_eq(Bus.get_value("ctl.hand_controller.pitch"), 0.0)


func test_loading_flight_restarts_guide_and_preserves_live_menu_preferences() -> void:
	var main = _boot("orbit_coast")
	main._checkpoint_path = "user://checklist_main_test.json"
	main._menu.highlight_enabled = false
	main._menu.publish_state()
	main._unhandled_input(_key(KEY_F5))
	main._continue_checklist()
	main._continue_checklist()
	assert_eq(main.get_node("Presentation/ChecklistAssist").step, 2)
	main._unhandled_input(_key(KEY_F9))
	assert_eq(main.get_node("Presentation/ChecklistAssist").step, 0)
	assert_false(Bus.get_value("present.checklist.highlight_enabled", true))
	assert_eq(Bus.get_value("present.checklist.total"), 15)


## Phase jump from the wrist menu: a fresh scene replaces the flight, loads
## the mission checkpoint for retro prep / entry and opens that phase's guide.
func _jump(main: Node, phase_id: String) -> Node:
	var replaced: Array = []
	main.flight_restarted.connect(func(r): replaced.append(r))
	main._menu.phase_jump.call(phase_id)
	await get_tree().process_frame
	assert_eq(replaced.size(), 1, phase_id + ": the flight was replaced")
	return replaced[0] if replaced.size() > 0 else null


func test_wrist_phase_jump_starts_each_phase_fresh() -> void:
	var main = _boot("orbit_coast")
	main._menu.highlight_enabled = false
	main._menu.publish_state()
	# phase id -> mission phase after the jump, GET floor (checkpoint starts)
	var expect := {
		"retro_prep": ["retro_prep", 400.0],
		"entry_interface": ["reentry", 1000.0],
		"prelaunch": ["prelaunch", -INF],
		"orbit_coast": ["orbit_coast", -INF],
	}
	var current: Node = main
	for phase_id in ["retro_prep", "entry_interface", "prelaunch", "orbit_coast"]:
		current._menu.phase_index = WristMenu.PHASES.map(func(p): return p[0]).find(phase_id)
		var next: Node = await _jump(current, phase_id)
		if next == null:
			return
		if current != main:
			current.queue_free()
		current = next
		assert_eq(Bus.get_value("mission.phase"), expect[phase_id][0], phase_id)
		assert_true(bool(Bus.get_value("checkpoint.ok", true)), phase_id + ": " + str(Bus.get_value("checkpoint.error", "")))
		assert_gt(SimClock.get_seconds, float(expect[phase_id][1]), phase_id + ": the checkpoint's GET")
		assert_eq(current.get_node("Presentation/ChecklistAssist").path, current.PHASE_JUMPS[phase_id][2], phase_id + " opens its guide")
		assert_eq(current._menu.phase_choice(), phase_id, "the destination carries over for a repeat")
		assert_false(bool(Bus.get_value("present.checklist.highlight_enabled", true)), "menu preferences carry over")
	current.queue_free()


func test_wrist_menu_quit_is_wired() -> void:
	var main = _boot("orbit_coast")
	assert_true(main._menu.quit_app.is_valid())
	assert_eq(main._menu.quit_app.get_method(), "_quit")


func test_phase_jump_keeps_one_acceptance_record_and_the_session() -> void:
	var main = _boot("orbit_coast")
	Bus.set_value("player.xr_session", true)
	Bus.set_value("player.xr_refresh_hz", 90.0)
	var rec: Node = main.get_node("Presentation/VrAcceptanceRecorder")
	rec.record["session_begun_after_s"] = 1.5
	rec.record["recenters"].append({"n": 1})
	Bus.set_value("player.grab_actuations", 2)
	Bus.set_value("player.haptic.touch", 4)
	rec._process(0.011)
	Bus.set_value("present.menu.opened_by", "button")
	var next: Node = await _jump(main, "retro_prep")
	if next == null:
		return
	var rec2: Node = next.get_node("Presentation/VrAcceptanceRecorder")
	assert_ne(rec2, rec)
	assert_eq(rec2.record["session_begun_after_s"], 1.5, "S2 evidence survives the jump")
	assert_eq(rec2.record["recenters"].size(), 1, "S3 evidence survives")
	assert_eq(rec2.record["menu_opened_by"], ["button"])
	assert_eq(int(rec2.record["flights"]), 2)
	assert_true(bool(Bus.get_value("player.xr_session")), "the running session stays published")
	assert_eq(float(Bus.get_value("player.xr_refresh_hz")), 90.0)
	Bus.set_value("player.grab_actuations", 1)   # the new flight's counter restarts
	Bus.set_value("player.haptic.touch", 1)
	rec2._process(0.011)
	assert_eq(int(rec2.record["grab"]["count"]), 3, "grabs add across flights")
	assert_eq(int(rec2.record["haptics"]["touch"]), 5, "so do haptic pulses")
	next.queue_free()
