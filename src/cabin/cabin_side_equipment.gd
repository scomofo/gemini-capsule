## Passive side-bank hardware from SEDR 300 Vol. I Fig. 3-5 sheet 4 (S/C 4).
## Bordered circuit groups, end retainers and water-valve topology are sourced.
## Counts, local spacing and handle poses are presentation estimates, not a
## complete circuit inventory or operational state. No amperages are asserted.
## Existing CSV controls and their proxy/untraced identities remain unchanged.
class_name CabinSideEquipment
extends RefCounted

# Water-management panel scale: sheet 4 draws it 0.116 m square
# (tools/measure_sedr_panels.py); the detail was laid out in a 0.216 m frame.
const WATER_SCALE := 0.116 / 0.216
const WATER_TEXT_SCALE := 0.75

## Side switch/circuit breaker panels at the sheet scale (owner decision,
## 2026-09-26). The 2026-09-25 layout fitted sheet 4's side panels to a
## 400 mm span, 0.493 mm per 300 dpi px or 1.51 times the sheet scale
## (0.3263 mm/px) that the overhead uses; the nut glyph and photo S65-18695
## confirm one scale for the whole sheet. Every side-panel position (the CSV
## controls, the passive levers, legends, headings and group rules) is that
## fit re-spaced by SIDE_SCALE about the panel's fit centre, which puts the
## CB rows ~42 mm apart as drawn.
##
## Plate re-fit (2026-09-26): each side panel is ONE plate, the drawn frame
## at the sheet scale (CabinPanelStructure.side_outline()). Sheet 4 draws the
## arming (left) and battery (right) row inside the same frame as the CB
## rows, and S65-18695 shows MAIN and SQUIB BATTERIES on the same face as
## ATT IND and AC POWER, so the separate LeftSwitchPanel / RightSwitchPanel
## plates are gone. Fitting the drawn frame through the lever centres puts
## the frame centre at (2.6, -60.5) mm (left) and (0.9, -61.0) mm (right) in
## the old CB plate frame; every position below moved by that as a rigid
## set. The arming/battery row sits where the sheet draws it, 37.6 mm (left)
## and 41.3 mm (right) below the third CB row, not ~130 mm on a second plate.
const SIDE_SCALE := 0.662
## The arming (left) and battery (right) rows (m), from the sheet.
const LEFT_ARMING_Y := -0.0821
const RIGHT_BATTERY_Y := -0.0853
## Lettering at the sheet's size. Sheet 4 prints the per-lever legends ~2.9
## mm and the group headings ~4.2 mm tall (capitals); the fallback font's
## capitals are ~0.7 of the size given here, so the legends (4 mm, like the
## live captions, CockpitLayout.SIDE_LETTER_HEIGHT) come out ~2.8 mm and the
## headings a little under the drawn size, which the ~24 mm pitch needs.
const LEGEND_HEIGHT := 0.004
const HEADING_HEIGHT := 0.0043
## Legend top below its lever centre, clear of the 7.9 mm nut
## (CabinOverheadEquipment.NUT_RADIUS); heading centre and its rule above.
const LEGEND_DY := 0.0105
const HEADING_DY := 0.0126
const HEADING_RULE_DY := 0.0096
## A legend wraps inside the space to its nearest neighbour in the row, less
## LEGEND_GAP, and never wider than the lever pitch allows.
const LEGEND_MAX_WIDTH := 0.020
const LEGEND_GAP := 0.004
const SIDE_PANELS := ["LeftCircuitBreakerPanel", "RightCircuitBreakerPanel"]

static var _materials: Array[Material] = []
var _surfaces: Array[SurfaceTool] = []
var _xf := Transform3D.IDENTITY
var _passive_caps := 0
var _caption_count := 0
var _panel_name := ""
## Printed text extents per panel (panel-local Rect2), for the lettering gate.
var _text_rects := {}
## Live CSV control positions per panel (m), so passive legends wrap inside
## their live neighbours too.
var _live := {}


