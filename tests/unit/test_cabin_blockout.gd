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
	var expected := _datum.eye_point_cmd + _datum.seat_body_basis(-1.0) * _datum.shoulder_offset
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


func test_wing_carriers_start_at_the_back_of_the_plate() -> void:
	for side in ["Left", "Right"]:
		var panel_name: String = side + "InstrumentPanel"
		var plate: MeshInstance3D = _cabin.panel_mesh(panel_name)
		var carrier := _cabin.get_node("PanelStructure/" + panel_name + "Carrier") as MeshInstance3D
		assert_true(plate.global_transform.is_equal_approx(carrier.global_transform))
		var back := plate.mesh.get_aabb().position.z
		assert_almost_eq(carrier.mesh.get_aabb().end.z, back, 0.000001, panel_name)
		var support: PackedVector3Array = carrier.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var face: PackedVector3Array = plate.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for point in face:
			if is_equal_approx(point.z, back):
				assert_true(support.has(point), panel_name + ": carrier meets back edge")


func test_panel_uvs_preserve_texel_density_and_tangents_on_returns() -> void:
	var failures: Array[String] = []
	for panel in _datum.panels:
		var plate: MeshInstance3D = _cabin.panel_mesh(panel["name"])
		for mesh in [plate, plate.get_node("Lip")]:
			var arrays: Array = mesh.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			assert_eq(tangents.size(), vertices.size() * 4)
			for i in vertices.size():
				var t := Vector3(tangents[4*i], tangents[4*i + 1], tangents[4*i + 2])
				if not t.is_normalized() or absf(t.dot(normals[i])) > 0.001:
					failures.append(str(mesh.get_path()) + ": invalid tangent")
					break
			for i in range(0, indices.size(), 3):
				var a := indices[i]
				var b := indices[i + 1]
				var c := indices[i + 2]
				var area := (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a]).length()
				var uv_area := absf((uvs[b] - uvs[a]).cross(uvs[c] - uvs[a]))
				if area <= 0.0 or absf(uv_area / area - 4.0) > 0.01:
					failures.append(str(mesh.get_path()) + ": collapsed or stretched UV triangle")
					break
	assert_true(failures.is_empty(), str(failures))


func test_closest_point_on_panel() -> void:
	var p := {"name": "t", "centre": Vector3(0, 0, -1), "size": Vector2(1, 1), "tilt_deg": 0.0, "toe_deg": 0.0, "reachable": true}
	var c := CabinDatum.closest_point_on_panel(p, Vector3(2, 0, 0))
	assert_almost_eq(c.distance_to(Vector3(0.5, 0, -1)), 0.0, 1e-6)
	c = CabinDatum.closest_point_on_panel(p, Vector3(0.1, -0.2, 3))
	assert_almost_eq(c.distance_to(Vector3(0.1, -0.2, -1)), 0.0, 1e-6)
