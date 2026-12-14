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
	cabin.panel_mesh("RightCircuitBreakerPanel").material_override = dark_plate
	CockpitLayout.load_default().build(cabin)
	var printed: Label3D = cabin.panel_node("LeftInstrumentPanel").get_node("GetClockLabel")
	var fallback: Label3D = cabin.panel_node("RightCircuitBreakerPanel").get_node("MainBatt1Label")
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

func test_side_panel_lettering_does_not_overlap_at_the_sheet_scale() -> void:
	# Sheet 4 at the sheet scale puts the side levers ~24 mm apart and the CB
	# rows ~42 mm apart. Live captions, passive legends and group headings
	# must not overlap one another or sit on a lever head.
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	layout.build(cabin)
	var detail: MeshInstance3D = cabin.get_node("SideEquipment")
	var printed: Dictionary = detail.get_meta("text_rects", {})
	var failures: Array[String] = []
	var checked := 0
	for panel_name in CabinSideEquipment.SIDE_PANELS:
		var panel: Node3D = cabin.panel_node(panel_name)
		var boxes: Array = []
		for item in printed.get(panel_name, []):
			boxes.append([str(item["text"]).replace("\n", " "), item["rect"]])
		var heads: Array = []
		for child in panel.get_children():
			if child is Label3D:
				var label := child as Label3D
				var lines := label.text.split("\n")
				var width := 0.0
				for line in lines:
					width = maxf(width, label.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * label.pixel_size)
				var height := lines.size() * label.font.get_height(label.font_size) * label.pixel_size
				boxes.append([label.text.replace("\n", " "), Rect2(label.position.x - width * 0.5, label.position.y - height, width, height)])
			elif child is ControlBase:
				heads.append([str(child.name), Vector2(child.position.x, child.position.y)])
		var list: Array = CabinSideEquipment.LEFT_PASSIVE if panel_name == "LeftCircuitBreakerPanel" \
			else CabinSideEquipment.RIGHT_PASSIVE if panel_name == "RightCircuitBreakerPanel" else []
		for sw in list:
			heads.append([str(sw[0]), Vector2(sw[1], sw[2])])
		# A tenth of a millimetre of glyph-box contact is not an overlap.
		for i in boxes.size():
			var a: Rect2 = (boxes[i][1] as Rect2).grow(-0.0001)
			checked += 1
			for j in range(i + 1, boxes.size()):
				if a.intersects((boxes[j][1] as Rect2).grow(-0.0001)):
					failures.append("%s: '%s' overlaps '%s'" % [panel_name, boxes[i][0], boxes[j][0]])
			for head in heads:
				var r := CabinOverheadEquipment.NUT_RADIUS
				if a.intersects(Rect2(head[1] - Vector2(r, r), Vector2(r, r) * 2.0)):
					failures.append("%s: '%s' sits on the %s head" % [panel_name, boxes[i][0], head[0]])
	assert_gt(checked, 100, "side-panel lettering is inspected")
	assert_eq(failures, [] as Array[String], "side-panel lettering at the sheet scale")


func _panel_box(panel: Node3D, mesh: MeshInstance3D) -> AABB:
	return (panel.global_transform.affine_inverse() * mesh.global_transform) * mesh.mesh.get_aabb()


