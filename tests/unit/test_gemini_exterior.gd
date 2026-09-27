## M5A: the runtime exterior reads the same outer-mould-line file as the
## Blender build, and the drawing can be re-derived from it in the engine.
extends GutTest

const TOL_DEG := 0.05
const TOL_IN := 0.02
const SEGMENTS := 24


func _point(assembly: String, station: float) -> Dictionary:
	for row in GeminiExterior.points(assembly):
		if absf(float(row["station_in"]) - station) < 1e-9:
			return row
	assert_true(false, "%s: no profile point at Z%s" % [assembly, station])
	return {}


func test_both_assemblies_are_present_with_labelled_points() -> void:
	var names: Array = GeminiExterior.assemblies()
	assert_eq(names, ["GEO_ADAPTER", "GEO_REENTRY_MODULE"])
	for assembly in names:
		var rows: Array = GeminiExterior.points(assembly)
		assert_gt(rows.size(), 1, "%s: needs a profile" % assembly)
		var previous := INF
		for row in rows:
			assert_true(row["confidence"] in ["drawing", "derived"], "%s: confidence" % assembly)
			assert_true(str(row["note"]).strip_edges() != "", "%s: every point states its basis" % assembly)
			var station := float(row["station_in"])
			assert_lt(station, previous, "%s: profile runs nose to tail" % assembly)
			previous = station


func test_printed_angles_re_derive_from_the_profile() -> void:
	var module: String = GeminiExterior.REENTRY_MODULE
	# R&R taper, printed 7 degrees.
	assert_almost_eq(GeminiExterior.half_angle_deg(_point(module, 233.97), _point(module, 201.47)), 7.0, TOL_DEG)
	# RCS section is cylindrical.
	assert_almost_eq(GeminiExterior.half_angle_deg(_point(module, 201.47), _point(module, 173.97)), 0.0, 1e-9)
	# Conical section, 20 degrees, closing on the 90.00 in heat shield base.
	assert_almost_eq(GeminiExterior.half_angle_deg(_point(module, 173.97), _point(module, 103.44)), 20.0, 0.1)
	assert_almost_eq(float(_point(module, 103.44)["diameter_in"]), 90.0, 1e-9)
	# Adapter, one 10 degree cone over 90.00 in.
	var adapter: String = GeminiExterior.ADAPTER
	assert_almost_eq(GeminiExterior.half_angle_deg(_point(adapter, 103.44), _point(adapter, 13.44)), 10.0, TOL_DEG)
	# The heat shield base steps 1.70 in outboard of the adapter.
	var step: float = float(_point(module, 103.44)["diameter_in"]) - float(_point(adapter, 103.44)["diameter_in"])
	assert_almost_eq(step, 1.70, 1e-9)


func test_envelope_matches_the_transcribed_length() -> void:
	var nose: float = float(GeminiExterior.points(GeminiExterior.REENTRY_MODULE)[0]["station_in"])
	assert_almost_eq(nose - 103.44, 135.53, TOL_IN)


func test_profile_is_metres_in_the_body_frame() -> void:
	# Vector2 is single precision, so these compare at float32 tolerance.
	var profile: Array[Vector2] = GeminiExterior.profile_body_m(GeminiExterior.REENTRY_MODULE)
	assert_almost_eq(profile[0].x, GeminiFrame.station_in_to_body_x_m(238.97), 1e-6)
	assert_almost_eq(profile[0].y, 0.0, 1e-9)
	# Radii, not diameters: the heat shield base is 45 in, not 90.
	assert_almost_eq(profile[4].y, 45.0 * Units.INCH_IN_M, 1e-6)
	# The runtime conversion agrees with the frame the rest of the sim uses.
	assert_almost_eq(
		GeminiExterior.station_to_body_x_m(13.44), GeminiFrame.station_in_to_body_x_m(13.44), 1e-12
	)


