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


func test_reach_shoulder_follows_command_seat_local_frame() -> void:
	# The shoulder rides the reclined design frame: installation cants, then
	# the research recline, so it moves with the seated body.
	var expected := _datum.eye_point_cmd + _datum.seat_installation_basis(-1.0) \
		* _datum.seat_recline_basis() * _datum.shoulder_offset
	assert_almost_eq(_datum.shoulder_cmd().distance_to(expected), 0.0, 1e-6)
	# The estimated anthropometric length is unchanged; this is a frame fix,
	# not a new measurement or a reach-radius tune.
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
		for vertex in CabinPanelStructure.outline(p):
			var corner := Vector3(vertex.x, vertex.y, 0)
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
