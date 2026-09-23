## Rotary grab-and-twist (VR_INTERACTION.md §3, VR_ACCEPTANCE A6), headless:
## a pinch or grip on the knob plus a wrist twist about the knob axis steps
## the detents with hysteresis, stops at the ends, ignores tilt and pulses
## per step.
extends GutTest

const ROTARY := preload("res://scenes/controls/rotary_switch.tscn")

var root: Node3D
var r: Node3D
var g: Grabber


func before_each() -> void:
	Bus.reset()
	SimClock.rate = 1.0
	root = Node3D.new()
	add_child_autofree(root)
	r = ROTARY.instantiate()
	r.channel = "ctl.test.rot"
	r.positions = 4
	r.labels = PackedStringArray(["A", "B", "C", "D"])
	r.detent_deg = 30.0
	r.initial_position = 1
	# A panel tilted back and facing the crew, off the cabin axes.
	r.transform = Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, -0.5), Vector3(0.1, -0.2, -0.5))
	root.add_child(r)
	var c := XRController3D.new()
	root.add_child(c)
	g = Grabber.new()
	g.kind = "pinch"
	c.add_child(g)


func after_each() -> void:
	SimClock.rate = 1.0


## The hand at the knob, turned [param cw_deg] clockwise (facing the panel)
## and tilted [param tilt_deg] about the panel's horizontal axis.
func _hand(cw_deg: float, tilt_deg: float = 0.0) -> Transform3D:
	var b: Basis = r.global_basis
	var hand := Basis(b.z, -deg_to_rad(cw_deg)) * Basis(b.x, deg_to_rad(tilt_deg)) * Basis(Vector3.UP, 1.1)
	return Transform3D(hand, r.grab_point())


func _turn(cw_deg: float, tilt_deg: float = 0.0) -> int:
	g.global_transform = _hand(cw_deg, tilt_deg)
	g.update(true)
	return int(Bus.get_value("ctl.test.rot"))


func test_twist_steps_detents_with_hysteresis() -> void:
	assert_eq(_turn(0.0), 1)
	assert_eq(g.held, r, "a pinch takes the knob")
	assert_eq(_turn(14.0), 1, "under half a detent plus the band: no step")
	assert_eq(_turn(20.0), 2, "two thirds of a detent clockwise steps once")
	assert_eq(int(Bus.get_value("player.rotary_twist_steps", 0)), 1)
	assert_eq(int(Bus.get_value("player.haptic.detent", 0)), 1, "the step is felt")
	assert_eq(_turn(12.0), 2, "wobbling back inside the band holds the detent")
	assert_eq(_turn(18.0), 2)
	assert_eq(_turn(8.0), 1, "turning back past the band steps back")
	assert_eq(_turn(-20.0), 0, "counter-clockwise steps down")
	assert_almost_eq(r.knob_angle_deg(), -30.0, 1e-4, "the knob shows it")


func test_the_knob_stops_at_its_ends_and_steps_back_from_there() -> void:
	_turn(0.0)
	assert_eq(_turn(120.0), 3, "a big clockwise twist stops at the last position")
	assert_eq(int(Bus.get_value("player.rotary_twist_steps", 0)), 2, "only real steps count")
	assert_eq(_turn(80.0), 3, "backing off inside the band from the stop holds")
	assert_eq(_turn(40.0), 2, "back past the band steps down from the stop")


func test_tilting_or_moving_the_hand_does_not_step() -> void:
	_turn(0.0)
	assert_eq(_turn(0.0, 40.0), 1, "tilt is swing, not twist")
	g.global_transform = Transform3D(_hand(0.0).basis, r.grab_point() + Vector3(0.02, 0.01, 0.0))
	g.update(true)
	assert_eq(int(Bus.get_value("ctl.test.rot")), 1, "moving the hand is not twist")


func test_regrip_continues_from_the_current_position() -> void:
	_turn(0.0)
	assert_eq(_turn(25.0), 2)
	g.update(false)
	assert_null(g.held)
	assert_eq(_turn(-60.0), 2, "a new grab starts from where the hand is now")
	assert_eq(_turn(-35.0), 3, "and a further clockwise twist steps on")


func test_a_grip_takes_it_too_and_the_fingertip_still_steps() -> void:
	var grip := Grabber.new()
	root.add_child(grip)
	grip.global_transform = _hand(0.0)
	grip.update(true)
	assert_eq(grip.held, r, "a squeezed grip or fist takes the knob")
	grip.update(false)
	var tip := Interactor.new()
	root.add_child(tip)
	tip.velocity = r.global_basis.x
	r._on_area_entered(tip)
	assert_eq(int(Bus.get_value("ctl.test.rot")), 2, "a fingertip crossing still steps once")


func test_time_acceleration_lock_refuses_the_grab() -> void:
	SimClock.rate = 1000.0
	g.global_transform = _hand(0.0)
	g.update(true)
	assert_null(g.held)
	assert_eq(_turn(60.0), 1)
