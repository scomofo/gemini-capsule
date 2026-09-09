extends GutTest

const CABIN_SCENE := preload("res://scenes/cabin/cabin_blockout.tscn")

var cabin: CabinBlockout


func before_each() -> void:
	cabin = CABIN_SCENE.instantiate()
	add_child_autofree(cabin)
	await get_tree().process_frame


func test_design_eye_matches_exported_datum() -> void:
	assert_almost_eq(cabin.get_command_pilot_design_eye().x, cabin.command_pilot_x, 0.0001)
	assert_almost_eq(cabin.get_command_pilot_design_eye().y, cabin.design_eye_height, 0.0001)
	assert_almost_eq(cabin.get_command_pilot_design_eye().z, cabin.seat_anchor_z, 0.0001)


func test_seat_anchor_stays_on_cabin_floor() -> void:
	assert_almost_eq(cabin.get_command_pilot_seat_anchor().y, 0.0, 0.0001)


func test_primary_panel_planes_exist() -> void:
	var names: Array[String] = []
	for panel in cabin.get_panel_planes():
		names.append(panel.name)
	assert_has(names, "CentrePanelPlane")
	assert_has(names, "LeftPanelPlane")
	assert_has(names, "RightPanelPlane")


func test_provisional_geometry_has_positive_dimensions() -> void:
	assert_gt(cabin.cabin_width, 0.0)
	assert_gt(cabin.cabin_depth, 0.0)
	assert_gt(cabin.cabin_height, 0.0)
	assert_gt(cabin.centre_panel_width, 0.0)
	assert_gt(cabin.centre_panel_height, 0.0)