func test_datum_markers_resolve_onto_the_profile() -> void:
	assert_almost_eq(GeminiExterior.datum_station_in(GeminiExterior.ADAPTER, "DATUM_ROOT"), 0.0, 1e-9)
	assert_almost_eq(
		GeminiExterior.datum_station_in(GeminiExterior.REENTRY_MODULE, "DATUM_HEATSHIELD_BASE"), 103.44, 1e-9
	)
	assert_almost_eq(GeminiExterior.datum_station_in(GeminiExterior.ADAPTER, "DATUM_ADAPTER_AFT"), 13.44, 1e-9)
	assert_true(is_nan(GeminiExterior.datum_station_in(GeminiExterior.ADAPTER, "DATUM_NOT_A_THING")))


func test_meshes_build_closed_and_wound_outward() -> void:
	for assembly: String in GeminiExterior.assemblies():
		var mesh: ArrayMesh = GeminiExterior.build_mesh(assembly, SEGMENTS)
		assert_not_null(mesh, assembly)
		var arrays: Array = mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		assert_eq(indices.size() % 3, 0, "%s: triangles" % assembly)

		# Every directed edge appears once and its reverse appears once.
		var directed := {}
		var volume := 0.0
		for t in indices.size() / 3:
			var a := indices[t * 3]
			var b := indices[t * 3 + 1]
			var c := indices[t * 3 + 2]
			for edge in [[a, b], [b, c], [c, a]]:
				var key := "%d>%d" % [edge[0], edge[1]]
				directed[key] = int(directed.get(key, 0)) + 1
			volume += verts[a].dot(verts[b].cross(verts[c])) / 6.0
		for key in directed:
			assert_eq(int(directed[key]), 1, "%s: duplicate directed edge %s" % [assembly, key])
			var parts: PackedStringArray = str(key).split(">")
			assert_true(directed.has("%s>%s" % [parts[1], parts[0]]), "%s: open edge %s" % [assembly, key])
		assert_gt(volume, 0.0, "%s: faces must wind outward" % assembly)


func test_mesh_vertices_sit_on_the_profile() -> void:
	var assembly: String = GeminiExterior.REENTRY_MODULE
	var radii := {}
	for point: Vector2 in GeminiExterior.profile_body_m(assembly):
		radii[snappedf(point.x, 1e-6)] = point.y
	var arrays: Array = GeminiExterior.build_mesh(assembly, SEGMENTS).surface_get_arrays(0)
	for v in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array):
		var expected: float = radii[snappedf(v.x, 1e-6)]
		var radius := Vector2(v.y, v.z).length()
		# Either on the profile, or the centre of an end cap.
		assert_true(
			absf(radius - expected) < 1e-6 or absf(radius) < 1e-9,
			"vertex at x=%f has radius %f, profile says %f" % [v.x, radius, expected]
		)


func test_degenerate_requests_are_refused() -> void:
	assert_null(GeminiExterior.build_mesh("GEO_NOT_A_THING", SEGMENTS))
	assert_null(GeminiExterior.build_mesh(GeminiExterior.ADAPTER, 2))


func test_build_node_places_every_section_on_the_datum() -> void:
	# The count is asserted against SECTIONS rather than a literal, so adding a
	# material section does not silently fail a test that only counted children.
	var root: Node3D = GeminiExterior.build_node(SEGMENTS)
	assert_eq(root.get_child_count(), GeminiExterior.SECTIONS.size())
	for child in root.get_children():
		assert_true(child is MeshInstance3D, "%s" % child.name)
		assert_almost_eq((child as MeshInstance3D).transform.origin.length(), 0.0, 1e-9)
	root.free()


