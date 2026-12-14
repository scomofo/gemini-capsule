## Seat finish is presentation geometry inside the approved installation.
## Inspect actual mesh buffers; neither a screenshot nor an unchanged datum
## dictionary proves that the generated seats retain their physical contract.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const SEATS := ["CommandPilotSeat", "PilotSeat"]
const RETAINED_NODES := ["Pan", "Back", "DesignEyePoint"]


func _cabin() -> Node3D:
	var cabin: Node3D = CABIN.instantiate()
	cabin.datum = CabinDatum.new()
	# Catch accidental use of world positions in the seat-local builder.
	cabin.transform = Transform3D(Basis(Vector3.UP, 0.31), Vector3(1.2, 0.4, -0.7))
	return add_child_autofree(cabin)


func test_finish_preserves_both_approved_installations_and_reference_nodes() -> void:
	var cabin := _cabin()
	var failures: Array[String] = []
	for i in SEATS.size():
		var seat: Node3D = cabin.get_node(SEATS[i])
		var side := -1.0 if i == 0 else 1.0
		# These are the accepted installation/working values, independent of
		# the helper being checked. The whole-seat cant is distinct from the
		# backrest's own 12-degree angle, and the 52-degree recline about the
		# eye (90 - 34 - 12 + 8) puts the backrest 34 degrees from the thrust axis.
		var expected_basis := Basis(Vector3.BACK, -side * deg_to_rad(12.0)) \
			* Basis(Vector3.RIGHT, -deg_to_rad(8.0)) \
			* Basis(Vector3.RIGHT, deg_to_rad(52.0))
		var expected := Transform3D(expected_basis, Vector3(side * 0.42, 0.20, 0.0))
		if not seat.transform.is_equal_approx(expected):
			failures.append(SEATS[i] + ": installation moved")
		var expected_children := {
			"Pan": Transform3D(Basis.IDENTITY, Vector3(0, -0.77, 0.10)),
			"Back": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(12.0)), Vector3(0, -0.20, 0.36)),
			"DesignEyePoint": Transform3D.IDENTITY,
		}
		var references := {}
		for child_name in RETAINED_NODES:
			var child: MeshInstance3D = seat.get_node(child_name)
			if not child.transform.is_equal_approx(expected_children[child_name]):
				failures.append(SEATS[i] + "/" + child_name + ": reference moved")
			references[child_name] = [child, child.transform, child.global_transform, child.material_override]
		var original := seat.transform
		CabinSeatStructure.build(seat, cabin.datum)
		if not seat.transform.is_equal_approx(original):
			failures.append(SEATS[i] + ": rebuild changed ejection frame")
		for child_name in RETAINED_NODES:
			var child: MeshInstance3D = seat.get_node(child_name)
			var before: Array = references[child_name]
			if child != before[0] or not child.transform.is_equal_approx(before[1]) \
					or not child.global_transform.is_equal_approx(before[2]) or child.material_override != before[3]:
				failures.append(SEATS[i] + "/" + child_name + ": rebuild replaced or altered reference")
		var eye: Node3D = seat.get_node("DesignEyePoint")
		if not eye.global_position.is_equal_approx(cabin.global_transform * expected.origin):
			failures.append(SEATS[i] + ": world eye position changed")
	await get_tree().process_frame
	assert_eq(failures, [] as Array[String], "seat finish retains installation, datum nodes and materials: " + str(failures))


func _mesh_signature(mesh: Mesh) -> Array:
	var signature: Array = [mesh.get_aabb()]
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		# A rebuild must reproduce rendered buffers and retain shared finish
		# materials, without requiring fixed tessellation counts in this test.
		signature.append([hash(arrays), mesh.surface_get_material(s)])
	return signature


func _triangle_count(mesh: Mesh) -> int:
	var count := 0
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		count += (indices.size() if indices != null and not indices.is_empty() else vertices.size()) / 3
	return count


