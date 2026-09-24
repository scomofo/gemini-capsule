## Readability contracts use the rendered font metrics, not character counts.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const PRESENTATION := preload("res://src/presentation/cabin_presentation.gd")


func before_each() -> void:
	Bus.reset()


func test_captions_preserve_words_and_fit_their_allocated_width() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	layout.build(cabin)
	var checked := 0
	for row in layout.rows:
		var label: Label3D = cabin.panel_node(row["panel"]).get_node_or_null(row["id"] + "Label")
		if label == null:
			continue
		assert_eq(label.text.replace("\n", " "), row["label"], "full source legend retained: " + row["id"])
		var max_width := float(label.get_meta("caption_width_m"))
		for line in label.text.split("\n"):
			var width := label.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * label.pixel_size
			assert_lte(width, max_width + 0.0001, row["id"] + ": measured glyph width")
		assert_eq(label.outline_size, 0, "panel letters do not acquire a blurred heavy outline")
		checked += 1
	assert_gt(checked, 50, "check the shipped inventory")


func test_instrument_power_preserves_panel_ink_contrast() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var light_plate := StandardMaterial3D.new()
	light_plate.albedo_color = Color(0.6, 0.6, 0.6)
	var dark_plate := StandardMaterial3D.new()
	dark_plate.albedo_color = Color(0.06, 0.06, 0.06)
	cabin.panel_mesh("LeftInstrumentPanel").material_override = light_plate
	cabin.panel_mesh("RightSwitchPanel").material_override = dark_plate
	CockpitLayout.load_default().build(cabin)
	var printed: Label3D = cabin.panel_node("LeftInstrumentPanel").get_node("GetClockLabel")
	var fallback: Label3D = cabin.panel_node("RightSwitchPanel").get_node("MainBatt1Label")
	assert_lt(printed.modulate.get_luminance(), 0.04)
	assert_gt(fallback.modulate.get_luminance(), 0.8)
	var initial := printed.modulate
	var presentation := PRESENTATION.new()
	presentation._cabin = cabin
	presentation._labels = [printed, fallback]
	for power in [true, false, true]:
		presentation._on_backlight(power)
		assert_eq(printed.modulate, initial, "panel floods affect illumination without replacing dark ink")
		assert_gt(fallback.modulate.get_luminance(), 0.8, "dark fallback plate keeps light ink")
		assert_eq(Bus.get_value("present.backlight"), power)
	presentation.free()


func test_manual_retro_legend_is_on_its_cap_as_drawn() -> void:
	# SEDR 300 Fig. 3-5 sheet 3 prints MAN FIRE RETRO inside the round button.
	# At the sourced ~26 mm telelight pitch a caption below the bezel would
	# cover the JETT RETRO cap, so the legend sits on the cap instead.
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	CockpitLayout.load_default().build(cabin)
	await get_tree().process_frame
	var panel: Node3D = cabin.panel_node("CentreInstrumentPanel")
	assert_null(panel.get_node_or_null("ManFireRetroLabel"), "no panel caption below the button")
	var legend := panel.get_node_or_null("ManFireRetro/Cap/FaceLegend") as Label3D
	assert_not_null(legend, "legend printed on the cap")
	if legend:
		assert_eq(legend.text, "MAN\nFIRE\nRETRO")
	var cap: MeshInstance3D = panel.get_node("JettRetro/Cap/Mesh")
	var next_cap_top := panel.to_local(cap.to_global(cap.mesh.get_aabb().end)).y
	var bezel: MeshInstance3D = panel.get_node("ManFireRetro/Bezel")
	var bezel_bottom := panel.to_local(bezel.to_global(bezel.mesh.get_aabb().position)).y
	assert_gt(bezel_bottom - next_cap_top, 0.002, "button clears the JETT RETRO cap")