static func build(cabin: Node3D) -> void:
	var old := cabin.get_node_or_null("SideEquipment")
	if old != null:
		cabin.remove_child(old)
		old.queue_free()
	var builder := CabinSideEquipment.new()
	builder._build(cabin)


func _build(cabin: Node3D) -> void:
	if _materials.is_empty():
		_materials.append(CabinMaterials.get_material("bezel"))
		var silver := StandardMaterial3D.new()
		silver.albedo_color = Color(0.52, 0.54, 0.51)
		silver.metallic = 0.65
		silver.roughness = 0.55
		_materials.append(silver)
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color(0.035, 0.038, 0.035)
		ink.roughness = 0.95
		_materials.append(ink)
		_materials.append(CabinMaterials.get_material("hatch"))
	for material in _materials:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(material)
		_surfaces.append(surface)
	_live = live_positions()
	for name in SIDE_PANELS:
		var panel: Node3D = cabin.panel_node(name)
		if panel == null:
			continue
		_xf = cabin.global_transform.affine_inverse() * panel.global_transform
		_panel_name = name
		match name:
			"LeftCircuitBreakerPanel":
				_frame(LEFT_FRAME)
				_left_circuits()
				_left_arming_row()
			"RightCircuitBreakerPanel":
				_frame(RIGHT_FRAME)
				_right_circuits()
				_right_battery_row()
	var water: Node3D = cabin.panel_node("WaterManagementPanel")
	if water != null:
		_xf = cabin.global_transform.affine_inverse() * water.global_transform
		_panel_name = "WaterManagementPanel"
		_water()
	var mesh := ArrayMesh.new()
	for surface in _surfaces:
		surface.index()
		surface.commit(mesh)
	var detail := MeshInstance3D.new()
	detail.name = "SideEquipment"
	detail.mesh = mesh
	detail.set_meta("visual_only", true)
	detail.set_meta("status", "source_guided_photo_fit_unpowered_placeholder")
	detail.set_meta("source", "SEDR300_VOL1_FIG3-5_SHEET4_SC4_P3-24")
	detail.set_meta("passive_circuit_caps", _passive_caps)
	detail.set_meta("passive_water_handles", 3 if water != null else 0)
	detail.set_meta("printed_group_captions", _caption_count)
	detail.set_meta("text_rects", _text_rects)
	detail.set_meta("side_scale", SIDE_SCALE)
	cabin.add_child(detail)


## Positions (m) of the live CSV controls on the side panels, by panel.
static func live_positions() -> Dictionary:
	var layout := CockpitLayout.new()
	layout.load_controls(CockpitLayout.CONTROLS_PATH)
	var out := {}
	for r in layout.rows:
		if not SIDE_PANELS.has(r["panel"]):
			continue
		if not out.has(r["panel"]):
			out[r["panel"]] = []
		out[r["panel"]].append(Vector2(float(r["x_mm"]), float(r["y_mm"])) / 1000.0)
	return out


## x of the passive levers in the row at [param y] (m) on [param panel].
static func passive_row_x(panel: String, y: float) -> Array:
	var out := []
	var list: Array = LEFT_PASSIVE if panel == "LeftCircuitBreakerPanel" else RIGHT_PASSIVE if panel == "RightCircuitBreakerPanel" else []
	for sw in list:
		if absf(float(sw[2]) - y) < 0.005:
			out.append(float(sw[1]))
	return out


## Width a legend centred at [param x] may take: the gap to its nearest
## neighbour in the row, less LEGEND_GAP, and no more than [param max_width].
## Neighbouring legends are each held to this, so they cannot meet.
static func legend_width(x: float, neighbours: Array, max_width: float = LEGEND_MAX_WIDTH) -> float:
	var width := max_width
	for other in neighbours:
		var d := absf(float(other) - x)
		if d > 0.001:
			width = minf(width, d - LEGEND_GAP)
	return width


