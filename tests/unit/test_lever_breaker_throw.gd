## Lever switch/breakers are pinched and thrown (VR_INTERACTION.md §3,
## VR_ACCEPTANCE A5), headless: a pinch at the lever tip (controller trigger
## at the fingertip, or a tracked thumb-index pinch) plus THROW_M of hand
## travel along the throw moves the lever, which latches there.
extends GutTest

const SWITCH_BREAKER := preload("res://scenes/controls/switch_breaker.tscn")
const STICK := preload("res://scenes/controls/hand_controller.tscn")

var root: Node3D
var sw: Node3D


func before_each() -> void:
	Bus.reset()
	SimClock.rate = 1.0
	root = Node3D.new()
	add_child_autofree(root)
	sw = SWITCH_BREAKER.instantiate()
	sw.channel = "ctl.test.lever"
	# Mounted on a panel facing +X (the lever's +Z is out of the panel), and
	# upside down like an inverted overhead row: up follows the legend.
	sw.transform = Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.BACK, PI), Vector3(0.2, 0.1, -0.3))
	root.add_child(sw)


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


## The lever tip plus [param up_m] along the lever's up (closed) direction.
func _at(up_m: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, sw.grab_point() + sw.global_basis.y * up_m)


func test_pinch_and_throw_moves_the_lever_once_per_pinch_and_it_latches() -> void:
	var g := _pinch("pinch", true)
	g.global_transform = _at(0.0)
	g.update(true)
	assert_eq(g.held, sw, "the pinch takes the lever")
	assert_true(sw.closed, "taking hold alone changes nothing")
	g.global_transform = _at(-0.006)
	g.update(true)
	assert_true(sw.closed, "6 mm is not a throw")
	g.global_transform = _at(-0.012)
	g.update(true)
	assert_false(sw.closed, "12 mm down throws it open")
	assert_false(Bus.get_value("ctl.test.lever"))
	assert_gt(sw.get_node("Lever").rotation.x, 0.0, "the lever is down")
	assert_eq(int(Bus.get_value("player.breaker_throws", 0)), 1)
	assert_eq(Bus.get_value("player.last_throw_channel"), "ctl.test.lever")
	assert_eq(int(Bus.get_value("player.haptic.detent", 0)), 1, "the throw is felt")
	g.global_transform = _at(0.02)
	g.update(true)
	assert_false(sw.closed, "one action per pinch: throwing back in the same pinch does nothing")
	g.update(false)
	assert_false(sw.closed, "the lever latches when released")
	g.global_transform = _at(0.0)
	g.update(true)
	g.global_transform = _at(0.012)
	g.update(true)
	assert_true(sw.closed, "a new pinch thrown up closes it")
	assert_eq(int(Bus.get_value("player.breaker_throws", 0)), 2)
	assert_eq(int(Bus.get_value("player.grab_actuations", 0)), 0, "pinches are not grip grabs (A7)")


func test_only_a_pinch_takes_a_lever_and_a_pinch_takes_no_stick() -> void:
	var grip := _pinch("grip")
	grip.global_transform = _at(0.0)
	grip.update(true)
	assert_null(grip.held, "a squeezed grip or fist does not take a lever")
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
