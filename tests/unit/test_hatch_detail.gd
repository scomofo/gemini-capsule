## Trim must be physically distinct from its frame and leave the window
## pane (CabinWindowOutline) clear.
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


func test_window_trim_and_bezel_leave_the_whole_pane_clear() -> void:
	var cabin := _new_cabin()
	# Probe just inside every outline vertex, including the tip and the
	# rounded blunt corners, where a lip sized to the old rectangle intruded.
	for pair in [["L", -1.0], ["R", 1.0]]:
		var plate := cabin.get_node("Hatch" + pair[0] + "/Plate") as Node3D
		var lip := plate.get_node("WindowStructuralLip") as MeshInstance3D
		var bezel := plate.get_node("WindowBezel") as MeshInstance3D
		var outline := CabinWindowOutline.points(cabin.datum.window_size,
			cabin.datum.window_narrow_sign(pair[1]))
		for p in outline:
			var q: Vector2 = p * 0.99
			for mesh in [lip, bezel]:
				assert_false(_hits_local(mesh, Vector3(q.x, -0.1, q.y), Vector3(q.x, 0.1, q.y)),
					pair[0] + ": pane unobstructed at (%s, %s)" % [q.x, q.y])
		# Just outside the pane the bezel closes the plate's rectangular hole.
		var corner: Vector2 = cabin.datum.window_size * 0.5 - Vector2.ONE * 0.002
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				assert_true(_hits_local(bezel, Vector3(sx * corner.x, -0.1, sz * corner.y),
					Vector3(sx * corner.x, 0.1, sz * corner.y)),
					pair[0] + ": bezel fills the hole corner (%s, %s)" % [sx, sz])


func test_formed_returns_keep_deep_support_local_to_the_outboard_sill() -> void:
	var cabin := _new_cabin()
	for pair in [["L", -1.0], ["R", 1.0]]:
		var frame := cabin.get_node("HatchStructure/FixedFrame" + pair[0]) as Node3D
		var outboard: float = pair[1]
		var perimeter := frame.get_node("DeepPerimeter") as MeshInstance3D
		var return_lip := frame.get_node("InnerReturn") as MeshInstance3D
		# The old uniform beam crossed all these paths beneath the aperture.
		# A formed return retains its seal seat above them, while the deeper
		# sill and its local bracket support remain on the outboard side.
		var low_start := Vector3(0, -0.08, 0)
		for end in [Vector3(-outboard * 0.42, -0.08, 0),
				Vector3(0, -0.08, -0.67), Vector3(0, -0.08, 0.67)]:
			assert_false(_hits_local(perimeter, low_start, end), pair[0] + ": no deep beam across the centre or end return")
			assert_false(_hits_local(return_lip, low_start, end), pair[0] + ": return lip follows the shallow section")
		assert_true(_hits_local(perimeter, low_start, Vector3(outboard * 0.42, -0.08, 0)),
			pair[0] + ": outboard sill retains substantial depth")
		assert_true(_hits_local(perimeter, Vector3(0, -0.028, 0), Vector3(-outboard * 0.42, -0.028, 0)),
			pair[0] + ": inboard seal seat and rounded lip remain present")


func test_positive_opening_angles_move_both_leaves_out_of_the_cabin() -> void:
	for angle in [15.0, 45.0, 90.0]:
		var cabin: Node3D = CABIN.instantiate()
		cabin.datum = CabinDatum.new()
		cabin.datum.hatch_open_deg = angle
		add_child_autofree(cabin)
		for suffix in ["L", "R"]:
			var frame := cabin.get_node("HatchStructure/FixedFrame" + suffix) as Node3D
			var plate := cabin.get_node("Hatch" + suffix + "/Plate") as Node3D
			var window := plate.get_node("Window") as Node3D
			# The frame's +Y points out of the closed hatch plane. The former
			# sign swung both inner edges and their windows down into the cabin.
			assert_gt(frame.to_local(plate.global_position).y, 0.08,
				"%s at %s degrees: leaf opens outward" % [suffix, angle])
			assert_gt(frame.to_local(window.global_position).y, 0.08,
				"%s at %s degrees: glazing follows the outward leaf" % [suffix, angle])
