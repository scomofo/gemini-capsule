## DESCENT FT/SEC (SEDR 300 Fig. 3-5 sheet 3): the rate-of-descent gauge on
## the command wing, drawn with a non-linear dial.
extends GutTest

const GAUGE := preload("res://scenes/instruments/gauge_round.tscn")
const POINTS := ["0:0", "10:-42", "20:-85", "30:-116", "50:-148", "70:-178"]


func before_each() -> void:
	Bus.reset()


func _gauge() -> Node3D:
	var gauge := GAUGE.instantiate()
	gauge.channel = "dyn.descent_mps"
	gauge.converter = "mps_to_fps"
	gauge.min_value = 0.0
	gauge.max_value = 70.0
	gauge.min_angle_deg = 0.0
	gauge.max_angle_deg = -178.0
	gauge.scale_points = PackedStringArray(POINTS)
	add_child_autofree(gauge)
	return gauge


func test_the_needle_follows_the_drawn_marks() -> void:
	var gauge := _gauge()
	assert_eq(gauge.angle_for(0.0), 0.0, "0 at the top")
	assert_eq(gauge.angle_for(10.0), -42.0)
	assert_eq(gauge.angle_for(50.0), -148.0)
	assert_eq(gauge.angle_for(40.0), -132.0, "between marks it interpolates")
	assert_eq(gauge.angle_for(-5.0), 0.0, "a climb rests on the 0 stop")
	assert_eq(gauge.angle_for(120.0), -178.0, "pegs past 70")


func test_each_drawn_mark_is_numbered() -> void:
	var gauge := _gauge()
	assert_eq(gauge.get_node("ScaleMarks").multimesh.instance_count, POINTS.size())
	assert_eq(gauge.get_node("Numerals").get_child_count(), POINTS.size())


func test_it_reads_the_descent_channel_in_feet_per_second() -> void:
	var gauge := _gauge()
	Bus.set_value("dyn.descent_mps", 20.0 * 0.3048)
	assert_almost_eq(gauge.value, 20.0, 1e-4)
	assert_almost_eq(rad_to_deg(gauge.get_node("Needle").rotation.z), 85.0, 1e-3,
		"needle turned counter-clockwise to the 20 mark")


func test_dynamics_publishes_the_rate_of_fall_along_the_local_vertical() -> void:
	var dyn := Dynamics.new()
	add_child_autofree(dyn)
	var radial := Vec3d.new(0.6, 0.8, 0.0)
	dyn.orbit.r = radial.mul(Orbit.RE + 3000.0)
	# 30 m/s down plus 200 m/s across: only the vertical part counts.
	dyn.orbit.v = radial.mul(-30.0).add(Vec3d.new(0.0, 0.0, 200.0))
	dyn._publish()
	assert_almost_eq(float(Bus.get_value("dyn.descent_mps")), 30.0, 1e-6)
