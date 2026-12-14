## The formed centre header must fit real closed-hatch geometry. Point
## visibility alone missed the original plate/carrier passing through it.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func _cabin() -> Node3D:
	var cabin: Node3D = CABIN.instantiate()
	cabin.datum = CabinDatum.new()
	return add_child_autofree(cabin)


func _rendered_faces(mesh: Mesh) -> PackedVector3Array:
	# Mesh.get_faces() rounds its TriangleMesh positions to 0.1 mm. Use the
	# actual vertex/index buffers for contact and small-clearance assertions.
	var points := PackedVector3Array()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if indices == null or indices.is_empty():
			points.append_array(vertices)
		else:
			for index in indices:
				points.append(vertices[index])
	return points


func _faces(mesh: MeshInstance3D, frame: Transform3D) -> PackedVector3Array:
	var points := _rendered_faces(mesh.mesh)
	var xf := frame.affine_inverse() * mesh.global_transform
	for i in points.size():
		points[i] = xf * points[i]
	return points


func _bounds(points: PackedVector3Array, first: int) -> AABB:
	return AABB(points[first], Vector3.ZERO).expand(points[first + 1]).expand(points[first + 2])


func _separated(a: PackedVector3Array, b: PackedVector3Array, axis: Vector3) -> bool:
	if axis.length_squared() < 1e-20:
		return false
	axis = axis.normalized()
	var alo := INF
	var ahi := -INF
	var blo := INF
	var bhi := -INF
	for p in a:
		alo = minf(alo, p.dot(axis))
		ahi = maxf(ahi, p.dot(axis))
	for p in b:
		blo = minf(blo, p.dot(axis))
		bhi = maxf(bhi, p.dot(axis))
	return ahi < blo - 0.00000001 or bhi < alo - 0.00000001


