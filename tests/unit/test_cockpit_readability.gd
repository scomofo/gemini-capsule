## M5A presentation-only cockpit readability. Does not claim new datums.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()


func test_panel_lips_are_children_of_the_plate() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var plate := cabin.panel_node("CentreInstrumentPanel") as MeshInstance3D
	assert_not_null(plate)
	assert_not_null(plate.get_node_or_null("LipTop"))
	assert_not_null(plate.get_node_or_null("LipBottom"))
	assert_not_null(plate.get_node_or_null("LipLeft"))
	assert_not_null(plate.get_node_or_null("LipRight"))
	assert_true((plate.get_node("LipTop") as MeshInstance3D).material_override == CabinMaterials.get_material("bezel"))


func test_lettering_is_double_sided_and_uses_the_row_label() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	layout.build(cabin)
	var plate := cabin.panel_node("RightSwitchPanel")
	var label := plate.get_node_or_null("MainBatt1Label") as Label3D
	assert_not_null(label)
	assert_ne(label.text, "")
	assert_true(label.double_sided)
	assert_false(label.shaded)
	assert_gt(layout.letter_height, 0.006)


func test_gauge_grows_tick_marks() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	var made := layout.build(cabin)
	var gauge: Node3D = made["PitchRate"]
	assert_not_null(gauge.get_node_or_null("ScaleMarks"))
	assert_eq(gauge.get_node("ScaleMarks").multimesh.instance_count, 11)


func test_gauge_has_glass_hub_and_three_numerals() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	var made := layout.build(cabin)
	var gauge: Node3D = made["PitchRate"]
	assert_not_null(gauge.get_node_or_null("Glass"))
	assert_not_null(gauge.get_node_or_null("Hub"))
	assert_not_null(gauge.get_node_or_null("Numerals"))
	assert_eq(gauge.get_node("Numerals").get_child_count(), 3)
	var glass_mat := (gauge.get_node("Glass") as MeshInstance3D).material_override
	assert_true(glass_mat == CabinMaterials.get_material("instrument_glass"))


func test_fdai_has_case_furniture() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	var made := layout.build(cabin)
	var fdai: Node3D = made["FDAI"]
	assert_not_null(fdai.get_node_or_null("MaskRing"))
	assert_not_null(fdai.get_node_or_null("Aircraft/Wings"))
	assert_not_null(fdai.get_node_or_null("Glass"))


func test_window_uses_the_dielectric_shader() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var glass := cabin.get_node("HatchL/Plate/Window") as MeshInstance3D
	var mat := glass.material_override
	assert_true(mat is ShaderMaterial, "window is the dielectric shader, not a tinted quad")
	assert_almost_eq(float((mat as ShaderMaterial).get_shader_parameter("ior")), 1.52, 1e-6)


func test_hatch_window_has_a_frame() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var plate := cabin.get_node("HatchL/Plate")
	assert_not_null(plate.get_node_or_null("WinFrameFwd"))
	assert_not_null(plate.get_node_or_null("WinFrameAft"))
	assert_not_null(plate.get_node_or_null("WinFrameOut"))
	assert_not_null(plate.get_node_or_null("WinFrameIn"))


func test_seat_cushion_is_a_child_of_the_pan() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var cush := cabin.get_node("CommandPilotSeat/Pan/Cushion") as MeshInstance3D
	assert_not_null(cush)
	assert_true(cush.material_override == CabinMaterials.get_material("seat_covering"))
	assert_false(cabin.get_node("CommandPilotSeat/DesignEyePoint").visible)


func test_seat_webbing_is_on_both_couches() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var web_mat := CabinMaterials.get_material("webbing")
	var buckle_mat := CabinMaterials.get_material("buckle")
	for seat_name in ["CommandPilotSeat", "PilotSeat"]:
		var web := cabin.get_node(seat_name + "/Webbing")
		assert_not_null(web, seat_name)
		for strap in ["LapBelt", "ShoulderL", "ShoulderR", "ChestStrap", "LegL", "LegR", "StirrupL", "StirrupR"]:
			var mi := web.get_node_or_null(strap) as MeshInstance3D
			assert_not_null(mi, "%s/%s" % [seat_name, strap])
			assert_true(mi.material_override == web_mat, "%s/%s webbing role" % [seat_name, strap])
		var buckle := web.get_node("Buckle") as MeshInstance3D
		assert_true(buckle.material_override == buckle_mat, seat_name + " buckle")


func test_seat_furniture_and_hoses() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var hose_mat := CabinMaterials.get_material("hose")
	var cable_mat := CabinMaterials.get_material("cable")
	for seat_name in ["CommandPilotSeat", "PilotSeat"]:
		assert_not_null(cabin.get_node_or_null(seat_name + "/Headrest"))
		assert_not_null(cabin.get_node_or_null(seat_name + "/ArmrestOut"))
		assert_not_null(cabin.get_node_or_null(seat_name + "/ArmrestIn"))
		assert_not_null(cabin.get_node_or_null(seat_name + "/ArmRestraint"))
		var o2 := cabin.get_node(seat_name + "/Hoses/O2Hose")
		var comm := cabin.get_node(seat_name + "/Hoses/CommLine")
		assert_gt(o2.get_child_count(), 2)
		assert_gt(comm.get_child_count(), 2)
		assert_true((o2.get_child(0) as MeshInstance3D).material_override == hose_mat)
		assert_true((comm.get_child(0) as MeshInstance3D).material_override == cable_mat)


