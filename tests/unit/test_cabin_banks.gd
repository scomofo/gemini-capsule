## Native bank detail must stay on the actual installed surfaces and must not
## add apparent interactions to systems that have not been implemented.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func test_side_hardware_fits_its_installed_faces_without_new_input_targets() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var detail: MeshInstance3D = cabin.get_node("SideEquipment")
	assert_true(detail.get_meta("visual_only", false))
	assert_eq(detail.find_children("*", "CollisionObject3D", true, false).size(), 0)
	var accepted := []
	for p in cabin.datum.panels:
		if p["name"] in ["LeftCircuitBreakerPanel", "RightCircuitBreakerPanel", "LeftSwitchPanel", "RightSwitchPanel", "WaterManagementPanel"]:
			accepted.append(p)
	var escaped := PackedVector3Array()
	var points := detail.mesh.get_faces()
	for point in points:
		var on_face := false
		for p in accepted:
			var local: Vector3 = cabin.panel_node(p["name"]).to_local(detail.to_global(point))
			if local.z >= -0.002 and local.z <= 0.055 and CabinPanelStructure.contains(p, Vector2(local.x, local.y)):
				on_face = true
				break
		if not on_face:
			escaped.append(point)
	assert_eq(escaped.size(), 0, "bank mesh vertices fit actual panel faces; first escape: " + str(escaped[0] if not escaped.is_empty() else "none"))
	assert_gt(points.size(), 1000, "probe inspects nonempty actual geometry")
	assert_lt(points.size() / 3, 15000, "bank detail stays within its static geometry budget")
	assert_eq(detail.mesh.get_surface_count(), 4, "bank hardware and captions share four draw surfaces")


func test_overhead_hardware_fits_the_datum_and_remains_passive() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var mount: Node3D = cabin.panel_node("OverheadPanel")
	var detail: Node3D = mount.get_node("OverheadEquipment")
	assert_true(detail.get_meta("visual_only", false))
	assert_eq(detail.find_children("*", "CollisionObject3D", true, false).size(), 0)
	var profile: Dictionary
	for p in cabin.datum.panels:
		if p["name"] == "OverheadPanel":
			profile = p
	var meshes: Array[Node] = detail.find_children("*", "MeshInstance3D", true, false)
	if detail is MeshInstance3D:
		meshes.append(detail)
	var escaped := 0
	var triangles := 0
	for mesh: MeshInstance3D in meshes:
		var points := mesh.mesh.get_faces()
		triangles += points.size() / 3
		for point in points:
			var local := mount.to_local(mesh.to_global(point))
			if not CabinPanelStructure.contains(profile, Vector2(local.x, local.y)):
				escaped += 1
	assert_eq(escaped, 0, "all overhead hardware including tethers fits the installed outline")
	assert_gt(triangles, 1000, "probe covers the generated bank")
	assert_lt(triangles, 20000, "overhead detail has a bounded geometry budget")


func test_overhead_detail_clears_the_real_centre_spine_by_one_mm() -> void:
	var cabin: Node3D = CABIN.instantiate()
	cabin.datum = CabinDatum.new()
	add_child_autofree(cabin)
	var detail := cabin.panel_node("OverheadPanel").get_node("OverheadEquipment") as MeshInstance3D
	var spine := cabin.get_node("PanelStructure/HatchCentreSpine") as MeshInstance3D
	var to_spine := spine.global_transform.affine_inverse() * detail.global_transform
	var faces := detail.mesh.get_faces()
	var max_z := -INF
	for point in faces:
		max_z = maxf(max_z, (to_spine * point).z)
	# A whole-mesh separating plane is stronger than checking whether any
	# vertices are inside the box: every triangle is a convex combination of
	# its vertices, so this Z gap proves no face can cross into the spine.
	assert_gt(faces.size(), 1000, "clearance checks the nonempty rendered bank")
	var gap := spine.mesh.get_aabb().position.z - max_z
	assert_gt(gap, 0.001, "every equipment triangle stays at least 1 mm forward of the spine")
