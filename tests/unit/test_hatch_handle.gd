## Hatch actuator handle (VR_INTERACTION.md §3: two-stage grab with
## confirmation, not available far-field), headless: grip, pull PULL_M out
## of stowage, hold HOLD_S -> unlatched; early release cancels; push back
## relatches; fingertips, pinches and clicks do nothing.
extends GutTest

const HATCH_HANDLE := preload("res://scenes/controls/hatch_handle.gd")

var root: Node3D
var h: Node3D
var g: Grabber


func before_each() -> void:
	Bus.reset()
	SimClock.rate = 1.0
	root = Node3D.new()
	add_child_autofree(root)
	h = HATCH_HANDLE.new()
	h.channel = "ctl.hatch.handle"
	h.transform = CabinDatum.new().hatch_handle_mount()
	root.add_child(h)
	var c := XRController3D.new()
	root.add_child(c)
	g = Grabber.new()
	c.add_child(g)


func after_each() -> void:
	SimClock.rate = 1.0


## The hand at the grip, [param out_m] drawn out of stowage toward the crew.
func _at(out_m: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, h.grab_point() + h.global_basis.z * out_m)


func _move(out_m: float) -> int:
	g.global_transform = _at(out_m)
	g.update(true)
	return int(Bus.get_value("ctl.hatch.handle", -1))


## Pretend the arm happened [param s] seconds ago.
func _age(s: float) -> void:
	h._armed_at_ms -= int(s * 1000.0)


func test_pull_then_hold_unlatches() -> void:
	assert_eq(_move(0.0), 0)
	assert_eq(g.held, h, "a grip takes the handle")
	assert_eq(_move(0.02), 0, "2 cm is not out of stowage")
	assert_false(h.armed)
	assert_eq(_move(0.035), 0, "stage 1: drawn out, not yet unlatched")
	assert_true(h.armed)
	assert_true(Bus.get_value("hatch.handle_armed"))
	assert_eq(int(Bus.get_value("player.haptic.detent", 0)), 1, "the stage is felt")
	_age(0.5)
	assert_eq(_move(0.035), 0, "half the hold is not enough")
	_age(0.6)
	assert_eq(_move(0.035), 1, "stage 2: held HOLD_S, unlatched")
	assert_false(h.armed)
	assert_eq(int(Bus.get_value("player.haptic.detent", 0)), 2)
	g.update(false)
	assert_eq(int(Bus.get_value("ctl.hatch.handle")), 1, "stays unlatched after letting go")


func test_letting_go_or_pushing_back_before_the_hold_cancels() -> void:
	_move(0.0)
	_move(0.035)
	assert_true(h.armed)
	g.update(false)
	assert_false(h.armed, "letting go early cancels")
	assert_eq(int(Bus.get_value("ctl.hatch.handle")), 0)
	_move(0.0)
	_move(0.035)
	_move(0.01)
	assert_false(h.armed, "pushing back cancels")
	_age(2.0)
	assert_eq(_move(0.01), 0, "and time alone does not unlatch it")


func test_push_back_relatches_an_unlatched_handle() -> void:
	h.set_position_index(1)
	_move(0.0)
	assert_eq(_move(-0.02), 1, "2 cm back is not enough")
	assert_eq(_move(-0.035), 0, "3 cm back relatches at once")


func test_no_fingertip_pinch_click_or_locked_grab() -> void:
	var tip := Interactor.new()
	root.add_child(tip)
	tip.velocity = h.global_basis.z
	h._on_area_entered(tip)
	h.actuate_far(1)
	h.actuate(0)
	assert_eq(int(Bus.get_value("ctl.hatch.handle")), 0, "fingertips and far clicks do nothing")
	var pinch := Grabber.new()
	pinch.kind = "pinch"
	root.add_child(pinch)
	pinch.global_transform = _at(0.0)
	pinch.update(true)
	assert_null(pinch.held, "a pinch does not take it")
	SimClock.rate = 1000.0
	g.global_transform = _at(0.0)
	g.update(true)
	assert_null(g.held, "locked above 10x like every control")


func test_mount_faces_the_crew_within_reach() -> void:
	var d := CabinDatum.new()
	var m: Transform3D = d.hatch_handle_mount()
	assert_true(m.basis.is_equal_approx(m.basis.orthonormalized()), "a rigid mount")
	assert_almost_eq(m.basis.determinant(), 1.0, 1e-6)
	assert_lt(m.basis.z.y, -0.9, "the handle points down, out of the hatch toward the crew")
	assert_lt((m * Vector3(0, 0, 0.03)).distance_to(d.shoulder_cmd()), d.reach, "the command pilot reaches it")