func test_clock_cases_clear_the_controls_and_keep_the_readouts_inside() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var made := CockpitLayout.load_default().build(cabin)
	var panel: Node3D = cabin.panel_node("LeftInstrumentPanel")
	for id in ["EventTimer", "GetClock"]:
		var clock: Node3D = made[id]
		var case := _panel_box(panel, clock.get_node("Case"))
		var limits := Rect2(Vector2(case.position.x, case.position.y), Vector2(case.size.x, case.size.y))
		for part: MeshInstance3D in clock.find_children("*", "MeshInstance3D", true, false):
			var box := _panel_box(panel, part)
			var footprint := Rect2(Vector2(box.position.x, box.position.y), Vector2(box.size.x, box.size.y))
			assert_true(limits.grow(0.0001).encloses(footprint), id + "/" + str(part.name))
		var window := _panel_box(panel, clock.get_node("Window"))
		var label: Label3D = clock.get_node("Label")
		for content in [clock.format_seconds(3599999.0, clock.style), clock.blank_text]:
			var size := ThemeDB.fallback_font.get_string_size(content, HORIZONTAL_ALIGNMENT_CENTER,
				-1, label.font_size) * label.pixel_size
			assert_lt(size.x, window.size.x, id + " full width")
			assert_lt(size.y, window.size.y, id + " full height")
	# The projected case encloses every layer, including the glass. Check
	# adjacent solids in both states without forbidding deliberate nesting
	# within one assembly (cap in bezel, window in case, lever in boot).
	var timer := _panel_box(panel, made.EventTimer.get_node("Case"))
	var elapsed := _panel_box(panel, made.GetClock.get_node("Case"))
	assert_lt(_panel_box(panel, made.Descent.get_node("Bezel")).end.x, elapsed.position.x)
	for state in [0, 1]:
		if state:
			made.TimerStop.press()
		made.TimerDir.set_position_index(state)
		for part: MeshInstance3D in made.TimerStop.find_children("*", "MeshInstance3D", true, false):
			assert_lt(_panel_box(panel, part).end.x, timer.position.x, "STOP clears the timer")
		for part: MeshInstance3D in made.TimerDir.find_children("*", "MeshInstance3D", true, false):
			if part.is_visible_in_tree():
				assert_gt(_panel_box(panel, part).position.x, timer.end.x, "UP/DOWN clears the timer")


func test_pedestal_detents_follow_switch_positions() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var made := CockpitLayout.load_default().build(cabin)
	for id in ["CtlPwrOams", "CtlPwrRcsA", "CtlPwrRcsB", "OamsProp", "RcsRingA", "RcsRingB", "ComputerOn"]:
		var sw: Node3D = made[id]
		for i in sw.positions:
			var legend: Label3D = sw.get_node("Detent%d" % i)
			assert_eq(legend.text, sw.labels[i], id)
			assert_eq(signf(legend.position.y), signf(i * 2 - sw.positions + 1), id + " throw")
			assert_eq(legend.outline_size, 0)
	for id in ["PlatformMode", "CompMode", "AttControl"]:
		var knob: Node3D = made[id]
		assert_true(knob.has_node("Knob/Bar"), id)
		for i in knob.positions:
			var legend: Label3D = knob.get_node("Detents/Detent%d" % i)
			assert_eq(legend.text.replace("\n", " "), knob.labels[i], id)
	assert_false(made.DcdcConv.has_node("Detents"), "overhead ink already supplies SEC/OFF/PRI")
	var panel: Node3D = cabin.panel_node("Pedestal")
	var face: Label3D = made.StartComp.get_node("Cap/FaceLegend")
	assert_gt(face.modulate.get_luminance(), 0.8)
	Bus.set_value("guid.comp.running", true)
	assert_lt(face.modulate.get_luminance(), 0.04, "dark ink on a lit START COMP cap")
	var reset := _panel_box(panel, made.PlatformReset.get_node("Bezel"))
	assert_lt(_panel_box(panel, made.PlatformAcc.get_node("Bezel")).end.x, reset.position.x)
	assert_gt(_panel_box(panel, made.PlatformAtt.get_node("Bezel")).position.x, reset.end.x)
	var orb_rate := _print_box(panel, made.PlatformMode.get_node("Detents/Detent3"), Vector3.ZERO)
	assert_gt(reset.position.y - orb_rate.end.y, 0.004, "clearance above ORB RATE")
	var ivititle: Label3D = cabin.panel_node("LeftInstrumentPanel").get_node("IviLabel")
	assert_gt(ivititle.modulate.get_luminance(), 0.8, "light ink on the dark IVI housing")