## Left switch/circuit breaker panel as drawn on SEDR 300 sheet 4 (S/C 4):
## three rows of lever switch/breakers at their measured positions at the
## sheet scale (controls.csv, rows at y = 40.8, -1.3 and -44.5 mm, ~24 mm
## pitch, and the arming row at LEFT_ARMING_Y). Live rows are cockpit controls; the drawn switches whose circuits
## are not modelled get passive levers and their printed legends here.
const LEFT_PASSIVE := [
	["COAX CNTL", -0.1349, 0.0408], ["UHF RELAY", -0.0627, 0.0408], ["TONE VOX", -0.0387, 0.0408],
	["ADAPT", -0.0148, 0.0408], ["RE-ENTRY", 0.0091, 0.0408], ["ANT CNTL", 0.0325, 0.0408],
	["HF", 0.0563, 0.0408], ["UHF", 0.0811, 0.0408], ["DIPLEX", 0.1042, 0.0408],
	["ELECT TIMER", -0.1350, -0.0013],
	["ECS IND LTS", 0.0329, -0.0013], ["IND LT TEST", 0.0573, -0.0013],
	["LDG", -0.1106, -0.0445],
]
## Printed group headings: caption, left x, right x, row y (m).
const LEFT_GROUPS := [
	["AUDIO & UHF T/R", -0.1211, -0.0767, 0.0408], ["HF XMTR RCVR", -0.0258, 0.0206, 0.0408],
	["WHIP ANTENNAS", 0.0457, 0.1146, 0.0408],
	["BOOST CUTOFF", -0.0973, -0.0516, -0.0013], ["RETRO", -0.0489, -0.0033, -0.0013],
	["SEQ LIGHTS", 0.0702, 0.1166, -0.0013],
	["ATT IND CNTL", -0.1449, -0.0993, -0.0445], ["BOOST-INSERT", -0.0966, -0.0509, -0.0445],
	["RETRO SEQ", -0.0483, -0.0039, -0.0445], ["LANDING SEQ", 0.0007, 0.0464, -0.0445],
	["SEQ LIGHTS", 0.0530, 0.1106, -0.0445],
]


func _left_circuits() -> void:
	# Row rules between the drawn rows (the 400 mm fit's y = 0.060, -0.015
	# and -0.0795 m and x = +/-0.211 m, re-spaced by SIDE_SCALE and moved
	# with the plate re-fit).
	for y in [0.0647, 0.0151, -0.0276]:
		_line(Vector2(-0.1423, y), Vector2(0.1371, y))
	_groups(LEFT_GROUPS)
	_passive_levers(LEFT_PASSIVE)


func _groups(groups: Array) -> void:
	for g in groups:
		var y: float = float(g[3]) + HEADING_DY
		_text(g[0], Vector2((float(g[1]) + float(g[2])) * 0.5, y), HEADING_HEIGHT)
		_line(Vector2(g[1], float(g[3]) + HEADING_RULE_DY), Vector2(g[2], float(g[3]) + HEADING_RULE_DY))


func _passive_levers(list: Array) -> void:
	for sw in list:
		var x := float(sw[1])
		var y := float(sw[2])
		_lever(Vector2(x, y))
		# Legends print below, where CockpitLayout puts the live captions,
		# wrapped inside the lever pitch.
		var neighbours := passive_row_x(_panel_name, y)
		for p: Vector2 in _live.get(_panel_name, []):
			if absf(p.y - y) < 0.005:
				neighbours.append(p.x)
		_legend(sw[0], Vector2(x, y - LEGEND_DY), legend_width(x, neighbours))


