## The S/C 3/4 ABORT CONTROL gated handle (SEDR 300 Fig. 4-1): NORMAL ->
## SHUTDOWN -> ABORT along a V gate, so ABORT is only reached through
## SHUTDOWN.
extends GutTest

const GATE := preload("res://scenes/controls/gate_lever.tscn")


func _lever() -> Node3D:
	var lever: Node3D = GATE.instantiate()
	lever.channel = "ctl.test.gate"
	add_child_autofree(lever)
	return lever


func test_the_knob_follows_the_gate_in_order() -> void:
	var lever := _lever()
	assert_eq(lever.labels, PackedStringArray(["NORMAL", "SHUTDOWN", "ABORT"]))
	assert_eq(Bus.get_value("ctl.test.gate"), 0)
	assert_eq(lever.knob_position(), lever.gate_points[0])
	lever.actuate(1)
	assert_eq(Bus.get_value("ctl.test.gate"), 1)
	assert_lt(lever.knob_position().y, lever.gate_points[0].y, "SHUTDOWN is at the bottom of the V")
	lever.actuate(1)
	assert_eq(Bus.get_value("ctl.test.gate"), 2)
	lever.actuate(1)
	assert_eq(lever.position_index, 2, "ABORT is the end of the gate")


func test_a_fingertip_moves_the_knob_along_the_arm_it_follows() -> void:
	var lever := _lever()
	assert_eq(lever._touch_direction(Vector3(0.3, -1.0, 0)), 1, "down the left arm: NORMAL to SHUTDOWN")
	assert_eq(lever._touch_direction(Vector3(0, 1.0, 0)), 0, "up at NORMAL goes nowhere")
	lever.set_position_index(1)
	assert_eq(lever._touch_direction(Vector3(0.6, 1.0, 0)), 1, "up the right arm: SHUTDOWN to ABORT")
	assert_eq(lever._touch_direction(Vector3(-0.6, 1.0, 0)), -1, "up the left arm: back to NORMAL")
	lever.set_position_index(2)
	assert_eq(lever._touch_direction(Vector3(-0.6, -1.0, 0)), -1, "down from ABORT to SHUTDOWN")


func test_the_touch_volume_covers_the_whole_gate() -> void:
	var lever := _lever()
	for p in lever.gate_points:
		assert_true(lever._reaches(lever.to_global(Vector3(p.x, p.y, 0.02)), 0.0),
			"knob position %s inside the touch volume" % p)