func test_sections_cover_the_profiles_without_overlap() -> void:
	# Each station range must lie on its assembly and meet its neighbour, so no
	# band of hull is left unpainted or painted twice.
	var by_assembly := {}
	for section in GeminiExterior.SECTIONS:
		var a: String = str(section["assembly"])
		if not by_assembly.has(a):
			by_assembly[a] = []
		by_assembly[a].append(section)
	for assembly in by_assembly:
		var rows: Array = GeminiExterior.points(assembly)
		var nose: float = float(rows[0]["station_in"])
		var tail: float = float(rows[rows.size() - 1]["station_in"])
		var sections: Array = by_assembly[assembly]
		assert_almost_eq(float(sections[0]["from_in"]), nose, 1e-6, "%s: starts at the nose" % assembly)
		assert_almost_eq(float(sections[sections.size() - 1]["to_in"]), tail, 1e-6, "%s: ends at the tail" % assembly)
		for i in range(sections.size() - 1):
			assert_almost_eq(float(sections[i]["to_in"]), float(sections[i + 1]["from_in"]), 1e-6,
				"%s: section %d must meet section %d" % [assembly, i, i + 1])


func test_material_identity_follows_the_object_record() -> void:
	var role_of := {}
	for section in GeminiExterior.SECTIONS:
		role_of[str(section["name"])] = str(section["role"])
	# NASM A19670209000: cylindrical section beryllium, conical Rene 41.
	assert_eq(role_of["RCS_BERYLLIUM"], "beryllium_shingle")
	assert_eq(role_of["CONE_RENE41"], "rene41_conical")
	# The adapter is not covered by that record and must not borrow the cone.
	assert_eq(role_of["ADAPTER"], "exterior_unsourced")
	assert_ne(role_of["ADAPTER"], role_of["CONE_RENE41"], "adapter must not assert an unsourced material")


func test_each_section_builds_and_carries_its_material() -> void:
	var root: Node3D = GeminiExterior.build_node(SEGMENTS)
	assert_eq(root.get_child_count(), GeminiExterior.SECTIONS.size())
	for child in root.get_children():
		var mi := child as MeshInstance3D
		assert_not_null(mi, "%s" % child.name)
		assert_not_null(mi.mesh, "%s: mesh" % child.name)
		assert_not_null(mi.material_override, "%s: material" % child.name)
	root.free()


func test_rendered_sections_map_the_corrugation_fore_and_aft() -> void:
	# The Rene 41 map's ridges run along +V. On the flown S/C 4 the cone's
	# beads run fore and aft (NASM photos), so every vertex on one meridian
	# must share its U, and V must grow along the body.
	var mesh := GeminiExterior.build_section_mesh(GeminiExterior.REENTRY_MODULE, 173.97, 103.44, 32)
	assert_not_null(mesh)
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	assert_eq(uvs.size(), verts.size(), "every vertex has a UV")
	assert_eq(normals.size(), verts.size(), "every vertex has a normal")
	assert_false((arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).is_empty(), "tangents for the normal map")
	var u_of_angle := {}
	var fore_v := INF
	var aft_v := -INF
	for i in verts.size():
		var v := verts[i]
		var r := Vector2(v.y, v.z).length()
		if r < 0.1 or absf(normals[i].x) > 0.99:
			continue # cap vertices
		var angle := snappedf(fposmod(atan2(v.z, v.y), TAU), 1e-4)
		if angle > TAU - 1e-3:
			continue # the duplicated seam column carries U = TAU x radius
		if u_of_angle.has(angle):
			assert_almost_eq(uvs[i].x, float(u_of_angle[angle]), 1e-6, "U constant along a meridian")
		else:
			u_of_angle[angle] = uvs[i].x
		# Outward: the normal points away from the axis.
		assert_gt(normals[i].dot(Vector3(0.0, v.y, v.z)), 0.0, "normal points outward")
		if is_equal_approx(v.x, GeminiFrame.station_in_to_body_x_m(173.97)):
			fore_v = minf(fore_v, uvs[i].y)
		if is_equal_approx(v.x, GeminiFrame.station_in_to_body_x_m(103.44)):
			aft_v = maxf(aft_v, uvs[i].y)
	assert_eq(u_of_angle.size(), 32, "one U per meridian")
	assert_gt(aft_v, fore_v, "V runs fore to aft along the body")