## A drawn lever switch/breaker whose circuit is not modelled: the shared
## head (CabinOverheadEquipment's nut, dark field and lever, as on the live
## switch_breaker) with the lever thrown up (closed). No collision, no binding.
func _lever(pos: Vector2) -> void:
	_passive_caps += 1
	var up := Basis(Vector3.RIGHT, -deg_to_rad(CabinOverheadEquipment.LEVER_THROW_DEG))
	_mesh(CabinOverheadEquipment.nut_mesh(), Transform3D(Basis.IDENTITY, Vector3(pos.x, pos.y, CabinOverheadEquipment.NUT_Z)), 1)
	_mesh(CabinOverheadEquipment.field_mesh(), Transform3D(Basis.IDENTITY, Vector3(pos.x, pos.y, CabinOverheadEquipment.FIELD_Z)), 0)
	_mesh(CabinOverheadEquipment.lever_mesh(), Transform3D(up, Vector3(pos.x, pos.y, CabinOverheadEquipment.LEVER_PIVOT_Z)), 1)


## Right switch/circuit breaker panel as drawn on SEDR 300 sheet 4 (S/C 4),
## the same way as the left: rows at y = 40.5, -2.5 and -44.0 mm and the
## batteries at RIGHT_BATTERY_Y. ACME INV,
## AC POWER, ATT IND and BUSS TIE are live controls; the rest of the drawn
## switches are passive levers with their legends.
const RIGHT_PASSIVE := [
	["BOOST INST", -0.1090, 0.0405], ["RETRO INST", -0.0870, 0.0405],
	["LDG & REC INST", -0.0643, 0.0405], ["BIO MED INST", -0.0405, 0.0405],
	["DCS PWR", -0.0168, 0.0405], ["REG", 0.0074, 0.0405], ["HTR", 0.0296, 0.0405],
	["SCAN HTR", 0.0543, 0.0405], ["COOLANT INT", 0.0815, 0.0405], ["EXP PWR", 0.1065, 0.0405],
	["EXP CNTL", 0.1315, 0.0405], ["RADAR PWR", -0.1332, -0.0025], ["A", -0.0881, -0.0025],
	["B", -0.0652, -0.0025], ["PWR", -0.0421, -0.0025], ["CNTL", -0.0176, -0.0025],
	["CNTL 1", 0.0038, -0.0025], ["CNTL 2", 0.0278, -0.0025], ["FC PANEL", 0.0522, -0.0025],
	["ON / OFF", 0.0980, -0.0025], ["EXT / RET", 0.1273, -0.0025], ["1", -0.0517, -0.0440],
	["2", -0.0274, -0.0440], ["ON / OFF", 0.0045, -0.0440], ["E-S SENSOR", 0.1281, -0.0440],
]
const RIGHT_GROUPS := [
	["FC O2 & H2", -0.0049, 0.0415, 0.0405], ["RCS HTRS", -0.1002, -0.0532, -0.0025],
	["TAPE RCDR", -0.0545, -0.0055, -0.0025], ["FUEL CELL", -0.0082, 0.0401, -0.0025],
	["SPT-MAG BOOM", 0.0852, 0.1394, -0.0025], ["BIO MED RCDR", -0.0638, -0.0155, -0.0440],
	["RCS HTR", -0.0075, 0.0163, -0.0440], ["BUSS TIE", 0.0157, 0.0627, -0.0440],
]


func _right_circuits() -> void:
	# Row rules and the divider before the COOLANT / EXP / SPT-MAG block
	# (the fit's y = 0.058, -0.017, -0.080 and x = 0.104 m, re-spaced and
	# moved with the plate re-fit).
	for y in [0.0639, 0.0143, -0.0275]:
		_line(Vector2(-0.1406, y), Vector2(0.1388, y))
	_line(Vector2(0.0679, 0.0639), Vector2(0.0679, -0.0275))
	_groups(RIGHT_GROUPS)
	_passive_levers(RIGHT_PASSIVE)


## The drawn arming row: a rule closes the third CB row's box above it, the
## drawn dividers part BOOST-INSERT | RETRO PWR, JETT | LANDING | RETRO
## ROCKET SQUIBS, and the group legends print on one line under the live
## captions, inside the drawn frame's bottom edge.
const LEFT_ARMING_RULE_Y := -0.0710
const LEFT_ARMING_DIVIDERS := [-0.1019, -0.0231, 0.0159]
const LEFT_ARMING_LEGEND_Y := -0.1079
const LEFT_ARMING_LEGENDS := [["BOOST-INSERT", -0.1211], ["RETRO", -0.0628], ["LANDING", -0.0033],
	["RETRO ROCKET SQUIBS", 0.0821]]


