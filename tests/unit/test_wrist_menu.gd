## M5B: the wrist/palm menu drives comfort settings, seated-height
## calibration and the clock without touching truth; settings persist; the
## checklist highlight follows the next control and obeys authentic mode.
extends GutTest

const MENU := preload("res://src/presentation/wrist_menu.gd")
const COMFORT := preload("res://src/presentation/comfort.gd")
const HIGHLIGHT := preload("res://src/presentation/checklist_highlight.gd")
const DESKTOP_RIG := preload("res://scenes/player/desktop_rig.tscn")
const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")
const PUSHBUTTON := preload("res://scenes/controls/pushbutton.tscn")
const SETTINGS := "user://comfort_test.json"

var _rig: Node3D
var _cam: Node3D
var _comfort: Node
var _menu: WristMenu


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	_rig = add_child_autofree(DESKTOP_RIG.instantiate())
	_cam = _rig.get_node("Camera3D")
	_comfort = COMFORT.new()
	_cam.add_child(_comfort)
	_menu = MENU.new()
	_menu.settings_path = SETTINGS
	_menu.setup(_rig, _comfort, _cam, null, Callable())


func after_each() -> void:
	if FileAccess.file_exists(SETTINGS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func test_builds_every_button_hidden_on_the_desktop() -> void:
	for b in WristMenu.BUTTONS:
		assert_not_null(_menu.get_node_or_null(b[0]), b[0])
	assert_false(_menu.is_shown(), "desktop menu starts hidden (M shows it)")
	assert_false(Bus.get_value("present.menu.visible"))
	_menu._set_shown(true)
	assert_true(Bus.get_value("present.menu.visible"))
	_menu.activate("hide")
	assert_false(_menu.is_shown())


func test_controller_menu_button_toggles_and_pins() -> void:
	_menu._on_hand_button("menu_button")
	assert_true(_menu.is_shown())
	_menu._on_hand_button("trigger_click")
	assert_true(_menu.is_shown(), "other buttons ignored")
	_menu._on_hand_button("menu_button")
	assert_false(_menu.is_shown())


func test_dismissal_survives_palm_facing_frames_and_rearms_after_turning_away() -> void:
	var hand := Node3D.new()
	_rig.add_child(hand)
	_menu.hand = hand
	hand.global_position = _cam.global_position - Vector3.RIGHT
	for dismiss in ["menu_button", "hide"]:
		_menu._process(0.02)
		assert_true(_menu.is_shown(), "palm opens menu")
		if dismiss == "hide":
			_menu.activate("hide")
		else:
			_menu._on_hand_button(dismiss)
		for i in range(3):
			_menu._process(0.02)
			assert_false(_menu.is_shown(), "dismissed menu stays closed while palm faces head")
		hand.rotation.y = PI
		_menu._process(0.02)
		assert_false(_menu.is_shown())
		hand.rotation.y = 0.0
		_menu._process(0.02)
		assert_true(_menu.is_shown(), "leaving and reentering gesture rearms it")
	_menu.activate("hide")
	_menu._on_hand_button("menu_button")
	assert_true(_menu.is_shown(), "button can reopen before palm moves away")
	hand.rotation.y = PI
	_menu._process(0.02)
	assert_true(_menu.is_shown(), "button-opened menu remains pinned")


func test_comfort_buttons_toggle_and_persist() -> void:
	assert_true(_comfort.vignette_enabled)
	_menu.activate("vignette")
	assert_false(_comfort.vignette_enabled)
	_menu.activate("horizon")
	assert_true(_comfort.horizon_aid)
	assert_true(Bus.get_value("present.comfort.horizon"))
	_menu.activate("authentic")
	assert_true(_comfort.authentic)
	assert_false(Bus.get_value("present.comfort.horizon"), "authentic overrides the aid")
	assert_true(FileAccess.file_exists(SETTINGS))
	# A fresh menu on a fresh comfort node reloads the same choices.
	var c2: Node = COMFORT.new()
	_cam.add_child(c2)
	var m2: WristMenu = MENU.new()
	m2.settings_path = SETTINGS
	m2.setup(_rig, c2, _cam, null, Callable())
	assert_false(c2.vignette_enabled)
	assert_true(c2.horizon_aid)
	assert_true(c2.authentic)


func test_new_flight_buttons_delegate_and_preferences_carry_without_a_file_write() -> void:
	var calls: Array = []
	_menu.guide_start = func(): calls.append("start")
	_menu.guide_cancel_start = func(): calls.append("cancel")
	var epoch := Bus.command_epoch
	_menu.activate("start_flight")
	_menu.activate("cancel_start")
	assert_eq(calls, ["start", "cancel"])
	var preferences := {"authentic": true, "vignette": false, "horizon": true,
		"highlight": false, "eye_height_offset_m": 0.06}
	_menu.apply_preferences(preferences)
	assert_eq(_menu.settings(), preferences)
	assert_eq(Bus.command_epoch, epoch)
	assert_false(FileAccess.file_exists(SETTINGS), "a new flight carries current choices without overwriting the saved file")


func test_eye_height_calibration_applies_on_recenter_and_is_clamped() -> void:
	assert_almost_eq(_cam.position.y, 0.0, 1e-9)
	_menu.activate("eye_up")
	_menu.activate("eye_up")
	assert_almost_eq(_rig.height_offset, 0.02, 1e-9)
	assert_almost_eq(_cam.position.y, 0.02, 1e-9, "recentered with the offset")
	assert_almost_eq(Bus.get_value("player.eye_height_offset_m"), 0.02, 1e-9)
	for i in range(40):
		_menu.activate("eye_down")
	assert_almost_eq(_rig.height_offset, -WristMenu.HEIGHT_LIMIT, 1e-9, "clamped")
	assert_almost_eq(_cam.position.x, 0.0, 1e-9, "only the height moves; never the cabin")


func test_clock_buttons() -> void:
	_menu.activate("faster")
	assert_gt(SimClock.rate, 1.0)
	_menu.activate("slower")
	assert_almost_eq(SimClock.rate, 1.0, 1e-9)
	_menu.activate("pause")
	assert_true(SimClock.paused)
	_menu.activate("pause")
	assert_false(SimClock.paused)


func test_actual_menu_buttons_remain_usable_at_locked_clock_rate() -> void:
	_menu._set_shown(true)
	SimClock.faster()
	SimClock.faster()
	assert_eq(SimClock.rate, 100.0)
	var slower: ControlBase = _menu.get_node("slower")
	slower.actuate_far(0)
	assert_eq(SimClock.rate, 10.0, "the real RATE - button exits the aircraft-control lock")
	assert_true(slower.pressed)
	slower.release()
	SimClock.faster()
	var pause_button: ControlBase = _menu.get_node("pause")
	pause_button.actuate_far(0)
	assert_true(SimClock.paused, "presentation controls also work while the flight controls are locked")
	pause_button.release()
	pause_button.actuate_far(0)
	assert_false(SimClock.paused)
	pause_button.release()


func test_near_menu_touch_works_at_locked_rate_but_aircraft_inputs_stay_locked() -> void:
	_menu._set_shown(true)
	SimClock.faster()
	SimClock.faster()
	var finger: Interactor = add_child_autofree(Interactor.new())
	finger.set_physics_process(false)
	var slower: ControlBase = _menu.get_node("slower")
	finger.velocity = slower.global_basis * Vector3(0, 0, -0.1)
	slower._on_area_entered(finger)
	assert_eq(SimClock.rate, 10.0, "XR fingertip path can also leave high acceleration")
	slower._on_area_exited(finger)
	assert_false(slower.pressed)
	SimClock.faster()
	var aircraft: ControlBase = PUSHBUTTON.instantiate()
	aircraft.channel = "ctl.test.flight_button"
	add_child_autofree(aircraft)
	aircraft.actuate_far(0)
	assert_false(Bus.get_value(aircraft.channel), "ordinary aircraft far input stays locked")
	aircraft.presentation_only = true
	aircraft.actuate_far(0)
	finger.velocity = Vector3(0, 0, -0.1)
	aircraft._on_area_entered(finger)
	assert_false(aircraft.pressed, "a presentation flag cannot exempt a bound flight control")
	assert_false(Bus.get_value(aircraft.channel))
	var unbound: ControlBase = add_child_autofree(PUSHBUTTON.instantiate())
	unbound.actuate_far(0)
	assert_false(unbound.pressed, "an empty channel alone does not grant the exemption")


func test_hidden_menu_buttons_ignore_far_and_near_input() -> void:
	var pause_button: ControlBase = _menu.get_node("pause")
	var finger: Interactor = add_child_autofree(Interactor.new())
	finger.set_physics_process(false)
	finger.velocity = pause_button.global_basis * Vector3(0, 0, -0.1)
	pause_button.actuate_far(0)
	pause_button._on_area_entered(finger)
	assert_false(SimClock.paused, "hidden menu cannot pause through a stale target")
	assert_false(pause_button.pressed, "hidden input leaves the button released")
	assert_false(pause_button.value)
	assert_eq(Bus.get_value("player.touch_actuations", 0), 0)
	_menu._set_shown(true)
	pause_button.actuate_far(0)
	assert_true(SimClock.paused, "showing the menu restores the same button")
	pause_button.release()


func test_hidden_menu_does_not_intercept_pointer_rays() -> void:
	var button: ControlBase = _menu.get_node("recenter")
	var touch: Area3D = button.get_node("Touch")
	var from: Vector3 = _cam.global_position
	var to: Vector3 = from + (button.global_position - from).normalized()
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	await get_tree().physics_frame
	await get_tree().process_frame
	assert_true(_rig.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),
		"hidden menu touch shapes are absent from pointer picking")
	assert_eq(touch.collision_layer, 0)
	assert_false(touch.monitorable)
	assert_false(touch.monitoring)
	_menu._set_shown(true)
	await get_tree().physics_frame
	await get_tree().process_frame
	var hit: Dictionary = _rig.get_world_3d().direct_space_state.intersect_ray(query)
	assert_eq(hit.get("collider"), touch, "the identical ray picks the visible button")
	_menu._set_shown(false)
	await get_tree().physics_frame
	await get_tree().process_frame
	assert_true(_rig.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),
		"closing the menu removes its restored touch layers again")


