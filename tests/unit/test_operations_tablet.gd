## Feed optical poses to the tablet and exercise actual SubViewport buttons.
extends GutTest

const TABLET := preload("res://src/operations/tablet.gd")
const CENTRE := Vector2(TABLET.SIZE) * 0.5
var tracker: XRHandTracker
var tablet: TABLET
var scroll: ScrollContainer
var clicks := 0


class Flight extends Node:
	var _rig := Node3D.new()
	var _guide := {"camera": Node3D.new()}


func before_each() -> void:
	Bus.reset()
	clicks = 0
	tracker = XRHandTracker.new()
	tracker.name = &"/user/hand_tracker/right"
	tracker.hand = XRPositionalTracker.TRACKER_HAND_RIGHT
	XRServer.add_tracker(tracker)
	var host: Flight = add_child_autofree(Flight.new())
	host.add_child(host._rig)
	host._rig.add_child(host._guide.camera)
	var controller := XRController3D.new()
	controller.name = "RightHand"
	controller.tracker = &"right_hand"
	host._rig.add_child(controller)
	var hand := TrackedHand.new()
	hand.name = "TrackedRightHand"
	hand.hand = TrackedHand.Hand.RIGHT
	host._rig.add_child(hand)
	hand.set_process(false)
	hand.set_physics_process(false)
	tablet = TABLET.new()
	host.add_child(tablet)
	var viewport := tablet.setup(host)
	var action := Button.new()
	action.size = Vector2(140, 60)
	action.position = CENTRE - action.size * 0.5
	action.pressed.connect(func(): clicks += 1)
	viewport.add_child(action)
	var rail := VBoxContainer.new()
	rail.position = Vector2(30, 140)
	rail.size = Vector2(160, 420)
	viewport.add_child(rail)
	scroll = ScrollContainer.new()
	scroll.position = Vector2(700, 30)
	scroll.size = Vector2(350, 340)
	var content := Control.new()
	content.custom_minimum_size.y = 1400
	scroll.add_child(content)
	viewport.add_child(scroll)
	tablet.attach_scroll(rail, scroll)
	tablet.tracking_lost.connect(tablet.set_open.bind(false))
	tablet.set_open(true)
	tablet.set_process(false)
	await get_tree().process_frame


func after_each() -> void:
	XRServer.remove_tracker(tracker)


func _point(pixel: Vector2, gap: float) -> void:
	var offset := (pixel - CENTRE) * TABLET.WIDTH / TABLET.SIZE.x
	var wrist := Vector3(offset.x, -offset.y, -0.2)
	var joints := {
		XRHandTracker.HAND_JOINT_WRIST: Vector3.ZERO,
		XRHandTracker.HAND_JOINT_PALM: Vector3(0, 0, -0.035),
		XRHandTracker.HAND_JOINT_INDEX_FINGER_PHALANX_PROXIMAL: Vector3(0, 0, -0.05),
		XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP: Vector3(0, 0, -0.12),
		XRHandTracker.HAND_JOINT_THUMB_TIP: Vector3(gap, 0, -0.12),
	}
	for id in joints:
		tracker.set_hand_joint_flags(id, XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID)
		tracker.set_hand_joint_transform(id, Transform3D(Basis.IDENTITY, wrist + joints[id]))
	tracker.has_tracking_data = true
	tablet._tracked.update_pose()
	tablet._process(0.016)


func test_hand_pinch_and_scroll_without_a_controller() -> void:
	_point(CENTRE, 0.01)
	assert_false(tablet.down, "opening pinch cannot activate another control")
	_point(CENTRE, 0.06)
	assert_true(tablet.cursor.visible)
	assert_true(tablet._hand_nav.visible)
	_point(CENTRE, 0.01)
	assert_true(tablet.down)
	_point(CENTRE, 0.024)
	assert_true(tablet.down, "pinch hysteresis")
	_point(CENTRE, 0.06)
	assert_eq(clicks, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	for index in [2, 1]:
		var b: Button = tablet._hand_nav.get_child(index)
		var centre := b.get_global_rect().get_center()
		_point(centre, 0.06)
		_point(centre, 0.01)
		_point(centre, 0.06)
		assert_eq(scroll.scroll_vertical, 255 if index == 2 else 0)


func test_lost_tracking_cancels_press_and_dismisses_after_grace() -> void:
	_point(CENTRE, 0.06)
	_point(CENTRE, 0.01)
	assert_true(tablet.down)
	tracker.has_tracking_data = false
	tablet._tracked.update_pose()
	tablet._process(1.0)
	assert_false(tablet.down)
	assert_eq(clicks, 0)
	assert_true(tablet.display.visible)
	assert_true(tablet._lost.visible)
	_point(CENTRE, 0.01)
	assert_false(tablet.down)
	assert_false(tablet._lost.visible)
	tracker.has_tracking_data = false
	tablet._tracked.update_pose()
	tablet._process(TABLET.LOSS_TIMEOUT)
	assert_false(tablet.display.visible)
	assert_eq(clicks, 0)


func test_loss_during_slider_drag_preserves_the_last_value() -> void:
	var slider := HSlider.new()
	slider.position = Vector2(360, 100)
	slider.size = Vector2(300, 60)
	tablet.viewport.add_child(slider)
	var centre := slider.get_global_rect().get_center()
	_point(centre, 0.06)
	_point(centre, 0.01)
	var level := slider.value
	assert_between(level, 45.0, 55.0)
	tracker.has_tracking_data = false
	tablet._tracked.update_pose()
	tablet._process(0.25)
	assert_eq(slider.value, level)


func test_a_hand_can_select_an_embedded_popup_item() -> void:
	var choice := OptionButton.new()
	choice.position = Vector2(300, 90)
	choice.size = Vector2(220, 44)
	choice.add_item("First")
	choice.add_item("Second")
	tablet.viewport.add_child(choice)
	var centre := choice.get_global_rect().get_center()
	_point(centre, 0.06)
	_point(centre, 0.01)
	_point(centre, 0.06)
	await get_tree().process_frame
	var popup := choice.get_popup()
	assert_true(popup.visible)
	var second := Vector2(popup.position) + Vector2(popup.size) * Vector2(0.5, 0.75)
	_point(second, 0.06)
	_point(second, 0.01)
	_point(second, 0.06)
	await get_tree().process_frame
	assert_eq(choice.selected, 1)


func test_controller_takes_over_when_the_optical_hand_disappears() -> void:
	var controller := XRControllerTracker.new()
	controller.name = &"right_hand"
	controller.hand = XRPositionalTracker.TRACKER_HAND_RIGHT
	XRServer.add_tracker(controller)
	controller.set_pose(&"default", Transform3D.IDENTITY, Vector3.ZERO, Vector3.ZERO, XRPose.XR_TRACKING_CONFIDENCE_HIGH)
	controller.set_input(&"trigger", 0.0)
	_point(CENTRE, 0.06)
	_point(CENTRE, 0.01)
	tracker.has_tracking_data = false
	tablet._tracked.update_pose()
	tablet._process(0.016)
	assert_false(tablet.down)
	assert_eq(clicks, 0)
	assert_false(tablet._hand_nav.visible)
	assert_true(tablet.cursor.visible)
	controller.set_input(&"trigger", 1.0)
	tablet._process(0.016)
	assert_true(tablet.down)
	controller.set_input(&"trigger", 0.0)
	tablet._process(0.016)
	assert_eq(clicks, 1)
	XRServer.remove_tracker(controller)
