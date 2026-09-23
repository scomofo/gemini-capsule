## Optical hand tracking, headless: a synthetic XRHandTracker stands in for
## the OpenXR XR_EXT_hand_tracking data, so the hand mesh, the fingertip
## interactor, pinch hysteresis, near and point-and-pinch actuation, and the
## controller hand-off are all exercised without a headset. Real tracking
## quality on the Vive XR Elite stays a VR_ACCEPTANCE.md gate.
extends GutTest

const XR_RIG := preload("res://scenes/player/xr_rig.tscn")
const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")
const BUTTON := preload("res://scenes/controls/pushbutton.tscn")

var tracker: XRHandTracker
var origin: Node3D


func before_each() -> void:
	Bus.reset()
	SimClock.rate = 1.0
	tracker = XRHandTracker.new()
	tracker.name = &"/user/hand_tracker/right"
	tracker.hand = XRPositionalTracker.TRACKER_HAND_RIGHT
	XRServer.add_tracker(tracker)
	origin = Node3D.new()
	add_child_autofree(origin)


func after_each() -> void:
	XRServer.remove_tracker(tracker)


## A plausible open right hand: wrist at [param wrist], fingers along -Z,
## thumb tip [param gap] metres from the index tip.
func _pose(wrist: Vector3, gap: float = 0.06) -> void:
	var valid := XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID | XRHandTracker.HAND_JOINT_FLAG_POSITION_TRACKED
	for j in XRHandTracker.HAND_JOINT_MAX:
		tracker.set_hand_joint_flags(j, valid)
		tracker.set_hand_joint_radius(j, 0.008)
	var set_j := func(j: int, p: Vector3) -> void:
		tracker.set_hand_joint_transform(j, Transform3D(Basis.IDENTITY, wrist + p))
	set_j.call(XRHandTracker.HAND_JOINT_WRIST, Vector3.ZERO)
	set_j.call(XRHandTracker.HAND_JOINT_PALM, Vector3(0, 0, -0.04))
	# Four fingers: metacarpal, proximal, intermediate, distal, tip.
	var base := [XRHandTracker.HAND_JOINT_INDEX_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_MIDDLE_FINGER_METACARPAL,
		XRHandTracker.HAND_JOINT_RING_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_PINKY_FINGER_METACARPAL]
	for f in 4:
		var x := -0.02 + 0.015 * f
		for k in 5:
			set_j.call(base[f] + k, Vector3(x, 0, -0.03 - 0.025 * k))
	# Thumb: metacarpal, proximal, distal, tip, ending gap metres from the index tip.
	var index_tip := Vector3(-0.02, 0, -0.13)
	for k in 4:
		set_j.call(XRHandTracker.HAND_JOINT_THUMB_METACARPAL + k,
			(index_tip + Vector3(-gap, 0, 0)).lerp(Vector3(-0.03, 0, -0.02), 1.0 - (k + 1) / 4.0))
	tracker.has_tracking_data = true


func _hand() -> TrackedHand:
	var h := TrackedHand.new()
	h.hand = TrackedHand.Hand.RIGHT
	origin.add_child(h)
	# The tests step pose and pinch explicitly; the rig test covers the
	# node's own per-frame processing.
	h.set_process(false)
	h.set_physics_process(false)
	return h


func _index_tip() -> Vector3:
	return tracker.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP).origin


func test_untracked_hand_hides_and_its_fingertip_cannot_touch() -> void:
	var h := _hand()
	tracker.has_tracking_data = false
	h.update_pose()
	assert_false(h.tracked)
	assert_false(h.visible)
	assert_false(h.fingertip.monitorable, "an untracked finger actuates nothing")
	assert_eq(Bus.get_value("player.hand_tracking.right"), false)


func test_tracked_hand_builds_a_mesh_and_rides_the_fingertip_on_the_index_tip() -> void:
	var h := _hand()
	_pose(Vector3(0.1, 1.0, -0.3))
	h.update_pose()
	assert_true(h.tracked)
	assert_true(h.visible)
	assert_true(h.fingertip.monitorable)
	assert_almost_eq(h.fingertip.position.distance_to(_index_tip()), 0.0, 1e-5)
	var bones := 0
	var joints := 0
	for c in h.get_children():
		if c is MeshInstance3D and c.visible:
			if str(c.name).begins_with("Bone"):
				bones += 1
			else:
				joints += 1
	assert_eq(joints, 25, "every joint but the palm is drawn")
	assert_eq(bones, 24, "one bone per parented joint")
	assert_eq(Bus.get_value("player.hand_tracking.right"), true)


