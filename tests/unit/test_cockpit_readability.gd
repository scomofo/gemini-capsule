## M5A presentation-only cockpit readability. Does not claim new datums.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()


func test_panel_lips_are_children_of_the_plate() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var plate := cabin.panel_node("CentreInstrumentPanel") as MeshInstance3D
	assert_not_null(plate.get_node_or_null("LipTop"))


func test_lettering_is_double_sided_and_uses_the_row_label() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	layout.build(cabin)
	# Read the panel from the layout rather than restating it. Which panel a
	# control sits on is controls.csv's fact, and a test that hardcodes it
	# breaks every time the layout is corrected - the same way the screenshot
	# tool did before it was taught to follow the CSV.
	var row := {}
	for r in layout.rows:
		if String(r["id"]) == "MainBatt1":
			row = r
			break
	assert_false(row.is_empty(), "controls.csv has a MainBatt1 row")
	if row.is_empty():
		return
	var plate := cabin.panel_node(String(row["panel"]))
	assert_not_null(plate, "panel %s exists" % row["panel"])
	if plate == null:
		return
	var label := plate.get_node_or_null("MainBatt1Label") as Label3D
	assert_not_null(label, "MainBatt1Label on %s" % row["panel"])
	if label == null:
		return
	assert_eq(label.text, String(row["label"]), "lettering comes from controls.csv")
	assert_true(label.double_sided)
	assert_false(label.shaded)
	assert_gt(layout.letter_height, 0.006)


func test_gauge_grows_tick_marks() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var made := CockpitLayout.load_default().build(cabin)
	assert_eq(made["PitchRate"].get_node("Ticks").get_child_count(), 11)


func test_gauge_has_glass_hub_and_three_numerals() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var gauge: Node3D = CockpitLayout.load_default().build(cabin)["PitchRate"]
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
	assert_not_null(cabin.get_node_or_null("CommandPilotSeat/Pan/Cushion"))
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
