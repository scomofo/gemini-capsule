## M5B: the wrist/palm menu drives comfort settings, seated-height
## calibration and the clock without touching truth; settings persist; the
## checklist highlight follows the next control and obeys authentic mode.
extends GutTest

const MENU := preload("res://src/presentation/wrist_menu.gd")
const COMFORT := preload("res://src/presentation/comfort.gd")
const HIGHLIGHT := preload("res://src/presentation/checklist_highlight.gd")
const DESKTOP_RIG := preload("res://scenes/player/desktop_rig.tscn")
const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")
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
