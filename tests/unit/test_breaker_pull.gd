## The library push-pull breaker opens only by a deliberate pull
## (VR_INTERACTION.md §3 pinch-and-pull, the breaker's own behaviour; A5 is
## now a lever throw), headless: a fingertip only pushes in; a pinch
## on the cap (controller trigger at the fingertip, or a tracked thumb-index
## pinch) plus PULL_M of hand travel out of the panel opens it.
extends GutTest

const BREAKER := preload("res://scenes/controls/circuit_breaker.tscn")
const STICK := preload("res://scenes/controls/hand_controller.tscn")

var root: Node3D
var cb: Node3D


func before_each() -> void:
	Bus.reset()
	SimClock.rate = 1.0
	root = Node3D.new()
	add_child_autofree(root)
	cb = BREAKER.instantiate()
	cb.channel = "ctl.test.cb"
	# Mounted on a panel facing +X (the breaker's +Z is out of the panel).
	cb.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0.2, 0.1, -0.3))
	root.add_child(cb)


func after_each() -> void:
	SimClock.rate = 1.0


func _pinch(kind: String = "pinch", on_controller: bool = false) -> Grabber:
	var g := Grabber.new()
	g.kind = kind
	if on_controller:
		var c := XRController3D.new()
		root.add_child(c)
		c.add_child(g)
	else:
		root.add_child(g)
	return g


## The cap plus [param out_m] along the breaker's outward axis.
func _at(out_m: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, cb.grab_point() + cb.global_basis.z * out_m)


func test_a_fingertip_only_pushes_in() -> void:
	assert_true(cb.closed)
	var tip := Interactor.new()
	root.add_child(tip)
	tip.velocity = cb.global_basis.z   # drawing the finger back out
	cb._on_area_entered(tip)
	assert_true(cb.closed, "a brush on the way out does not open it")
	cb.set_closed(false)
	cb._last_touch_time = -1.0
	tip.velocity = -cb.global_basis.z
	cb._on_area_entered(tip)
	assert_true(cb.closed, "pushing in closes it")


func test_pinch_and_pull_opens_once_per_pinch() -> void:
	var g := _pinch("pinch", true)
	g.global_transform = _at(0.0)
	g.update(true)
	assert_eq(g.held, cb, "the pinch takes the cap")
	assert_true(cb.closed, "taking hold alone changes nothing")
	g.global_transform = _at(0.006)
	g.update(true)
	assert_true(cb.closed, "6 mm is not a pull")
	g.global_transform = _at(0.012)
	g.update(true)
	assert_false(cb.closed, "12 mm out pulls it")
	assert_false(Bus.get_value("ctl.test.cb"))
	assert_eq(int(Bus.get_value("player.breaker_pulls", 0)), 1)
	assert_eq(Bus.get_value("player.last_pull_channel"), "ctl.test.cb")
	assert_eq(int(Bus.get_value("player.haptic.detent", 0)), 1, "the pull is felt")
	g.global_transform = _at(-0.02)
	g.update(true)
	assert_false(cb.closed, "one action per pinch: pushing back in the same pinch does nothing")
	g.update(false)
	g.global_transform = _at(0.0)
	g.update(true)
	g.global_transform = _at(-0.012)
	g.update(true)
	assert_true(cb.closed, "a new pinch pushed in closes it")
	assert_eq(int(Bus.get_value("player.breaker_pulls", 0)), 1, "a push is not a pull")
	assert_eq(int(Bus.get_value("player.grab_actuations", 0)), 0, "pinches are not grip grabs (A7)")


func test_only_a_pinch_takes_a_breaker_and_a_pinch_takes_no_stick() -> void:
	var grip := _pinch("grip")
	grip.global_transform = _at(0.0)
	grip.update(true)
	assert_null(grip.held, "a squeezed grip or fist does not take a breaker")
	var stick: Node3D = STICK.instantiate()
	stick.transform = CabinDatum.new().hand_controller_mount
	root.add_child(stick)
	stick.set_process(false)
	var pinch := _pinch()
	pinch.global_transform = Transform3D(Basis.IDENTITY, stick.grab_point())
	pinch.update(true)
	assert_null(pinch.held, "a pinch does not take the stick")


func test_time_acceleration_lock_refuses_the_pinch() -> void:
	SimClock.rate = 1000.0
	var g := _pinch()
	g.global_transform = _at(0.0)
	g.update(true)
	assert_null(g.held)
	g.global_transform = _at(0.02)
	g.update(true)
	assert_true(cb.closed)


func test_tracked_pinch_on_the_cap_pulls_instead_of_toggling() -> void:
	var tracker := XRHandTracker.new()
	tracker.name = &"/user/hand_tracker/right"
	tracker.hand = XRPositionalTracker.TRACKER_HAND_RIGHT
	XRServer.add_tracker(tracker)
	var h := TrackedHand.new()
	h.hand = TrackedHand.Hand.RIGHT
	root.add_child(h)
	h.set_process(false)
	h.set_physics_process(false)
	var valid := XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID | XRHandTracker.HAND_JOINT_FLAG_POSITION_TRACKED
	var put := func(out_m: float, gap: float) -> void:
		var p: Vector3 = cb.grab_point() + cb.global_basis.z * out_m
		for j in XRHandTracker.HAND_JOINT_MAX:
			tracker.set_hand_joint_flags(j, valid)
			# An open hand: fingertips well away from the palm, so no fist.
			tracker.set_hand_joint_transform(j, Transform3D(Basis.IDENTITY, p + Vector3(0, 0.12, 0)))
		tracker.set_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM, Transform3D(Basis.IDENTITY, p + Vector3(0, -0.05, 0)))
		tracker.set_hand_joint_transform(XRHandTracker.HAND_JOINT_THUMB_TIP, Transform3D(Basis.IDENTITY, p + Vector3(0, gap / 2.0, 0)))
		tracker.set_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP, Transform3D(Basis.IDENTITY, p - Vector3(0, gap / 2.0, 0)))
		tracker.has_tracking_data = true
		h.update_pose()
		h.update_grab()
		h.update_pinch()
	put.call(0.0, 0.05)   # open fingers at the cap
	put.call(0.0, 0.005)  # pinch the cap
	assert_true(h.pinching)
	assert_eq(h.pinch_grabber.held, cb, "the pinch took the cap")
	assert_null(h.held, "and did not toggle it as a pinched control")
	assert_true(cb.closed)
	put.call(0.015, 0.005)   # draw the pinch out of the panel
	assert_false(cb.closed, "pulling the pinch out opens it")
	put.call(0.015, 0.05)    # let go
	assert_false(h.pinching)
	assert_null(h.pinch_grabber.held)
	XRServer.remove_tracker(tracker)


func test_rig_has_a_trigger_pinch_grabber_at_each_fingertip() -> void:
	var rig: XROrigin3D = preload("res://scenes/player/xr_rig.tscn").instantiate()
	add_child_autofree(rig)
	for side in ["LeftHand", "RightHand"]:
		var pg: Grabber = rig.pinch_grabbers[side]
		assert_eq(pg.kind, "pinch")
		assert_eq(pg.get_parent(), rig.get_node(side), "rides the aim controller")
		assert_true(pg.transform.is_equal_approx((rig.get_node(side + "/Fingertip") as Node3D).transform), "at the fingertip")
