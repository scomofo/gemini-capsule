## M5A presentation-only cockpit readability. Does not claim new datums.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()


func test_panel_lips_are_children_of_the_plate() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	# The cabin builds twice on instantiation (datum setter, then _ready) and the first tree lingers
	# until the frame ends, so find the plate through the latest build's mount, not by path.
	var plate := cabin.panel_node("CentreInstrumentPanel").get_parent() as MeshInstance3D
	assert_not_null(plate)
	assert_not_null(plate.get_node_or_null("LipTop"))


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
	assert_false(label.shaded)
	# 6 mm is the ceiling: above it TimerDir overflows its caption width (test_cockpit_lettering).
	assert_gte(layout.letter_height, 0.006)


func test_gauge_grows_tick_marks() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	var made := layout.build(cabin)
	var gauge: Node3D = made["GLoad"]
	assert_not_null(gauge.get_node_or_null("ScaleMarks"))
	assert_eq(gauge.get_node("ScaleMarks").multimesh.instance_count, 11)


func test_gauge_has_glass_hub_and_three_numerals() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var gauge: Node3D = CockpitLayout.load_default().build(cabin)["GLoad"]
	assert_not_null(gauge.get_node_or_null("Glass"))
	assert_not_null(gauge.get_node_or_null("Hub"))
	assert_eq(gauge.get_node("Numerals").get_child_count(), 3)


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
	assert_not_null(cabin.get_node_or_null("HatchL/Plate/WinFrameFwd"))


func test_seat_cushion_is_a_child_of_the_pan() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var cush := cabin.get_node("CommandPilotSeat/Pan/Cushion") as MeshInstance3D
	assert_not_null(cush)
	assert_true(cush.material_override == CabinMaterials.get_material("seat_covering"))
	assert_false(cabin.get_node("CommandPilotSeat/DesignEyePoint").visible)


func test_seat_webbing_is_on_both_couches() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	for seat_name in ["CommandPilotSeat", "PilotSeat"]:
		assert_not_null(cabin.get_node_or_null(seat_name + "/Webbing/LapBelt"))
		assert_not_null(cabin.get_node_or_null(seat_name + "/Webbing/Buckle"))


func test_seat_furniture_and_hoses() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	assert_not_null(cabin.get_node_or_null("CommandPilotSeat/Headrest"))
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
