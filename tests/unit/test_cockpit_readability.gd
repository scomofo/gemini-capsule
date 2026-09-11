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


func test_window_uses_the_dielectric_shader() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var glass := cabin.get_node("HatchL/Plate/Window") as MeshInstance3D
	var mat := glass.material_override
	assert_true(mat is ShaderMaterial, "window is the dielectric shader, not a tinted quad")
	assert_almost_eq(float((mat as ShaderMaterial).get_shader_parameter("ior")), 1.52, 1e-6)


func test_toggle_has_a_bat_handle_tip() -> void:
	var sw: Node3D = add_child_autofree(preload("res://scenes/controls/toggle_switch.tscn").instantiate())
	assert_not_null(sw.get_node_or_null("Lever/Tip"))
	assert_not_null(sw.get_node_or_null("Flange"))