## Measure parallel print on the face plane. For raised cap legends also
## project the rectangle from each eye so depth cannot hide a collision.
func _print_box(panel: Node3D, label: Label3D, eye: Vector3) -> Rect2:
	var font := label.font if label.font else ThemeDB.fallback_font
	var size := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER,
		-1, label.font_size) * label.pixel_size
	var pos := panel.to_local(label.global_position)
	if eye != Vector3.ZERO:
		var scale_factor := eye.z / (eye.z - pos.z)
		pos = eye + (pos - eye) * scale_factor
		size *= scale_factor
	var offset := Vector2(0.5, 1.0 if label.vertical_alignment == VERTICAL_ALIGNMENT_TOP else 0.5)
	return Rect2(Vector2(pos.x, pos.y) - size * offset, size)


func test_pedestal_and_wing_print_clears_neighbours_and_face_edges() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	CockpitLayout.load_default().build(cabin)
	var failures: Array[String] = []
	for datum in cabin.datum.panels:
		if datum.name not in ["Pedestal", "LeftInstrumentPanel", "RightInstrumentPanel"]:
			continue
		var panel: Node3D = cabin.panel_node(datum.name)
		var centre: Vector3 = cabin.datum.eye_point_cmd
		if datum.name == "RightInstrumentPanel":
			centre.x *= -1
		# 64 mm is a test baseline. VR fit and legibility need hardware.
		var eyes := [Vector3.ZERO]
		for dx in [-0.032, 0.032]:
			eyes.append(panel.to_local(cabin.to_global(centre + Vector3(dx, 0.0, 0.0))))
		for eye: Vector3 in eyes:
			var boxes := {}
			for label: Label3D in panel.find_children("*", "Label3D", true, false):
				if not label.is_visible_in_tree() or label.text.is_empty():
					continue
				# Curved ball artwork is not panel-parallel.
				if label.find_parent("FDAI") or label.find_parent("FdaiPilot"):
					continue
				var box := _print_box(panel, label, eye)
				if eye == Vector3.ZERO:
					for corner in [box.position, box.end, Vector2(box.end.x, box.position.y), Vector2(box.position.x, box.end.y)]:
						if not CabinPanelStructure.contains(datum, corner):
							failures.append("%s: %s outside face" % [datum.name, label.text])
				for other in boxes:
					if box.intersects(boxes[other]):
						failures.append("%s: %s overlaps %s" % [datum.name, label.text, other.text])
				boxes[label] = box
			assert_gt(boxes.size(), 30, datum.name)
	assert_eq(failures, [] as Array[String], "no printed legend collisions")


func test_installed_round_scales_agree_with_the_live_pointers() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var made := CockpitLayout.load_default().build(cabin)
	Bus.set_value("elec.bus.main.volts", 28.0)
	# Expected numeral count, display-unit multiplier, SI input per unit,
	# number of intermediate ticks and units. Preserve the drawn descent
	# points and the existing provisional linear sweeps on the other dials.
	for spec in [["AltitudeFt", 11, 1000, 0.3048, 40, "×1000 FT"],
			["GLoad", 12, 1, 1.0, 11, "G"], ["MainBusVolts", 6, 1, 1.0, 20, "V"],
			["MainBusAmps", 5, 1, 1.0, 16, "A"], ["Descent", 6, 1, 0.3048, 30, ""]]:
		var gauge: Node3D = made[spec[0]]
		var numbers: Node3D = gauge.get_node("Numerals")
		assert_eq(numbers.get_child_count(), spec[1], spec[0])
		assert_eq(gauge.get_node("MinorMarks").multimesh.instance_count, spec[4], spec[0])
		if spec[5] != "":
			assert_eq(gauge.get_node("FaceCaption").text, spec[5])
		for number: Label3D in numbers.get_children():
			Bus.set_value(gauge.channel, float(number.text) * spec[2] * spec[3])
			var angle := atan2(number.position.x, number.position.y)
			assert_almost_eq(-gauge.get_node("Needle").rotation.z, angle, 0.00001, spec[0] + " " + number.text)
