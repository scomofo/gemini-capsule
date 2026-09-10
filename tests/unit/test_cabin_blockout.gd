## M1 acceptance: the cabin generates from the datum, every panel the
## command pilot must operate is within reach of the seat, and every panel
## faces the crew.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")

var _cabin: Node3D
var _datum: CabinDatum


func before_each() -> void:
	_cabin = add_child_autofree(CABIN.instantiate())
	_datum = _cabin.datum


func test_all_named_nodes_exist() -> void:
	for n in ["PressureVessel/ConeWall", "PressureVessel/AftBulkhead", "PressureVessel/ForwardBulkhead",
			"CommandPilotSeat", "PilotSeat", "HatchL/Plate", "HatchL/Plate/Window", "HatchR/Plate/Window"]:
		assert_not_null(_cabin.get_node_or_null(n), n)
	for p in _datum.panels:
		assert_not_null(_cabin.panel_node(p["name"]), p["name"])


func test_sourced_seat_installation_cants_ejection_axis_outboard_and_forward() -> void:
	var cmd: Node3D = _cabin.get_node("CommandPilotSeat")
	var pilot: Node3D = _cabin.get_node("PilotSeat")
	var cmd_axis := cmd.transform.basis.y.normalized()
	var pilot_axis := pilot.transform.basis.y.normalized()

	# +Y is the local seat/ejection direction. Both seats lean toward cabin -Z
	# (forward); the left seat leans -X and the right seat +X (outboard).
	assert_lt(cmd_axis.x, 0.0)
	assert_gt(pilot_axis.x, 0.0)
	assert_lt(cmd_axis.z, 0.0)
	assert_lt(pilot_axis.z, 0.0)
	assert_almost_eq(cmd_axis.x, -pilot_axis.x, 1e-6)
	assert_almost_eq(cmd_axis.y, pilot_axis.y, 1e-6)
	assert_almost_eq(cmd_axis.z, pilot_axis.z, 1e-6)

	var cmd_outboard := rad_to_deg(atan2(absf(cmd_axis.x), cmd_axis.y))
	var cmd_forward := rad_to_deg(atan2(-cmd_axis.z, Vector2(cmd_axis.x, cmd_axis.y).length()))
	assert_almost_eq(cmd_outboard, _datum.seat_outboard_cant_deg, 0.01)
	assert_almost_eq(cmd_forward, _datum.seat_forward_cant_deg, 0.01)

	# The current design-eye coordinates are still the provisional cabin anchor;
	# applying the sourced seat orientation must not silently move that datum.
	assert_almost_eq(cmd.position.distance_to(_datum.eye_point_cmd), 0.0, 1e-6)
	var eye_r := _datum.eye_point_cmd
	eye_r.x = -eye_r.x
	assert_almost_eq(pilot.position.distance_to(eye_r), 0.0, 1e-6)


func test_reach_shoulder_follows_command_seat_local_frame() -> void:
	var expected := _datum.eye_point_cmd + _datum.seat_installation_basis(-1.0) * _datum.shoulder_offset
	assert_almost_eq(_datum.shoulder_cmd().distance_to(expected), 0.0, 1e-6)
	# The shoulder offset itself is still an estimated anthropometric datum;
	# this only verifies frame consistency after adding the sourced seat cant.
	assert_almost_eq(_datum.shoulder_cmd().distance_to(_datum.eye_point_cmd), _datum.shoulder_offset.length(), 1e-6)


func test_panels_face_the_crew() -> void:
	for p in _datum.panels:
		var xf := CabinDatum.panel_transform(p)
		var to_eye: Vector3 = (_datum.eye_point_cmd - xf.origin).normalized()
		# Right-side panels face the pilot; measure from the mirrored eye.
		if xf.origin.x > 0.3:
			var eye_r := _datum.eye_point_cmd
			eye_r.x = -eye_r.x
			to_eye = (eye_r - xf.origin).normalized()
		assert_gt(xf.basis.z.dot(to_eye), 0.0, "%s normal faces away from the crew" % p["name"])


func test_reachable_panels_within_reach() -> void:
	var shoulder := _datum.shoulder_cmd()
	for p in _datum.panels:
		var d := CabinDatum.closest_point_on_panel(p, shoulder).distance_to(shoulder)
		if p["reachable"]:
			assert_lte(d, _datum.reach, "%s is %.2f m from the shoulder" % [p["name"], d])
		else:
			gut.p("%s (not required): %.2f m" % [p["name"], d])


func test_panels_inside_pressure_vessel() -> void:
	for p in _datum.panels:
		var xf := CabinDatum.panel_transform(p)
		var half: Vector2 = p["size"] / 2.0
		for corner in [Vector3(-half.x, -half.y, 0), Vector3(half.x, -half.y, 0),
				Vector3(-half.x, half.y, 0), Vector3(half.x, half.y, 0)]:
			var w: Vector3 = xf * corner
			var r := Vector2(w.x, w.y).length()
			assert_lte(r, _datum.radius_at(w.z) + 0.02, "%s corner outside the vessel" % p["name"])
			assert_between(w.z, _datum.forward_z, _datum.aft_z, "%s corner outside the vessel" % p["name"])


func test_eye_point_inside_vessel() -> void:
	var e := _datum.eye_point_cmd
	assert_lt(Vector2(e.x, e.y).length(), _datum.radius_at(e.z))


func test_closest_point_on_panel() -> void:
	var p := {"name": "t", "centre": Vector3(0, 0, -1), "size": Vector2(1, 1), "tilt_deg": 0.0, "toe_deg": 0.0, "reachable": true}
	var c := CabinDatum.closest_point_on_panel(p, Vector3(2, 0, 0))
	assert_almost_eq(c.distance_to(Vector3(0.5, 0, -1)), 0.0, 1e-6)
	c = CabinDatum.closest_point_on_panel(p, Vector3(0.1, -0.2, 3))
	assert_almost_eq(c.distance_to(Vector3(0.1, -0.2, -1)), 0.0, 1e-6)