func _left_arming_row() -> void:
	_line(Vector2(-0.1423, LEFT_ARMING_RULE_Y), Vector2(0.1371, LEFT_ARMING_RULE_Y))
	for x in LEFT_ARMING_DIVIDERS:
		_line(Vector2(x, LEFT_ARMING_RULE_Y), Vector2(x, -0.1060))
	for legend in LEFT_ARMING_LEGENDS:
		_text(legend[0], Vector2(legend[1], LEFT_ARMING_LEGEND_Y), 0.0041)


## The drawn battery row: MAIN BATTERIES and SQUIB BATTERIES head their
## groups above the toggles, as drawn, under a rule that closes the third
## CB row's box; a divider parts the two groups.
const RIGHT_BATTERY_RULE_Y := -0.0670
const RIGHT_BATTERY_GROUPS := [
	["MAIN BATTERIES", -0.1425, -0.0400, RIGHT_BATTERY_Y], ["SQUIB BATTERIES", -0.0275, 0.0550, RIGHT_BATTERY_Y],
]


func _right_battery_row() -> void:
	_line(Vector2(-0.1406, RIGHT_BATTERY_RULE_Y), Vector2(0.0600, RIGHT_BATTERY_RULE_Y))
	_line(Vector2(-0.0347, RIGHT_BATTERY_RULE_Y), Vector2(-0.0347, -0.1060))
	_groups(RIGHT_BATTERY_GROUPS)


## Frame hardware as drawn on sheet 4, in plate metres (the drawing
## resampled onto the plate through the lever-centre fit): the end rails
## with their latch straps, the fasteners along the top edge, on the rails
## and in the bottom corners.
##   rails: [x, top y, bottom y, [strap y ...], [screw y ...]]
##   screws: [Vector2 ...] on the flange
const LEFT_FRAME := {
	"rails": [
		[-0.1575, 0.0660, -0.0600, [0.0490, 0.0050, -0.0425], [0.0310, -0.0260]],
		[0.1545, 0.0560, -0.0590, [0.0480, 0.0030, -0.0450], [0.0155, -0.0195]],
	],
	"screws": [Vector2(-0.1540, 0.1000), Vector2(-0.1130, 0.0975), Vector2(-0.0375, 0.0920),
		Vector2(0.0385, 0.0860), Vector2(0.1150, 0.0805), Vector2(0.1435, 0.0775),
		Vector2(-0.1540, -0.1000), Vector2(0.1540, -0.1000)],
}
const RIGHT_FRAME := {
	"rails": [
		# The right panel's rails run the full depth; their lower ends carry
		# the bottom fasteners.
		[-0.1515, 0.0720, -0.1000, [0.0475, 0.0050, -0.0425, -0.0850], [0.0190, -0.0160, -0.0960]],
		[0.1510, 0.0800, -0.0990, [0.0500, 0.0050, -0.0430], [0.0290, -0.0300, -0.0950]],
	],
	"screws": [Vector2(-0.1425, 0.0775), Vector2(-0.1150, 0.0810), Vector2(-0.0355, 0.0865),
		Vector2(0.0410, 0.0920), Vector2(0.1185, 0.0990), Vector2(0.1435, 0.1000)],
}


func _frame(frame: Dictionary) -> void:
	for rail in frame["rails"]:
		var x := float(rail[0])
		var top := float(rail[1])
		var bottom := float(rail[2])
		_box(Vector3(x, (top + bottom) * 0.5, 0.0045), Vector3(0.006, top - bottom, 0.009), 1)
		for y in rail[3]:
			_box(Vector3(x, float(y), 0.0105), Vector3(0.014, 0.006, 0.004), 1)
		for y in rail[4]:
			_screw(Vector2(x, float(y)), 0.0098)
	for at: Vector2 in frame["screws"]:
		_screw(at, 0.002)


