## Grab interaction, headless (VR_INTERACTION.md §3): a Grabber closing on
## the attitude hand controller maps the hand's pose to stick deflection,
## springs back on release, yields the thumbstick/keyboard input while held,
## obeys the time-acceleration lock, and a tracked hand's fist grabs while
## suppressing pinch.
extends GutTest

const STICK := preload("res://scenes/controls/hand_controller.tscn")
const HCI := preload("res://src/interaction/hand_controller_input.gd")

var root: Node3D
var stick: Node3D
var grabber: Grabber


func before_each() -> void:
	Bus.reset()
	SimClock.rate = 1.0
	root = Node3D.new()
	add_child_autofree(root)
	stick = STICK.instantiate()
	stick.channel = "ctl.hand_controller.pitch"
	# The console mount from the working datum: +Z up, +Y forward.
	stick.transform = CabinDatum.new().hand_controller_mount
	root.add_child(stick)
	stick.set_process(false)
	grabber = Grabber.new()
	root.add_child(grabber)


func after_each() -> void:
	SimClock.rate = 1.0


## A hand pose at the grip, displaced in the stick's local frame and turned
## about the stick axis by twist_deg.
func _hand(local_offset: Vector3 = Vector3.ZERO, twist_deg: float = 0.0) -> Transform3D:
	var frame: Transform3D = stick.global_transform
	var basis := frame.basis * Basis(Vector3.BACK, deg_to_rad(twist_deg))
	return Transform3D(basis, frame * (Vector3(0, 0, stick.GRIP_Z) + local_offset))


func _grab_at(pose: Transform3D) -> void:
	grabber.global_transform = pose
	grabber.update(true)


func _deflection() -> Vector3:
	return Vector3(float(Bus.get_value("ctl.hand_controller.pitch", 0.0)),
		float(Bus.get_value("ctl.hand_controller.yaw", 0.0)),
		float(Bus.get_value("ctl.hand_controller.roll", 0.0)))


func test_closing_at_the_grip_grabs_and_holds_neutral() -> void:
	_grab_at(_hand())
	assert_eq(grabber.held, stick)
	assert_true(Bus.get_value("player.hand_controller_grabbed"))
	assert_true(Bus.get_value("player.grab.right"))
	assert_eq(int(Bus.get_value("player.grab_actuations")), 1)
	assert_almost_eq(_deflection(), Vector3.ZERO, Vector3.ONE * 1e-6)


func test_grip_motion_and_twist_map_to_pitch_roll_yaw() -> void:
	_grab_at(_hand())
	var half: float = tan(deg_to_rad(5.0)) * float(stick.GRIP_Z)   # half of the 10 deg full scale
	grabber.global_transform = _hand(Vector3(0, half, 0))
	grabber.update(true)
	assert_almost_eq(_deflection().x, -0.5, 0.02, "grip forward is nose down")
	grabber.global_transform = _hand(Vector3(half, 0, 0))
	grabber.update(true)
	assert_almost_eq(_deflection().z, 0.5, 0.02, "grip right is roll right")
	assert_almost_eq(_deflection().x, 0.0, 0.02)
	grabber.global_transform = _hand(Vector3.ZERO, -5.0)
	grabber.update(true)
	assert_almost_eq(_deflection().y, 0.5, 0.02, "clockwise twist (pilot's view) is yaw right")
	grabber.global_transform = _hand(Vector3(0, -4.0 * half, 0))
	grabber.update(true)
	assert_eq(_deflection().x, 1.0, "deflection clamps at full scale")


func test_grab_offset_is_kept_so_the_stick_does_not_jump() -> void:
	# Closing a few centimetres off the grip centre still starts at neutral.
	_grab_at(_hand(Vector3(0.02, -0.01, 0.015)))
	assert_eq(grabber.held, stick)
	assert_almost_eq(_deflection(), Vector3.ZERO, Vector3.ONE * 1e-6)


