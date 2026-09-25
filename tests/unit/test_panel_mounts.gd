## Attachments use the cockpit data frame, independently of the modelling
## axes of the rendered plate. Validate world positions, not mesh names alone.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _assert_mounts(cabin: Node3D) -> void:
	var panels_by_name := {}
	for panel in cabin.datum.panels:
		panels_by_name[panel["name"]] = panel
		var mount: Node3D = cabin.panel_node(panel["name"])
		var expected: Transform3D = cabin.global_transform * CabinDatum.panel_transform(panel)
		assert_almost_eq(mount.global_position.distance_to(expected.origin), 0.0, 1e-6, panel["name"] + ": front face")
		for axis in range(3):
			assert_almost_eq(mount.global_basis[axis].distance_to(expected.basis[axis]), 0.0, 1e-6, panel["name"] + ": mounting axis")
	var layout := CockpitLayout.load_default()
	var made := layout.build(cabin)
	for row in layout.rows:
		if not made.has(row["id"]): continue
		var panel: Dictionary = panels_by_name[row["panel"]]
		var plane: Transform3D = cabin.global_transform * CabinDatum.panel_transform(panel)
		var z := float(CockpitLayout.parse_params(row["params"]).get("z_mm", "0")) / 1000.0
		var expected: Vector3 = plane * Vector3(float(row["x_mm"]) / 1000.0, float(row["y_mm"]) / 1000.0, z)
		assert_almost_eq(made[row["id"]].global_position.distance_to(expected), 0.0, 1e-6, row["id"] + ": CSV coordinates")
		assert_almost_eq(made[row["id"]].global_basis.z.dot(plane.basis.z), 1.0, 1e-6, row["id"] + ": faces the crew")
		var label: Label3D = cabin.panel_node(row["panel"]).get_node_or_null(row["id"] + "Label")
		if label != null:
			var local: Vector3 = plane.affine_inverse() * label.global_position
			assert_gt(local.z, 0.0, row["id"] + ": lettering above the front face")


func test_shipped_panel_attachments_follow_the_datum() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	_assert_mounts(cabin)


func test_imported_mesh_axes_do_not_rotate_the_controls() -> void:
	# glTF converts Blender's Z-up coordinates in mesh data as well as node
	# transforms. This synthetic import deliberately has non-cockpit axes.
	var root := Node3D.new()
	root.name = "ImportedPanels"
	var datum := CabinDatum.new()
	var authored := {}
	for panel in datum.panels:
		var plate := MeshInstance3D.new()
		plate.name = panel["name"]
		plate.mesh = BoxMesh.new()
		plate.transform = CabinDatum.panel_transform(panel) * Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, -0.01))
		root.add_child(plate)
		plate.owner = root
		authored[panel["name"]] = plate.transform
	var scene := PackedScene.new()
	assert_eq(scene.pack(root), OK)
	root.free()
	var cabin: Node3D = CABIN.instantiate()
	cabin.panels_scene = scene
	cabin.transform = Transform3D(Basis(Vector3.UP, 0.3), Vector3(1, 2, 3))
	add_child_autofree(cabin)
	_assert_mounts(cabin)
	for panel in datum.panels:
		assert_eq(cabin.panel_mesh(panel["name"]).transform, authored[panel["name"]], "authored geometry is unchanged")


func test_wall_cutout_shader_retains_the_delivered_material() -> void:
	var original := CabinMaterials.get_material("wall")
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color.WHITE
	var pixels := Image.create(2, 2, false, Image.FORMAT_RGB8)
	pixels.fill(Color(0.4, 0.4, 0.4))
	wall.albedo_texture = ImageTexture.create_from_image(pixels)
	wall.roughness_texture = wall.albedo_texture
	wall.normal_texture = wall.albedo_texture
	wall.roughness = 1.0
	CabinMaterials._cache["wall"] = wall
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	CabinMaterials._cache["wall"] = original
	var material: ShaderMaterial = cabin.get_node("PressureVessel/ConeWall").material_override
	assert_true(material.get_shader_parameter("use_material_maps"))
	assert_eq(material.get_shader_parameter("albedo_map"), wall.albedo_texture, "white multiplier must retain its measured albedo map")
	assert_eq(material.get_shader_parameter("roughness_map"), wall.roughness_texture)
	assert_eq(material.get_shader_parameter("normal_map"), wall.normal_texture)