func _water() -> void:
	# Sheet 4 shows two upper valve handles and one lower waste-valve handle.
	# Lever angles are parked display poses, not a simulated flow/state claim.
	# Laid out in a 0.216 m frame and scaled by WATER_SCALE onto the sheet's
	# 0.116 m panel (tools/measure_sedr_panels.py). Knobs keep their size, the
	# levers take the drawn ~33 mm length, and lettering is held legible.
	var k := WATER_SCALE
	# The border line keeps a few millimetres inside the face edge.
	var h := 0.100 * k
	_rect(Vector2(-h, -h), Vector2(h, h))
	_line(Vector2(0, 0.010 * k), Vector2(0, h))
	_line(Vector2(-h, 0.010 * k), Vector2(h, 0.010 * k))
	_text("CNDSAT VALVE", Vector2(-0.055, 0.095) * k, 0.0043 * WATER_TEXT_SCALE)
	_text("H2O TANK VALVE", Vector2(0.055, 0.095) * k, 0.0043 * WATER_TEXT_SCALE)
	_text("WASTE VALVE", Vector2(0, -0.006) * k, 0.0050 * WATER_TEXT_SCALE)
	for item in [[Vector2(-0.055, 0.052), 0.0], [Vector2(0.055, 0.052), PI * 0.5], [Vector2(0, -0.052), PI * 0.25]]:
		var p: Vector2 = item[0] * k
		_cylinder(Vector3(p.x, p.y, 0.009), 0.014, 0.011, 1, 16)
		_cylinder(Vector3(p.x, p.y, 0.015), 0.011, 0.002, 0, 16)
		var basis := Basis(Vector3.BACK, float(item[1]))
		_box(Vector3(p.x, p.y, 0.024), Vector3(0.010, 0.033, 0.013), 0, basis)
		_screw(p, 0.032)
	_text("NORMAL", Vector2(-0.055, 0.078) * k, 0.0038 * WATER_TEXT_SCALE)
	# TANK and NORM sit in the ~14 mm between the upper knobs and the edge.
	_text("TANK", Vector2(-0.0505, 0.052 * k), 0.0025)
	_text("TANK DUMP", Vector2(-0.055, 0.022) * k, 0.0038 * WATER_TEXT_SCALE)
	_text("DUMP", Vector2(0.054, 0.078) * k, 0.0038 * WATER_TEXT_SCALE)
	_text("NORM", Vector2(0.0505, 0.052 * k), 0.0025)
	_text("PRESS OFF", Vector2(0.054, 0.022) * k, 0.0038 * WATER_TEXT_SCALE)
	_text("FLUSH", Vector2(0, -0.090) * k, 0.0040 * WATER_TEXT_SCALE)
	_text("NORM", Vector2(0.031, -0.032) * k, 0.0035 * WATER_TEXT_SCALE)
	for x in [-0.093, 0.093]:
		for y in [-0.096, 0.080]:
			_screw(Vector2(x, y) * k, 0.003)


## A per-lever legend, top-aligned at [param pos] and wrapped to [param width].
func _legend(text: String, pos: Vector2, width: float) -> void:
	var size := maxi(1, roundi(LEGEND_HEIGHT / 0.0001))
	var wrapped := CockpitLayout._wrap_caption(text, width / 0.0001, ThemeDB.fallback_font, size)
	_text(wrapped, pos, LEGEND_HEIGHT, VERTICAL_ALIGNMENT_TOP)