func test_release_springs_back_and_hands_input_back() -> void:
	_grab_at(_hand())
	grabber.global_transform = _hand(Vector3(0.01, 0.01, 0))
	grabber.update(true)
	assert_ne(_deflection(), Vector3.ZERO)
	grabber.update(false)
	assert_null(grabber.held)
	assert_eq(_deflection(), Vector3.ZERO, "spring return publishes neutral")
	assert_false(Bus.get_value("player.hand_controller_grabbed"))
	assert_false(Bus.get_value("player.grab.right"))
	stick._process(0.0)
	assert_true(stick.get_node("Stick").basis.is_equal_approx(Basis.IDENTITY))


func test_an_open_hand_or_one_out_of_reach_grabs_nothing() -> void:
	grabber.global_transform = _hand(Vector3(0, 0, 0.2))
	grabber.update(true)
	assert_null(grabber.held, "20 cm from the grip is out of reach")
	grabber.update(false)
	grabber.global_transform = _hand()
	assert_null(grabber.update(false), "an open hand never grabs")


func test_stick_input_yields_while_held() -> void:
	var hci: Node = HCI.new()
	add_child_autofree(hci)
	hci.set_process(false)
	_grab_at(_hand())
	grabber.global_transform = _hand(Vector3(0, 0.01, 0))
	grabber.update(true)
	var held := _deflection()
	hci._process(0.0)
	assert_eq(_deflection(), held, "keyboard/thumbstick input does not overwrite the held stick")
	grabber.update(false)
	hci._process(0.0)
	assert_eq(_deflection(), Vector3.ZERO, "input resumes after release")


func test_time_acceleration_lock_refuses_and_releases() -> void:
	SimClock.rate = 1000.0
	_grab_at(_hand())
	assert_null(grabber.held, "controls stay locked above 10x")
	grabber.update(false)
	SimClock.rate = 1.0
	_grab_at(_hand())
	assert_eq(grabber.held, stick)
	SimClock.rate = 1000.0
	grabber.update(true)
	assert_null(grabber.held, "a held stick lets go when the lock engages")
	assert_eq(_deflection(), Vector3.ZERO)


func test_stick_shows_thumbstick_deflection_when_not_held() -> void:
	Bus.set_value("ctl.hand_controller.pitch", -1.0)
	stick._process(0.0)
	var axis: Vector3 = stick.get_node("Stick").basis * Vector3.BACK
	assert_almost_eq(rad_to_deg(atan2(axis.y, axis.z)), 10.0, 0.01, "full nose-down tilts the stick 10 deg forward")


func test_fingertip_touch_does_not_deflect() -> void:
	assert_eq(stick._touch_direction(Vector3(0, 1, 0)), 0)
	assert_eq(stick._touch_direction(Vector3(0, 0, -1)), 0)


func test_tracked_fist_grabs_and_suppresses_pinch() -> void:
	var tracker := XRHandTracker.new()
	tracker.name = &"/user/hand_tracker/right"
	tracker.hand = XRPositionalTracker.TRACKER_HAND_RIGHT
	XRServer.add_tracker(tracker)
	var h := TrackedHand.new()
	h.hand = TrackedHand.Hand.RIGHT
	root.add_child(h)
	h.set_process(false)
	h.set_physics_process(false)
	# A fist whose palm sits on the grip: every fingertip curled 3 cm from the
	# palm, thumb tip against the index (which would otherwise pinch).
	var palm: Vector3 = _hand().origin
	var valid := XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID | XRHandTracker.HAND_JOINT_FLAG_POSITION_TRACKED
	for j in XRHandTracker.HAND_JOINT_MAX:
		tracker.set_hand_joint_flags(j, valid)
		tracker.set_hand_joint_transform(j, Transform3D(Basis.IDENTITY, palm + Vector3(0, -0.03, 0)))
	tracker.set_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM, Transform3D(Basis.IDENTITY, palm))
	tracker.has_tracking_data = true
	h.update_pose()
	h.update_grab()
	h.update_pinch()
	assert_true(h.fist)
	assert_eq(h.grabber.held, stick, "the fist took the stick")
	assert_false(h.pinching, "a fist never pinches")
	# Open the hand: fingertips 9 cm out.
	for j in [XRHandTracker.HAND_JOINT_MIDDLE_FINGER_TIP, XRHandTracker.HAND_JOINT_RING_FINGER_TIP,
			XRHandTracker.HAND_JOINT_PINKY_FINGER_TIP]:
		tracker.set_hand_joint_transform(j, Transform3D(Basis.IDENTITY, palm + Vector3(0, 0.09, 0)))
	h.update_pose()
	h.update_grab()
	assert_false(h.fist)
	assert_null(h.grabber.held)
	assert_false(Bus.get_value("player.hand_controller_grabbed"))
	XRServer.remove_tracker(tracker)