func test_centerline_stowage_has_webbing() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var bin := cabin.get_node("CenterlineStowage")
	assert_not_null(bin.get_node_or_null("Bay"))
	assert_not_null(bin.get_node_or_null("StrapFwd"))
	assert_not_null(bin.get_node_or_null("StrapAft"))
	assert_true((bin.get_node("StrapFwd") as MeshInstance3D).material_override == CabinMaterials.get_material("webbing"))


func test_attitude_handle_has_a_grip() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	for seat_name in ["CommandPilotSeat", "PilotSeat"]:
		var h := cabin.get_node(seat_name + "/AttitudeHandle")
		assert_not_null(h.get_node_or_null("Base"))
		assert_not_null(h.get_node_or_null("Shaft"))
		assert_not_null(h.get_node_or_null("Grip"))
		assert_not_null(h.get_node_or_null("Trigger"))


func test_flood_cans_exist() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("FloodCans/FloodL/Can"))
	assert_not_null(cabin.get_node_or_null("FloodCans/FloodR/Can"))
	assert_not_null(cabin.get_node_or_null("FloodCans/FloodOver/Can"))
	assert_true((cabin.get_node("FloodCans/FloodL/Can") as MeshInstance3D).material_override == CabinMaterials.get_material("bezel"))


func test_hatch_fasteners_ring_the_window() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var fast := cabin.get_node("HatchL/Plate/Fasteners")
	assert_gte(fast.get_child_count(), 8)
	assert_true((fast.get_child(0) as MeshInstance3D).material_override == CabinMaterials.get_material("bezel"))


func test_maneuver_handle_is_a_t_bar() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var h := cabin.get_node("ManeuverHandle")
	assert_not_null(h.get_node_or_null("Pedestal"))
	assert_not_null(h.get_node_or_null("Shaft"))
	assert_not_null(h.get_node_or_null("Bar"))
	assert_not_null(h.get_node_or_null("KnobL"))
	assert_not_null(h.get_node_or_null("KnobR"))


func test_map_case_is_on_both_couches() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	for seat_name in ["CommandPilotSeat", "PilotSeat"]:
		var case := cabin.get_node(seat_name + "/MapCase")
		assert_not_null(case.get_node_or_null("Box"))
		assert_not_null(case.get_node_or_null("Lid"))
		assert_not_null(case.get_node_or_null("Card"))


func test_periscope_shroud_has_an_eyepiece() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var p := cabin.get_node("PeriscopeShroud")
	assert_not_null(p.get_node_or_null("Tube"))
	assert_not_null(p.get_node_or_null("Hood"))
	assert_not_null(p.get_node_or_null("Eyepiece"))
	assert_not_null(p.get_node_or_null("Lens"))
	assert_true((p.get_node("Lens") as MeshInstance3D).material_override == CabinMaterials.get_material("instrument_glass"))


func test_flight_plan_clip_is_on_the_pedestal() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var h := cabin.get_node("ManeuverHandle")
	assert_not_null(h.get_node_or_null("Clip"))
	assert_not_null(h.get_node_or_null("Sheet"))
	assert_true((h.get_node("Sheet") as MeshInstance3D).material_override == CabinMaterials.get_material("webbing"))


func test_clock_has_case_furniture() -> void:
	var clock: Node3D = add_child_autofree(preload("res://scenes/instruments/clock_display.tscn").instantiate())
	assert_not_null(clock.get_node_or_null("Bezel"))
	assert_not_null(clock.get_node_or_null("Case"))
	assert_not_null(clock.get_node_or_null("Glass"))
	assert_not_null(clock.get_node_or_null("KnobL"))
	assert_not_null(clock.get_node_or_null("KnobR"))
	assert_true((clock.get_node("Glass") as MeshInstance3D).material_override == CabinMaterials.get_material("instrument_glass"))


func test_rear_view_has_a_glass_slab() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var m := cabin.get_node("RearView")
	assert_not_null(m.get_node_or_null("Frame"))
	assert_not_null(m.get_node_or_null("Glass"))
	assert_not_null(m.get_node_or_null("Bracket"))
	assert_true((m.get_node("Glass") as MeshInstance3D).material_override == CabinMaterials.get_material("instrument_glass"))


func test_toggle_has_a_bat_handle_tip() -> void:
	var sw: Node3D = add_child_autofree(preload("res://scenes/controls/toggle_switch.tscn").instantiate())
	assert_not_null(sw.get_node_or_null("Lever/Tip"))
	assert_not_null(sw.get_node_or_null("Flange"))


func test_rotary_grows_detent_lettering() -> void:
	var rot: Node3D = add_child_autofree(preload("res://scenes/controls/rotary_switch.tscn").instantiate())
	assert_not_null(rot.get_node_or_null("Detents"))
	assert_gt(rot.get_node("Detents").get_child_count(), 0)