func _text(text: String, pos: Vector2, height: float, valign := VERTICAL_ALIGNMENT_CENTER) -> void:
	_caption_count += 1
	var glyphs := TextMesh.new()
	glyphs.font = ThemeDB.fallback_font
	# TextMesh clamps pixel_size at 0.0001 m, so heights below 6.4 mm at
	# font size 64 all rendered at that clamp. Reach them through font size.
	glyphs.pixel_size = 0.0001
	glyphs.font_size = maxi(1, roundi(height / 0.0001))
	glyphs.curve_step = 8.0
	glyphs.depth = 0.0
	glyphs.text = text
	glyphs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyphs.vertical_alignment = valign
	var faces := glyphs.get_faces()
	if not faces.is_empty():
		var rect := Rect2(Vector2(faces[0].x, faces[0].y), Vector2.ZERO)
		for f in faces:
			rect = rect.expand(Vector2(f.x, f.y))
		rect.position += pos
		if not _text_rects.has(_panel_name):
			_text_rects[_panel_name] = []
		_text_rects[_panel_name].append({"text": text, "rect": rect})
	for i in range(0, faces.size(), 3):
		_triangle(2, faces[i] + Vector3(pos.x, pos.y, 0.0015),
			faces[i + 1] + Vector3(pos.x, pos.y, 0.0015), faces[i + 2] + Vector3(pos.x, pos.y, 0.0015))


func _triangle(material: int, a: Vector3, b: Vector3, c: Vector3) -> void:
	var va := _xf * a
	var vb := _xf * b
	var vc := _xf * c
	var surface := _surfaces[material]
	surface.set_normal((vc - va).cross(vb - va).normalized())
	for p in [va, vb, vc]:
		surface.set_uv(Vector2(p.x, p.y))
		surface.add_vertex(p)


func _quad(material: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangle(material, a, b, c)
	_triangle(material, a, c, d)


func _box(pos: Vector3, size: Vector3, material: int, basis := Basis.IDENTITY) -> void:
	var box := BoxMesh.new()
	box.size = size
	var faces := box.get_faces()
	for i in range(0, faces.size(), 3):
		_triangle(material, basis * faces[i] + pos, basis * faces[i + 1] + pos, basis * faces[i + 2] + pos)


func _cylinder(pos: Vector3, radius: float, depth: float, material: int, segments: int) -> void:
	for i in segments:
		var a := Vector2(cos(float(i) * TAU / segments), sin(float(i) * TAU / segments)) * radius
		var b := Vector2(cos(float(i + 1) * TAU / segments), sin(float(i + 1) * TAU / segments)) * radius
		var va := pos + Vector3(a.x, a.y, depth * 0.5)
		var vb := pos + Vector3(b.x, b.y, depth * 0.5)
		_triangle(material, pos + Vector3(0, 0, depth * 0.5), vb, va)
		_quad(material, va, vb, vb - Vector3(0, 0, depth), va - Vector3(0, 0, depth))


## Bake a shared mesh's triangles into this bank's `material` surface.
func _mesh(mesh: Mesh, xf: Transform3D, material: int) -> void:
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		_triangle(material, xf * faces[i], xf * faces[i + 1], xf * faces[i + 2])


func _line(a: Vector2, b: Vector2, width: float = 0.0007, z: float = 0.0013) -> void:
	var across := Vector2(-(b - a).y, (b - a).x).normalized() * width * 0.5
	_quad(2, Vector3(a.x - across.x, a.y - across.y, z), Vector3(a.x + across.x, a.y + across.y, z),
		Vector3(b.x + across.x, b.y + across.y, z), Vector3(b.x - across.x, b.y - across.y, z))


func _rect(lo: Vector2, hi: Vector2) -> void:
	_line(lo, Vector2(lo.x, hi.y))
	_line(Vector2(lo.x, hi.y), hi)
	_line(hi, Vector2(hi.x, lo.y))
	_line(Vector2(hi.x, lo.y), lo)


func _screw(pos: Vector2, z: float) -> void:
	_cylinder(Vector3(pos.x, pos.y, z), 0.0027, 0.0015, 1, 8)
	_line(pos - Vector2(0.0019, 0), pos + Vector2(0.0019, 0), 0.00055, z + 0.0009)
