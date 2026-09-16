## Integral sequence-panel legends retain inventory wording and live behavior.
extends GutTest

const SWITCH := preload("res://scenes/controls/telelight_switch.tscn")
const INDICATOR := preload("res://scenes/instruments/telelight_indicator.tscn")


func before_each() -> void:
	Bus.reset()


func _add(scene: PackedScene, properties: Dictionary) -> Node3D:
	var control := scene.instantiate()
	for key in properties:
		control.set(key, properties[key])
	add_child_autofree(control)
	return control


func test_inventory_legends_fit_actual_caps_and_preserve_all_words() -> void:
	var expected := {
		"IndRetroAtt": "IND RETRO ATT", "SepOamsLine": "SEP OAMS LINES",
		"ArmAutoRetro": "ARM AUTO RETRO", "BtryPwr": "BTRY PWR",
	}
	var checked := 0
	for row in CockpitLayout.load_default().rows:
		if not expected.has(row["id"]):
			continue
		assert_eq(row["label"], expected[row["id"]], "uses the established control-inventory legend")
		var indicator: bool = row["type"] == "telelight_indicator"
		var control := _add(INDICATOR if indicator else SWITCH, {"label": row["label"]})
		await get_tree().process_frame
		var legend: Label3D = control.get_node("Mesh/FaceLegend" if indicator else "Cap/FaceLegend")
		assert_eq(legend.text.replace("\n", " "), row["label"], "no invented or abbreviated words")
		var glyph_rect := legend.get_aabb()
		assert_gt(glyph_rect.size.x, 0.0, "checks actual generated glyph bounds")
		assert_gt(glyph_rect.size.y, 0.0)
		assert_lte(glyph_rect.size.x, 0.0241, "glyphs leave a clear horizontal cap border")
		assert_lte(glyph_rect.size.y, 0.0141, "glyphs leave a clear vertical cap border")
		assert_gte(glyph_rect.position.x, -0.0121)
		assert_lte(glyph_rect.end.x, 0.0121)
		assert_gte(glyph_rect.position.y, -0.0071)
		assert_lte(glyph_rect.end.y, 0.0071)
		var line_height := legend.font.get_height(legend.font_size) * legend.pixel_size
		assert_gte(line_height, 0.004, "word stacking keeps type physically legible")
		assert_lte(line_height, 0.0051, "one-word legends do not become oversized")
		assert_eq(legend.outline_size, 0, "no outline enlarges the glyph footprint")
		assert_false(legend.no_depth_test, "letters respect surrounding geometry")
		var labels := control.find_children("*", "Label3D", true, false)
		assert_eq(labels.size(), 1, "one label renders the complete integral legend")
		checked += 1
	assert_eq(checked, 4)


func test_switch_legend_follows_cap_depression_without_changing_command_semantics() -> void:
	var control := _add(SWITCH, {"label": "IND RETRO ATT", "channel": "ctl.test.press",
		"state_channel": "test.cue"})
	var legend: Label3D = control.get_node("Cap/FaceLegend")
	var rest := legend.global_position
	var local_rest := legend.position
	watch_signals(control)
	Bus.set_value("test.cue", 1)
	control.press()
	assert_almost_eq(legend.global_position.z, rest.z - 0.003, 0.000001, "legend travels with the push cap")
	assert_eq(legend.position, local_rest, "lettering remains attached to its face")
	assert_true(Bus.get_value("ctl.test.press"))
	assert_eq(control.state, 1, "pressing does not invent a confirmation")
	assert_signal_emit_count(control, "activated", 1)
	control.press()
	assert_signal_emit_count(control, "activated", 1, "a held cap does not fire twice")
	control.release()
	assert_eq(legend.global_position, rest)
	assert_false(Bus.get_value("ctl.test.press"))


func test_indicator_legend_is_attached_to_its_transformed_mesh() -> void:
	var control := _add(INDICATOR, {"label": "BTRY PWR"})
	var face: MeshInstance3D = control.get_node("Mesh")
	var legend: Label3D = face.get_node("FaceLegend")
	face.transform = Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.01, -0.02, 0.03))
	assert_eq(legend.global_position, face.global_transform * legend.position)
	assert_almost_eq(legend.position.z, face.mesh.get_aabb().end.z + 0.0003, 0.000001,
		"glyphs sit just outside the real lens surface")
	assert_false(control.has_method("press"), "passive indication stays passive")


func test_dark_and_illuminated_legends_keep_contrast_through_cue_and_lamp_test_states() -> void:
	for scene in [SWITCH, INDICATOR]:
		var switch: bool = scene == SWITCH
		var properties := {"label": "ARM AUTO RETRO", "test_channel": "test.lights"}
		properties["state_channel" if switch else "channel"] = "test.cue"
		var control := _add(scene, properties)
		var legend: Label3D = control.get_node("Cap/FaceLegend" if switch else "Mesh/FaceLegend")
		var face: MeshInstance3D = control.get_node("Cap/Mesh" if switch else "Mesh")
		var material: StandardMaterial3D = face.material_override
		for state in [0, 1, 2]:
			Bus.set_value("test.lights", 1)
			Bus.set_value("test.cue", state)
			assert_eq(control.state, state)
			assert_gt(_contrast(legend.modulate, material.albedo_color), 4.5, "glyph contrast against the current lens colour")
			assert_eq(material.emission_energy_multiplier, 0.0 if state == 0 else 3.0,
				"the existing lens emission behavior is preserved")
			assert_eq(legend.modulate, CabinMaterials.lettering_colour() if state == 0 else Color(0.025, 0.025, 0.025))
		Bus.set_value("test.cue", 0)
		for test_state in [0, 2]:
			Bus.set_value("test.lights", test_state)
			assert_eq(control.state, 0, "lamp testing does not change the underlying sequence state")
			assert_gt(_contrast(legend.modulate, material.albedo_color), 4.5)
			assert_eq(material.emission_energy_multiplier, 3.0)
		Bus.set_value("test.lights", 1)
		assert_eq(legend.modulate, CabinMaterials.lettering_colour(), "normal dark appearance returns after testing")


func _contrast(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear()
	var y := b.srgb_to_linear()
	var l1 := x.r * 0.2126 + x.g * 0.7152 + x.b * 0.0722
	var l2 := y.r * 0.2126 + y.g * 0.7152 + y.b * 0.0722
	return (maxf(l1, l2) + 0.05) / (minf(l1, l2) + 0.05)
