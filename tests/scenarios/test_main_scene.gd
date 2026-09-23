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
	var near := 0
	for c in main._controls.values():
		if c.global_position.distance_to(cam.global_position) < 1.2:
			near += 1
	assert_eq(near, main._controls.size(), "every control within reach of the eye point")
	assert_gt(Bus.get_value("elec.bus.main.volts", 0.0), 20.0, "main bus live on a direct orbit start")
	assert_true(Bus.get_value("elec.cabin_lights.on", false), "cabin lights on")
	assert_true(main.get_node("CabinLight").visible, "cabin light follows the bus")
	assert_true(Bus.get_value("ace.active", false), "ACE powered")
	assert_eq(main._controls["AttControl"].position_index, 2, "RATE CMD selected")
	var stick: Node3D = main._controls.get("AttHandController")
	assert_not_null(stick, "the attitude hand controller stands on the centre console")
	assert_true(stick.is_in_group(Grabber.GROUP), "and can be grabbed")
	var t_handle: Node3D = main._controls.get("ManeuverController")
	assert_not_null(t_handle, "the maneuver T-handle stands at the command station")
	assert_true(t_handle.is_in_group(Grabber.GROUP))
	assert_not_null(main.get_node_or_null("Systems/ManeuverControl"), "crew translation reaches the OAMS TCAs")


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
	main._controls["MainBatt1"].actuate_far(-1)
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