func test_pinch_has_hysteresis() -> void:
	var h := _hand()
	_pose(Vector3(0, 1, 0), 0.06)
	h.update_pose()
	h.update_pinch()
	assert_false(h.pinching)
	_pose(Vector3(0, 1, 0), 0.01)
	h.update_pose()
	h.update_pinch()
	assert_true(h.pinching, "closes below 1.5 cm")
	_pose(Vector3(0, 1, 0), 0.025)
	h.update_pose()
	h.update_pinch()
	assert_true(h.pinching, "jitter between the thresholds does not open it")
	_pose(Vector3(0, 1, 0), 0.04)
	h.update_pose()
	h.update_pinch()
	assert_false(h.pinching, "opens above 3 cm")


func test_pinch_on_a_switch_flips_it() -> void:
	var h := _hand()
	_pose(Vector3(0, 1, 0), 0.06)
	h.update_pose()
	var sw: Node3D = TOGGLE.instantiate()
	sw.channel = "ctl.test.pinch_toggle"
	origin.add_child(sw)
	# Put the switch where the pinch point will be.
	_pose(Vector3(0, 1, 0), 0.01)
	sw.position = h.pinch_point()
	await get_tree().physics_frame
	await get_tree().physics_frame
	h.update_pose()
	var before: int = sw.position_index
	h.update_pinch()
	assert_eq(h.held, sw, "the pinched control is held")
	assert_ne(sw.position_index, before, "pinch cycles the toggle")
	assert_eq(int(Bus.get_value("player.pinch_actuations")), 1)
	assert_eq(Bus.get_value("player.last_pinch_channel"), "ctl.test.pinch_toggle")


func test_point_and_pinch_reaches_a_far_momentary_button_and_releases_it() -> void:
	var h := _hand()
	_pose(Vector3(0, 1, 0), 0.01)
	h.update_pose()
	var ray := h.pointing_ray()
	var b: Node3D = BUTTON.instantiate()
	b.channel = "ctl.test.pinch_button"
	origin.add_child(b)
	b.position = ray[0] + ray[1] * 0.8   # 80 cm down the pointing ray
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_null(h.near_control(), "nothing at the fingertips")
	assert_eq(h.far_control(), b, "the pointing ray finds the button")
	h.update_pinch()
	assert_true(b.pressed, "held while pinched")
	_pose(Vector3(0, 1, 0), 0.06)
	h.update_pose()
	h.update_pinch()
	assert_false(b.pressed, "a momentary button springs back when the pinch opens")
	assert_null(h.held)


func test_pinch_respects_the_time_acceleration_lock() -> void:
	var h := _hand()
	_pose(Vector3(0, 1, 0), 0.06)
	h.update_pose()
	var sw: Node3D = TOGGLE.instantiate()
	sw.channel = "ctl.test.locked_toggle"
	origin.add_child(sw)
	_pose(Vector3(0, 1, 0), 0.01)
	sw.position = h.pinch_point()
	await get_tree().physics_frame
	await get_tree().physics_frame
	h.update_pose()
	SimClock.rate = 1000.0
	var before: int = sw.position_index
	h.update_pinch()
	SimClock.rate = 1.0
	assert_eq(sw.position_index, before, "controls stay locked above 10x")
	assert_null(h.held)


func test_rig_hands_off_between_controller_and_tracked_hand() -> void:
	var rig: XROrigin3D = XR_RIG.instantiate()
	add_child_autofree(rig)
	await get_tree().process_frame
	var th: TrackedHand = rig.tracked_hands["RightHand"]
	assert_not_null(th)
	var controller_tip: Area3D = rig.get_node("RightHand/Fingertip")
	tracker.has_tracking_data = false
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(controller_tip.monitorable, "controller fingertip active without hand tracking")
	_pose(Vector3(0, 1, 0))
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(th.tracked)
	assert_false(controller_tip.monitorable, "controller fingertip stands down while the hand is tracked")
	assert_false(rig.get_node("RightHand/Mesh").visible)
