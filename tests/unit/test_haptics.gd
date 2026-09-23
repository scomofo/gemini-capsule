## Controller haptics (VR_INTERACTION.md §3), headless: a pulse goes to the
## controller behind a fingertip crossing, a grab, or a held control's
## detent, and nothing pulses (or is counted) for a tracked hand or the
## desktop rig.
extends GutTest

const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")
const STICK := preload("res://scenes/controls/hand_controller.tscn")
const HANDLE := preload("res://scenes/controls/maneuver_controller.tscn")

var root: Node3D


func before_each() -> void:
	Bus.reset()
	SimClock.rate = 1.0
	Haptics.enabled = true
	root = Node3D.new()
	add_child_autofree(root)


func after_each() -> void:
	Haptics.enabled = true


func _count(kind: String = "") -> int:
	return int(Bus.get_value("player.haptic_pulses" if kind == "" else "player.haptic." + kind, 0))


## An XRController3D (its tracker need not exist headless) carrying [param child].
func _on_controller(child: Node3D) -> XRController3D:
	var c := XRController3D.new()
	c.tracker = &"right_hand"
	root.add_child(c)
	c.add_child(child)
	return c


func test_controller_of_finds_the_controller_and_stops_at_the_origin() -> void:
	var tip := Interactor.new()
	var c := _on_controller(tip)
	assert_eq(Haptics.controller_of(tip), c)
	var origin := XROrigin3D.new()
	root.add_child(origin)
	var th := TrackedHand.new()
	origin.add_child(th)
	assert_null(Haptics.controller_of(th.fingertip), "a tracked hand has no controller")
	var cam_tip := Interactor.new()
	root.add_child(cam_tip)
	assert_null(Haptics.controller_of(cam_tip), "the desktop fingertip has no controller")


func _crossing(tip: Interactor) -> Node3D:
	var sw: Node3D = TOGGLE.instantiate()
	sw.channel = "ctl.test.toggle"
	root.add_child(sw)
	tip.velocity = sw.global_transform.basis * Vector3(0, 1, 0)
	sw._on_area_entered(tip)
	return sw


func test_a_fingertip_crossing_pulses_its_controller() -> void:
	var tip := Interactor.new()
	_on_controller(tip)
	_crossing(tip)
	assert_eq(int(Bus.get_value("player.touch_actuations", 0)), 1, "the switch actuated")
	assert_eq(_count("touch"), 1, "and the controller pulsed")
	assert_eq(Bus.get_value("player.last_haptic"), "touch")


func test_a_controllerless_fingertip_actuates_without_a_pulse() -> void:
	var tip := Interactor.new()
	root.add_child(tip)
	_crossing(tip)
	assert_eq(int(Bus.get_value("player.touch_actuations", 0)), 1)
	assert_eq(_count(), 0, "no controller, no pulse, nothing counted")


func test_disabled_haptics_send_nothing() -> void:
	Haptics.enabled = false
	var tip := Interactor.new()
	_on_controller(tip)
	_crossing(tip)
	assert_eq(_count(), 0)


func test_grab_and_stick_breakout_pulse_once_each() -> void:
	var stick: Node3D = STICK.instantiate()
	stick.channel = "ctl.hand_controller.pitch"
	stick.transform = CabinDatum.new().hand_controller_mount
	root.add_child(stick)
	stick.set_process(false)
	var g := Grabber.new()
	_on_controller(g)
	var frame: Transform3D = stick.global_transform
	var at := func(local: Vector3) -> Transform3D:
		return Transform3D(frame.basis, frame * (Vector3(0, 0, stick.GRIP_Z) + local))
	g.global_transform = at.call(Vector3.ZERO)
	g.update(true)
	assert_eq(g.held, stick)
	assert_eq(_count("grab"), 1, "closing on the stick pulses")
	assert_eq(_count("detent"), 0, "a neutral grab is inside the breakout")
	var s: float = tan(deg_to_rad(stick.full_scale_deg)) * float(stick.GRIP_Z)
	g.global_transform = at.call(Vector3(0, 0.05 * s, 0))   # 5 % deflection
	g.update(true)
	assert_eq(_count("detent"), 0)
	g.global_transform = at.call(Vector3(0, 0.3 * s, 0))    # past the 10 % breakout
	g.update(true)
	assert_eq(_count("detent"), 1, "passing the breakout pulses")
	g.global_transform = at.call(Vector3(0, 0.6 * s, 0))
	g.update(true)
	assert_eq(_count("detent"), 1, "further travel past it does not repeat")
	g.global_transform = at.call(Vector3.ZERO)
	g.update(true)
	g.global_transform = at.call(Vector3(0.3 * s, 0, 0))
	g.update(true)
	assert_eq(_count("detent"), 2, "coming back inside rearms it")


func test_t_handle_axis_switching_pulses_the_left_controller() -> void:
	var h: Node3D = HANDLE.instantiate()
	h.channel = "ctl.maneuver.x"
	h.transform = CabinDatum.new().maneuver_controller_mount
	root.add_child(h)
	h.set_process(false)
	var g := Grabber.new()
	g.side = "left"
	_on_controller(g)
	var grip := func(off: Vector3) -> Transform3D:
		return Transform3D(Basis.IDENTITY, h.global_transform * (Vector3(0, h.GRIP_Y, 0) + off))
	g.global_transform = grip.call(Vector3.ZERO)
	g.update(true)
	assert_eq(_count("grab"), 1)
	g.global_transform = grip.call(Vector3(0, 0, -0.005))
	g.update(true)
	assert_eq(_count("detent"), 0, "wander inside the band is silent")
	g.global_transform = grip.call(Vector3(0, 0, -0.015))
	g.update(true)
	assert_eq(_count("detent"), 1, "the forward axis closing pulses")
	g.global_transform = grip.call(Vector3(0, 0, -0.016))
	g.update(true)
	assert_eq(_count("detent"), 1, "holding it on does not")
	g.global_transform = grip.call(Vector3(0, 0, -0.002))
	g.update(true)
	assert_eq(_count("detent"), 2, "and opening pulses again")


func test_a_tracked_fist_grab_sends_no_pulse() -> void:
	var stick: Node3D = STICK.instantiate()
	stick.transform = CabinDatum.new().hand_controller_mount
	root.add_child(stick)
	stick.set_process(false)
	var g := Grabber.new()
	var th := Node3D.new()   # stands in for the TrackedHand palm
	root.add_child(th)
	th.add_child(g)
	g.global_transform = stick.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, stick.GRIP_Z))
	g.update(true)
	assert_eq(g.held, stick)
	assert_eq(_count(), 0)