func test_hiding_a_near_pressed_button_releases_it_before_reopening() -> void:
	_menu._set_shown(true)
	var pause_button: ControlBase = _menu.get_node("pause")
	pause_button.retrigger_s = 0.0
	var finger: Interactor = add_child_autofree(Interactor.new())
	finger.set_physics_process(false)
	finger.velocity = pause_button.global_basis * Vector3(0, 0, -0.1)
	pause_button._on_area_entered(finger)
	assert_true(SimClock.paused)
	assert_true(pause_button.pressed)
	_menu._set_shown(false)
	assert_false(pause_button.pressed, "hiding releases a button without waiting for area_exited")
	assert_false(pause_button.value)
	assert_null(pause_button._touching)
	assert_true(SimClock.paused, "release does not issue a second pause action")
	_menu._set_shown(true)
	pause_button._on_area_entered(finger)
	assert_false(SimClock.paused, "the same button accepts the next genuine touch after reopening")
	pause_button._on_area_exited(finger)


func test_checklist_highlight_follows_next_control_and_obeys_authentic() -> void:
	var sw: Node3D = add_child_autofree(TOGGLE.instantiate())
	sw.position = Vector3(0.2, 0.1, -0.5)
	var hl: ChecklistHighlight = add_child_autofree(HIGHLIGHT.new())
	hl.controls = {"MainBatt1": sw}
	Bus.set_value("present.checklist.next_control", "MainBatt1")
	assert_true(Bus.get_value("present.checklist.highlight"))
	assert_lt(hl.get_node("Frame").global_position.distance_to(sw.global_position), 0.02)
	Bus.set_value("present.checklist.next_control", "NoSuchControl")
	assert_false(Bus.get_value("present.checklist.highlight"))
	Bus.set_value("present.checklist.next_control", "MainBatt1")
	_menu.activate("authentic")
	assert_false(Bus.get_value("present.checklist.highlight"), "authentic mode hides the highlight")
	_menu.activate("authentic")
	assert_true(Bus.get_value("present.checklist.highlight"))
	_menu.activate("highlight")
	assert_false(Bus.get_value("present.checklist.highlight"), "HILITE button turns it off")


func test_wrist_archive_button_delegates_without_time_or_control_changes() -> void:
	var requests := []
	_menu.archive_toggle = func(): requests.append(true)
	var epoch := Bus.command_epoch
	_menu.activate("archive")
	assert_eq(requests.size(), 1)
	assert_eq(Bus.command_epoch, epoch)
	assert_eq(SimClock.get_seconds, 0.0)
	assert_false(FileAccess.file_exists(SETTINGS))