func test_console_grip_is_within_the_command_pilots_reach() -> void:
	var d := CabinDatum.new()
	var grip: Vector3 = d.hand_controller_mount * Vector3(0, 0, stick.GRIP_Z)
	assert_lt(grip.distance_to(d.shoulder_cmd()), d.reach,
		"the command pilot reaches the grip (datum reach radius)")


func test_ownership_survives_a_bus_reset_while_held() -> void:
	# Checkpoint restore resets bus values while the hand keeps holding.
	var hci: Node = HCI.new()
	add_child_autofree(hci)
	hci.set_process(false)
	_grab_at(_hand())
	grabber.global_transform = _hand(Vector3(0, 0.01, 0))
	Bus.reset_values_only()
	grabber.update(true)
	assert_true(Bus.get_value("player.hand_controller_grabbed"), "the held stick reasserts ownership")
	var held := _deflection()
	assert_ne(held, Vector3.ZERO)
	hci._process(0.0)
	assert_eq(_deflection(), held, "input still yields to the held stick after the reset")


func test_invalid_fist_joints_hold_the_fist_state() -> void:
	var tracker := XRHandTracker.new()
	tracker.name = &"/user/hand_tracker/right"
	tracker.hand = XRPositionalTracker.TRACKER_HAND_RIGHT
	XRServer.add_tracker(tracker)
	var h := TrackedHand.new()
	h.hand = TrackedHand.Hand.RIGHT
	root.add_child(h)
	h.set_process(false)
	h.set_physics_process(false)
	var palm: Vector3 = _hand().origin
	var valid := XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID | XRHandTracker.HAND_JOINT_FLAG_POSITION_TRACKED
	for j in XRHandTracker.HAND_JOINT_MAX:
		tracker.set_hand_joint_flags(j, valid)
		tracker.set_hand_joint_transform(j, Transform3D(Basis.IDENTITY, palm + Vector3(0, -0.03, 0)))
	tracker.set_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM, Transform3D(Basis.IDENTITY, palm))
	tracker.has_tracking_data = true
	h.update_pose()
	h.update_grab()
	assert_true(h.fist)
	assert_eq(h.grabber.held, stick)
	# The ring tip drops out and its stale transform reads as an open hand.
	tracker.set_hand_joint_flags(XRHandTracker.HAND_JOINT_RING_FINGER_TIP, 0)
	tracker.set_hand_joint_transform(XRHandTracker.HAND_JOINT_RING_FINGER_TIP, Transform3D(Basis.IDENTITY, palm + Vector3(0, 0.5, 0)))
	h.update_pose()
	h.update_grab()
	assert_true(h.fist, "an invalid joint neither opens nor closes the fist")
	assert_eq(h.grabber.held, stick, "and the stick stays held")
	XRServer.remove_tracker(tracker)


func test_rig_grabbers_follow_the_grip_pose() -> void:
	var rig: XROrigin3D = preload("res://scenes/player/xr_rig.tscn").instantiate()
	add_child_autofree(rig)
	for side in ["LeftHand", "RightHand"]:
		var g: Grabber = rig.grabbers[side]
		var parent := g.get_parent() as XRController3D
		assert_not_null(parent)
		assert_eq(parent.pose, &"grip_pose", "%s grabber tracks the grip pose, not aim" % side)
		assert_eq(parent.tracker, (rig.get_node(side) as XRController3D).tracker)