func test_rebuilding_keeps_one_bounded_materialized_visual_batch_per_seat() -> void:
	var cabin := _cabin()
	for seat_name in SEATS:
		var seat: Node3D = cabin.get_node(seat_name)
		var detail: MeshInstance3D = seat.get_node("InstalledStructure")
		var original := _mesh_signature(detail.mesh)
		for rebuild in 3:
			CabinSeatStructure.build(seat, cabin.datum)
		await get_tree().process_frame
		detail = seat.get_node("InstalledStructure")
		assert_eq(seat.find_children("InstalledStructure*", "MeshInstance3D", true, false).size(), 1,
			seat_name + ": repeated rebuild does not accumulate old batches")
		assert_eq(_mesh_signature(detail.mesh), original, seat_name + ": rebuild is deterministic")
		assert_lte(detail.mesh.get_surface_count(), 7, seat_name + ": material batch budget")
		var triangles := _triangle_count(detail.mesh)
		assert_gt(triangles, 100, seat_name + ": real installed detail is present")
		assert_lt(triangles, 6000, seat_name + ": installed detail triangle budget")
		var unmaterialized := 0
		for s in detail.mesh.get_surface_count():
			if detail.mesh.surface_get_material(s) == null:
				unmaterialized += 1
		assert_eq(unmaterialized, 0, seat_name + ": every finish surface has a material")
		assert_eq(seat.find_children("*", "CollisionObject3D", true, false).size(), 0,
			seat_name + ": soft-goods detail introduces no collisions or input targets")
		assert_eq(seat.find_children("*", "CollisionShape3D", true, false).size(), 0,
			seat_name + ": no orphan collision shapes")


func _mesh_errors(mesh: Mesh) -> Dictionary:
	var errors := {"nontriangular": 0, "missing_normals": 0, "invalid_vertex": 0,
		"invalid_normal": 0, "degenerate_triangle": 0, "reversed_normal": 0,
		"invalid_index": 0, "incomplete_triangle": 0}
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			errors["nontriangular"] += 1
			continue
		var arrays := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals := PackedVector3Array()
		if arrays[Mesh.ARRAY_NORMAL] != null:
			normals = arrays[Mesh.ARRAY_NORMAL]
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if normals.size() != vertices.size():
			errors["missing_normals"] += 1
		for vertex in vertices:
			if not vertex.is_finite():
				errors["invalid_vertex"] += 1
		for normal in normals:
			if not normal.is_finite() or absf(normal.length() - 1.0) > 0.001:
				errors["invalid_normal"] += 1
		var order := PackedInt32Array()
		if indices == null or indices.is_empty():
			for index in vertices.size():
				order.append(index)
		else:
			order = indices
		if order.size() % 3 != 0:
			errors["incomplete_triangle"] += 1
		for t in range(0, order.size() - 2, 3):
			var a := order[t]
			var b := order[t + 1]
			var c := order[t + 2]
			if mini(a, mini(b, c)) < 0 or maxi(a, maxi(b, c)) >= vertices.size():
				errors["invalid_index"] += 1
				continue
			var face := (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
			if face.length_squared() <= 1e-20:
				errors["degenerate_triangle"] += 1
				continue
			# Godot uses clockwise front faces. Smooth vertex normals may
			# differ from the triangle normal but must face its hemisphere.
			if normals.size() == vertices.size():
				for index in [a, b, c]:
					if face.normalized().dot(normals[index]) <= 0.0:
						errors["reversed_normal"] += 1
	return errors


func test_rendered_seat_meshes_have_finite_complete_faces_and_consistent_normals() -> void:
	var cabin := _cabin()
	var failures: Array[String] = []
	for seat_name in SEATS:
		for mesh_name in ["Pan", "Back", "InstalledStructure"]:
			var mesh: MeshInstance3D = cabin.get_node(seat_name + "/" + mesh_name)
			var errors := _mesh_errors(mesh.mesh)
			for kind in errors:
				if errors[kind] != 0:
					failures.append("%s/%s %s=%s" % [seat_name, mesh_name, kind, errors[kind]])
	assert_eq(failures, [] as Array[String], "actual seat mesh validation: " + str(failures))


func _material_faces(mesh: Mesh, material: Material) -> PackedVector3Array:
	var points := PackedVector3Array()
	for s in mesh.get_surface_count():
		if mesh.surface_get_material(s) != material:
			continue
		var arrays := mesh.surface_get_arrays(s)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if indices == null or indices.is_empty():
			points.append_array(vertices)
		else:
			for index in indices:
				points.append(vertices[index])
	return points


func _inside_outline(point: Vector2, outline: PackedVector2Array) -> bool:
	if Geometry2D.is_point_in_polygon(point, outline):
		return true
	# Vertices on the boundary may round to either side of the polygon.
	for i in outline.size():
		if Geometry2D.get_closest_point_to_segment(point, outline[i],
				outline[(i + 1) % outline.size()]).distance_to(point) < 0.000001:
			return true
	return false


func _pad_envelopes(seat: Node3D) -> Array[Dictionary]:
	# Snapshot of the previously accepted pad silhouettes/envelopes, with the back
	# outline's Y extents scaled for the 0.95 m tall, 0.42 m wide back (0.75 m and 0.48 m before the torso-length
	# and width changes) and the pan pad moved down and narrowed with the pan. The
	# test does not ask the new contour generator to supply its own bounds.
	var back: Node3D = seat.get_node("Back")
	var back_face := back.transform
	back_face.origin -= back_face.basis.z * 0.049
	return [{"name": "back", "xf": back_face, "depth": 0.030,
		"outline": PackedVector2Array([Vector2(-0.147, -0.4085), Vector2(0.147, -0.4085),
			Vector2(0.168, -0.3325), Vector2(0.1386, -0.0475), Vector2(0.1638, 0.1615),
			Vector2(0.1302, 0.2185), Vector2(-0.1302, 0.2185), Vector2(-0.1638, 0.1615),
			Vector2(-0.1386, -0.0475), Vector2(-0.168, -0.3325)]),
		"centre": Vector2(0, -0.07), "flank": Vector2(0.13, -0.07)},
		{"name": "pan", "xf": Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, -0.698, 0.075)),
		"depth": 0.028,
		"outline": PackedVector2Array([Vector2(-0.1188, -0.1825), Vector2(0.1188, -0.1825),
			Vector2(0.1638, -0.1375), Vector2(0.1638, 0.1375), Vector2(0.1188, 0.1825),
			Vector2(-0.1188, 0.1825), Vector2(-0.1638, 0.1375), Vector2(-0.1638, -0.1375)]),
		"centre": Vector2.ZERO, "flank": Vector2(0.15, 0)}]


