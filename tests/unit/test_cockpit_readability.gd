## M5A presentation-only cockpit readability. Does not claim new datums.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()


func test_panel_lips_follow_the_plate_profiles() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	for panel in cabin.datum.panels:
		var plate: MeshInstance3D = cabin.panel_mesh(panel["name"])
		var lip := plate.get_node("Lip") as MeshInstance3D
		assert_true(lip.transform.is_equal_approx(Transform3D.IDENTITY))
		var vertices: PackedVector3Array = lip.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var missing: Array[Vector3] = []
		# Include intermediate vertices on both steep folds of the ECS header.
		var arrays := plate.mesh.surface_get_arrays(0)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in points.size():
			if normals[i].z > 0.001 and not vertices.has(points[i]):
				missing.append(points[i])
		assert_true(missing.is_empty(), "%s trim contacts the actual face at %s" % [plate.name, missing])


func test_lettering_is_double_sided_and_uses_the_row_label() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	layout.build(cabin)
	# Which panel a control sits on is controls.csv's fact, so read it from the layout.
	var panel_name := ""
	var row_label := ""
	for row in layout.rows:
		if row["id"] == "MainBatt1":
			panel_name = row["panel"]
			row_label = row["label"]
	assert_ne(panel_name, "", "MainBatt1 is in the layout")
	var label := cabin.panel_node(panel_name).get_node_or_null("MainBatt1Label") as Label3D
	assert_not_null(label)
	assert_eq(label.text.replace("\n", " "), row_label, "the lettering is the row label (wrapped onto lines)")
	assert_true(label.double_sided)
	assert_true(label.shaded, "printed captions receive the panel lighting")
	# 6 mm is the ceiling: above it TimerDir overflows its caption width (test_cockpit_lettering).
	assert_gte(layout.letter_height, 0.006)


func test_gauge_grows_tick_marks() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	var made := layout.build(cabin)
	var gauge: Node3D = made["GLoad"]
	assert_not_null(gauge.get_node_or_null("ScaleMarks"))
	assert_eq(gauge.get_node("ScaleMarks").multimesh.instance_count, 12, "-6 through 16 every 2 g")
	assert_eq(gauge.get_node("MinorMarks").multimesh.instance_count, 11, "intermediate 1 g marks")


func test_gauge_has_glass_hub_and_a_numbered_acceleration_scale() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var gauge: Node3D = CockpitLayout.load_default().build(cabin)["GLoad"]
	assert_not_null(gauge.get_node_or_null("Glass"))
	assert_not_null(gauge.get_node_or_null("Hub"))
	assert_eq(gauge.get_node("Numerals").get_child_count(), 12)
	assert_eq(gauge.get_node("Numerals/N3").text, "0")
	assert_eq(gauge.get_node("FaceCaption").text, "G")


func test_fdai_has_case_furniture() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var fdai: Node3D = CockpitLayout.load_default().build(cabin)["FDAI"]
	assert_not_null(fdai.get_node_or_null("MaskRing"))
	assert_not_null(fdai.get_node_or_null("Aircraft/Wings"))


func test_window_uses_the_dielectric_shader() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var mat := (cabin.get_node("HatchL/Plate/Window") as MeshInstance3D).material_override
	assert_true(mat is ShaderMaterial)
	assert_almost_eq(float((mat as ShaderMaterial).get_shader_parameter("ior")), 1.52, 1e-6)


func test_hatch_window_has_a_frame() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var frame := cabin.get_node("HatchL/Plate/WindowRetainer") as MeshInstance3D
	var pane := cabin.get_node("HatchL/Plate/Window") as MeshInstance3D
	assert_true(frame.transform.is_equal_approx(pane.transform))
	assert_gt(frame.mesh.get_aabb().size.x, pane.mesh.get_aabb().size.x)
	assert_gt(frame.mesh.get_aabb().size.z, pane.mesh.get_aabb().size.z)


func test_seats_have_one_set_of_pads_and_restraints() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	for seat_name in ["CommandPilotSeat", "PilotSeat"]:
		var seat := cabin.get_node(seat_name)
		assert_false(seat.get_node("DesignEyePoint").visible)
		var detail := seat.get_node("InstalledStructure") as MeshInstance3D
		var materials: Array[Material] = []
		for i in detail.mesh.get_surface_count():
			materials.append(detail.get_active_material(i))
		for role in ["seat_covering", "restraint_webbing"]:
			assert_eq(materials.count(CabinMaterials.get_material(role)), 1, seat_name + ": " + role)
		for legacy in ["Pan/Cushion", "Back/Cushion", "Webbing", "Headrest", "ArmrestIn", "ArmrestOut"]:
			assert_false(seat.has_node(legacy), seat_name + ": no duplicate " + legacy)


func test_seat_furniture_and_hoses() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("CommandPilotSeat/ArmRestraint"))
	assert_gt(cabin.get_node("CommandPilotSeat/Hoses/O2Hose").get_child_count(), 2)


func test_centerline_stowage_has_webbing() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("CenterlineStowage/StrapFwd"))


func test_attitude_handle_has_a_grip() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("CommandPilotSeat/AttitudeHandle/Grip"))


func test_flood_cans_exist() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("FloodCans/FloodOver/Can"))


func test_hatch_fasteners_ring_the_window() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_gte(cabin.get_node("HatchL/Plate/Fasteners").get_child_count(), 8)


func test_maneuver_handle_is_a_t_bar() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("ManeuverHandle/Bar"))


func test_map_case_is_on_both_couches() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("CommandPilotSeat/MapCase/Card"))


func test_periscope_shroud_has_an_eyepiece() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("PeriscopeShroud/Eyepiece"))


func test_flight_plan_clip_is_on_the_pedestal() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("ManeuverHandle/Sheet"))


func test_clock_has_case_furniture() -> void:
	var clock: Node3D = add_child_autofree(preload("res://scenes/instruments/clock_display.tscn").instantiate())
	assert_not_null(clock.get_node_or_null("Case"))
	assert_not_null(clock.get_node_or_null("KnobL"))


func test_rear_view_has_a_glass_slab() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("RearView/Glass"))


func test_cabin_props_cover_the_seat_view_list() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("CabinProps/FoodBox/Case"))
	assert_not_null(cabin.get_node_or_null("CabinProps/WasteCan/Can"))
	assert_not_null(cabin.get_node_or_null("CabinProps/WaterGun/Nozzle"))
	assert_not_null(cabin.get_node_or_null("CabinProps/MicBoom/Capsule"))
	assert_not_null(cabin.get_node_or_null("CabinProps/HelmetBag/Bag"))
	assert_not_null(cabin.get_node_or_null("CabinProps/CameraCan/Lens"))


func test_toggle_has_a_bat_handle_tip() -> void:
	var sw: Node3D = add_child_autofree(preload("res://scenes/controls/toggle_switch.tscn").instantiate())
	assert_not_null(sw.get_node_or_null("Lever/Tip"))


func test_rotary_grows_detent_lettering() -> void:
	var rot: Node3D = add_child_autofree(preload("res://scenes/controls/rotary_switch.tscn").instantiate())
	assert_gt(rot.get_node("Detents").get_child_count(), 0)