func _triangles_intersect(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	var ea := [a[1] - a[0], a[2] - a[1], a[0] - a[2]]
	var eb := [b[1] - b[0], b[2] - b[1], b[0] - b[2]]
	var na: Vector3 = ea[0].cross(ea[1])
	var nb: Vector3 = eb[0].cross(eb[1])
	if _separated(a, b, na) or _separated(a, b, nb):
		return false
	for e: Vector3 in ea:
		# In-plane axes also distinguish disjoint coplanar triangles.
		if _separated(a, b, na.cross(e)):
			return false
		for f: Vector3 in eb:
			if _separated(a, b, e.cross(f)):
				return false
	for f: Vector3 in eb:
		if _separated(a, b, nb.cross(f)):
			return false
	return true


func _meshes_cross(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	var bounds_b: Array[AABB] = []
	for j in range(0, b.size(), 3):
		bounds_b.append(_bounds(b, j).grow(0.0000001))
	for i in range(0, a.size(), 3):
		var box := _bounds(a, i).grow(0.0000001)
		for j in range(0, b.size(), 3):
			if box.intersects(bounds_b[j / 3]) and _triangles_intersect(a.slice(i, i + 3), b.slice(j, j + 3)):
				return true
	return false


func test_centre_plate_carrier_and_bridge_clear_actual_closed_hatches() -> void:
	var cabin := _cabin()
	var targets: Array[MeshInstance3D] = [cabin.panel_mesh("CentreInstrumentPanel"),
		cabin.panel_mesh("CentreInstrumentPanel").get_node("Lip"),
		cabin.get_node("PanelStructure/CentreInstrumentPanelCarrier"),
		cabin.get_node("PanelStructure/TowerToOverhead")]
	var obstacles: Array[MeshInstance3D] = []
	for node in cabin.find_children("*", "MeshInstance3D", true, false):
		if str(cabin.get_path_to(node)).begins_with("Hatch"):
			obstacles.append(node)
	assert_gt(obstacles.size(), 15, "actual leaves, glazing, lips, rims, seals and brackets are present")
	var crossings: Array[String] = []
	var contained: Array[String] = []
	for target in targets:
		assert_gt(_rendered_faces(target.mesh).size(), 10, "nonempty structural mesh")
		for obstacle in obstacles:
			var a := _faces(target, obstacle.global_transform)
			var b := _rendered_faces(obstacle.mesh)
			if _meshes_cross(a, b):
				crossings.append(str(target.name) + "/" + str(cabin.get_path_to(obstacle)))
			# A whole target triangle inside a solid leaf has no edge crossing.
			# Check containment separately against its actual BoxMesh bounds.
			if obstacle.mesh is BoxMesh:
				var box := obstacle.mesh.get_aabb().grow(-0.0000001)
				for p in a:
					if box.has_point(p):
						contained.append(str(target.name) + "/" + str(cabin.get_path_to(obstacle)))
						break
	assert_eq(crossings, [], "structural triangles do not cross hatch surfaces: " + str(crossings))
	assert_eq(contained, [], "structural vertices are not inside closed leaves: " + str(contained))


func _first_hit_z(mesh: Mesh, xy: Vector2) -> float:
	var faces := _rendered_faces(mesh)
	var hit_z := -INF
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(
			Vector3(xy.x, xy.y, 0.2), Vector3(xy.x, xy.y, -0.2),
			faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			hit_z = maxf(hit_z, hit.z)
	return hit_z


func test_header_support_is_real_and_lower_control_face_stays_planar() -> void:
	var cabin := _cabin()
	var plate: MeshInstance3D = cabin.panel_mesh("CentreInstrumentPanel")
	for row in CockpitLayout.load_default().rows:
		if row["panel"] == "CentreInstrumentPanel":
			var xy := Vector2(float(row["x_mm"]), float(row["y_mm"])) * 0.001
			var z := float(CockpitLayout.parse_params(row["params"]).get("z_mm", "0")) * 0.001
			if z > 0.0:
				# Standoff controls sit on the header, at or above its surface.
				assert_between(_first_hit_z(plate.mesh, xy), 0.0, z, str(row["id"]) + ": seated on the header")
				continue
			assert_almost_eq(_first_hit_z(plate.mesh, xy), 0.0, 0.000001,
				str(row["id"]) + ": existing control keeps its original planar face")
	# Sample the ECS body's four inset corners and centre, independently of
	# the helper that constructs this header. Each needs a solid front skin.
	for authored in [Vector2(-0.162, 0.412), Vector2(0.162, 0.412),
			Vector2(-0.162, 0.494), Vector2(0.162, 0.494), Vector2(0, 0.453)]:
		var xy := CabinPanelStructure.centre_face(authored)
		assert_almost_eq(_first_hit_z(plate.mesh, xy), 0.060, 0.000001,
			"ECS subplate has a formed supporting face")
	var bridge: MeshInstance3D = cabin.get_node("PanelStructure/TowerToOverhead")
	var bridge_faces := _faces(bridge, plate.global_transform)
	var plate_faces := _rendered_faces(plate.mesh)
	var joins := 0
	for p in bridge_faces:
		for q in plate_faces:
			if p.distance_to(q) < 0.000001:
				joins += 1
				break
	assert_gte(joins, 4, "bridge physically joins the header edge")


func test_surface_probe_detects_the_original_flat_upper_header() -> void:
	var cabin := _cabin()
	var centre: Node3D = cabin.panel_node("CentreInstrumentPanel")
	# The former face continued to y=.55 at z=0. Its upper shoulder crossed
	# the closed forward leaf, even when point targets happened to be visible.
	var old_header := PackedVector3Array([Vector3(-0.18, 0.50, 0), Vector3(0.18, 0.50, 0),
		Vector3(0.12, 0.55, 0), Vector3(-0.18, 0.50, 0), Vector3(0.12, 0.55, 0),
		Vector3(-0.12, 0.55, 0)])
	for suffix in ["L", "R"]:
		var leaf: MeshInstance3D = cabin.get_node("Hatch" + suffix + "/Plate/Fwd")
		var xf := leaf.global_transform.affine_inverse() * centre.global_transform
		var points := old_header.duplicate()
		for i in points.size():
			points[i] = xf * points[i]
		assert_true(_meshes_cross(points, _rendered_faces(leaf.mesh)), suffix + ": old header penetrated closed leaf")