func _in_pad_envelope(point: Vector3, pad: Dictionary) -> bool:
	return point.z >= -float(pad["depth"]) - 0.000001 and point.z <= 0.000001 \
		and _inside_outline(Vector2(point.x, point.y), pad["outline"])


func _front_z(faces: PackedVector3Array, point: Vector2) -> float:
	var nearest := INF
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(Vector3(point.x, point.y, -0.12),
			Vector3(point.x, point.y, 0.001), faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			nearest = minf(nearest, hit.z)
	return nearest


func test_underlays_join_each_pad_to_the_seat_shell() -> void:
	var cabin := _cabin()
	for seat_name in SEATS:
		var seat := cabin.get_node(seat_name) as Node3D
		var detail := seat.get_node("InstalledStructure") as MeshInstance3D
		var foam := _material_faces(detail.mesh, CabinMaterials.get_material("seat"))
		for pad in _pad_envelopes(seat):
			var gap := 0.022 if pad["name"] == "pan" else 0.009
			var missing := 0
			for corner: Vector2 in pad["outline"]:
				for z in [0.0, gap]:
					var target: Vector3 = pad["xf"] * Vector3(corner.x, corner.y, z)
					var contact := false
					for point in foam:
						if point.distance_squared_to(target) < 1e-12:
							contact = true
							break
					if not contact:
						missing += 1
			assert_eq(missing, 0, seat_name + "/" + pad["name"] + ": both edges of the underlay meet the profiles")


func test_cushions_keep_the_approved_envelopes_and_webbing_stays_outside_padding() -> void:
	var cabin := _cabin()
	var failures: Array[String] = []
	for seat_name in SEATS:
		var seat: Node3D = cabin.get_node(seat_name)
		var detail: MeshInstance3D = seat.get_node("InstalledStructure")
		var cushion := _material_faces(detail.mesh, CabinSeatStructure._cushion())
		var webbing := _material_faces(detail.mesh, CabinSeatStructure._webbing())
		assert_gt(cushion.size(), 100, seat_name + ": actual cushion triangles inspected")
		assert_gt(webbing.size(), 100, seat_name + ": actual webbing triangles inspected")
		var pads := _pad_envelopes(seat)
		var escaped := 0
		for point in cushion:
			var contained := false
			for pad in pads:
				if _in_pad_envelope(pad["xf"].affine_inverse() * point, pad):
					contained = true
					break
			if not contained:
				escaped += 1
		if escaped > 0:
			failures.append("%s: %d cushion vertices exceed approved envelopes" % [seat_name, escaped])
		for pad in pads:
			var inverse: Transform3D = pad["xf"].affine_inverse()
			var local_faces := PackedVector3Array()
			for point in cushion:
				local_faces.append(inverse * point)
			var centre := _front_z(local_faces, pad["centre"])
			var flank := _front_z(local_faces, pad["flank"])
			if not is_finite(centre) or not is_finite(flank) or centre >= flank - 0.001:
				failures.append(seat_name + "/" + pad["name"] + ": missing shallow physical crown")
			# Probe the actual webbing vertices and triangle centres against
			# the rendered cushion face, not the cushion's enclosing cuboid.
			var samples := {}
			for point in webbing:
				samples[inverse * point] = true
			for i in range(0, webbing.size(), 3):
				samples[inverse * ((webbing[i] + webbing[i + 1] + webbing[i + 2]) / 3.0)] = true
			var penetrations := 0
			for point: Vector3 in samples:
				if not _in_pad_envelope(point, pad):
					continue
				var front := _front_z(local_faces, Vector2(point.x, point.y))
				if is_finite(front) and point.z > front + 0.00001:
					penetrations += 1
			if penetrations > 0:
				failures.append("%s/%s: %d webbing samples penetrate cushion" % [seat_name, pad["name"], penetrations])
	assert_eq(failures, [] as Array[String], "physical cushion and webbing fit: " + str(failures))


func _ribbon_topology(faces: PackedVector3Array) -> Dictionary:
	var positions := {}
	var adjacency := {}
	var edges := {}
	var area := 0.0
	var signed_volume := 0.0
	for i in range(0, faces.size(), 3):
		var ids: Array[int] = []
		for j in 3:
			# Welding by physical position allows independent edge/cap normals
			# without treating their duplicated vertices as cracks.
			var key := Vector3i((faces[i + j] * 10000000.0).round())
			if not positions.has(key):
				positions[key] = positions.size()
				adjacency[positions[key]] = {}
			ids.append(positions[key])
		for j in 3:
			var a := ids[j]
			var b := ids[(j + 1) % 3]
			var edge := Vector2i(mini(a, b), maxi(a, b))
			edges[edge] = int(edges.get(edge, 0)) + 1
			adjacency[a][b] = true
			adjacency[b][a] = true
		area += (faces[i + 1] - faces[i]).cross(faces[i + 2] - faces[i]).length() * 0.5
		signed_volume -= faces[i].dot(faces[i + 1].cross(faces[i + 2])) / 6.0
	var open_edges := 0
	for uses in edges.values():
		if uses != 2:
			open_edges += 1
	var remaining := adjacency.duplicate()
	var components := 0
	while not remaining.is_empty():
		components += 1
		var pending: Array = [remaining.keys()[0]]
		while not pending.is_empty():
			var current: int = pending.pop_back()
			if not remaining.has(current):
				continue
			remaining.erase(current)
			pending.append_array(adjacency[current].keys())
	return {"open_edges": open_edges, "components": components,
		"effective_thickness": 2.0 * signed_volume / area if area > 0.0 else 0.0}


func test_each_hanging_strap_is_continuous_closed_and_thin() -> void:
	var cabin := _cabin()
	for seat_name in SEATS:
		var detail: MeshInstance3D = cabin.get_node(seat_name + "/InstalledStructure")
		var faces := _material_faces(detail.mesh, CabinSeatStructure._webbing())
		var topology := _ribbon_topology(faces)
		assert_eq(topology["open_edges"], 0, seat_name + ": no torn joins, uncapped ends or nonmanifold seams")
		assert_eq(topology["components"], 4, seat_name + ": two shoulder and two lap ribbons stay individually connected")
		assert_gt(topology["effective_thickness"], 0.001, seat_name + ": webbing has outward faces and real thickness")
		assert_lt(topology["effective_thickness"], 0.004, seat_name + ": webbing remains thin rather than solid belt blocks")
