## Trim must be physically distinct from its frame and leave the existing
## window aperture clear. NASM open-hatch photos do not supply a new pane shape.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func _new_cabin() -> Node3D:
	var cabin: Node3D = CABIN.instantiate()
	cabin.datum = CabinDatum.new()
	return add_child_autofree(cabin)


func _hits_local(mesh: MeshInstance3D, start: Vector3, end: Vector3) -> bool:
	var faces := mesh.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if Geometry3D.segment_intersects_triangle(start, end,
				faces[i], faces[i + 1], faces[i + 2]) != null:
			return true
	return false


func test_seal_has_a_real_channel_instead_of_a_coplanar_frame_face() -> void:
	var cabin := _new_cabin()
	for suffix in ["L", "R"]:
		var frame := cabin.get_node("HatchStructure/FixedFrame" + suffix + "/DeepPerimeter") as MeshInstance3D
		var seal := cabin.get_node("HatchStructure/FixedFrame" + suffix + "/PressureSeal") as MeshInstance3D
		# Probe through the exposed seal into its first millimetre of depth.
		# A solid frame sharing that face hid the orange band through z-fighting.
		var aperture_edge: float = (cabin.datum.hatch_size.x - 0.034) * 0.5
		var seal_height := (CabinHatchStructure.SEAL_BOTTOM + CabinHatchStructure.SEAL_TOP) * 0.5
		var start := Vector3(0, seal_height, 0)
		var just_inside := Vector3(aperture_edge + 0.001, seal_height, 0)
		assert_true(_hits_local(seal, start, just_inside), suffix + ": orange seal is exposed at the aperture")
		assert_false(_hits_local(frame, start, just_inside), suffix + ": metal does not share the visible seal face")
		assert_true(_hits_local(frame, start, Vector3(aperture_edge + 0.008, seal_height, 0)),
			suffix + ": structural metal remains behind the seal")
		for y in [CabinHatchStructure.SEAL_BOTTOM - 0.002, CabinHatchStructure.SEAL_TOP + 0.002]:
			assert_true(_hits_local(frame, Vector3(0, y, 0), Vector3(aperture_edge + 0.001, y, 0)),
				suffix + ": metal wall continues above and below the narrow channel")


func test_window_trim_leaves_every_corner_of_the_existing_aperture_clear() -> void:
	var cabin := _new_cabin()
	# Corners are deliberately included: rounded glazing inferred from the
	# panorama's blue mask would intrude here and incorrectly pass a centre ray.
	var half: Vector2 = cabin.datum.window_size * 0.5 - Vector2.ONE * 0.001
	for suffix in ["L", "R"]:
		var lip := cabin.get_node("Hatch" + suffix + "/Plate/WindowStructuralLip") as MeshInstance3D
		for x in [-half.x, 0.0, half.x]:
			for z in [-half.y, 0.0, half.y]:
				assert_false(_hits_local(lip, Vector3(x, -0.1, z), Vector3(x, 0.1, z)),
					suffix + ": original window aperture remains unobstructed at (%s, %s)" % [x, z])
