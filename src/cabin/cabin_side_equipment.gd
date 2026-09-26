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
## controls, the passive levers, legends, headings, group rules and end
## rails) is that fit re-spaced by SIDE_SCALE about the panel's fit centre:
## x about the plate centre line, and on the CB plates y about the third CB
## row (y = CB_FIT_Y, the fit's datum), which puts the CB rows ~42 mm apart
## as drawn. The switch-panel rows keep their y: the separate LeftSwitchPanel
## and RightSwitchPanel plates keep their datum gap until the plates, still
## the estimated 0.48 m, are re-fitted to the drawn outline.
const SIDE_SCALE := 0.662
const CB_FIT_Y := -0.105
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
const SIDE_PANELS := ["LeftCircuitBreakerPanel", "RightCircuitBreakerPanel", "LeftSwitchPanel", "RightSwitchPanel"]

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
		var is_upper: bool = "CircuitBreaker" in name
		_retainers(0.30 if is_upper else 0.16, is_upper)
		match name:
			"LeftCircuitBreakerPanel": _left_circuits()
			"RightCircuitBreakerPanel": _right_circuits()
			"LeftSwitchPanel": _left_live_strip()
			"RightSwitchPanel": _right_live_strip()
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
## sheet scale (controls.csv, rows at y = -19.7, -61.8 and -105 mm, ~24 mm
## pitch). Live rows are cockpit controls; the drawn switches whose circuits
## are not modelled get passive levers and their printed legends here.
const LEFT_PASSIVE := [
	["COAX CNTL", -0.1323, -0.0197], ["UHF RELAY", -0.0601, -0.0197], ["TONE VOX", -0.0361, -0.0197],
	["ADAPT", -0.0122, -0.0197], ["RE-ENTRY", 0.0117, -0.0197], ["ANT CNTL", 0.0351, -0.0197],
	["HF", 0.0589, -0.0197], ["UHF", 0.0837, -0.0197], ["DIPLEX", 0.1068, -0.0197],
	["ELECT TIMER", -0.1324, -0.0618],
	["ECS IND LTS", 0.0355, -0.0618], ["IND LT TEST", 0.0599, -0.0618],
	["LDG", -0.1080, -0.1050],
]
## Printed group headings: caption, left x, right x, row y (m).
const LEFT_GROUPS := [
	["AUDIO & UHF T/R", -0.1185, -0.0741, -0.0197], ["HF XMTR RCVR", -0.0232, 0.0232, -0.0197],
	["WHIP ANTENNAS", 0.0483, 0.1172, -0.0197],
	["BOOST CUTOFF", -0.0947, -0.0490, -0.0618], ["RETRO", -0.0463, -0.0007, -0.0618],
	["SEQ LIGHTS", 0.0728, 0.1192, -0.0618],
	["ATT IND CNTL", -0.1423, -0.0967, -0.1050], ["BOOST-INSERT", -0.0940, -0.0483, -0.1050],
	["RETRO SEQ", -0.0457, -0.0013, -0.1050], ["LANDING SEQ", 0.0033, 0.0490, -0.1050],
	["SEQ LIGHTS", 0.0556, 0.1132, -0.1050],
]


func _left_circuits() -> void:
	# Row rules between the drawn rows (the 400 mm fit's y = 0.060, -0.015
	# and -0.0795 m and x = +/-0.211 m, re-spaced by SIDE_SCALE).
	for y in [0.0042, -0.0454, -0.0881]:
		_line(Vector2(-0.1397, y), Vector2(0.1397, y))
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
## the same way as the left: rows at y = -20.5, -63.5 and -105 mm. ACME INV,
## AC POWER, ATT IND and BUSS TIE are live controls; the rest of the drawn
## switches are passive levers with their legends.
const RIGHT_PASSIVE := [
	["BOOST INST", -0.1081, -0.0205], ["RETRO INST", -0.0861, -0.0205],
	["LDG & REC INST", -0.0634, -0.0205], ["BIO MED INST", -0.0396, -0.0205],
	["DCS PWR", -0.0159, -0.0205], ["REG", 0.0083, -0.0205], ["HTR", 0.0305, -0.0205],
	["SCAN HTR", 0.0552, -0.0205], ["COOLANT INT", 0.0824, -0.0205], ["EXP PWR", 0.1074, -0.0205],
	["EXP CNTL", 0.1324, -0.0205], ["RADAR PWR", -0.1323, -0.0635], ["A", -0.0872, -0.0635],
	["B", -0.0643, -0.0635], ["PWR", -0.0412, -0.0635], ["CNTL", -0.0167, -0.0635],
	["CNTL 1", 0.0047, -0.0635], ["CNTL 2", 0.0287, -0.0635], ["FC PANEL", 0.0531, -0.0635],
	["ON / OFF", 0.0989, -0.0635], ["EXT / RET", 0.1282, -0.0635], ["1", -0.0508, -0.1050],
	["2", -0.0265, -0.1050], ["ON / OFF", 0.0054, -0.1050], ["E-S SENSOR", 0.1290, -0.1050],
]
const RIGHT_GROUPS := [
	["FC O2 & H2", -0.0040, 0.0424, -0.0205], ["RCS HTRS", -0.0993, -0.0523, -0.0635],
	["TAPE RCDR", -0.0536, -0.0046, -0.0635], ["FUEL CELL", -0.0073, 0.0410, -0.0635],
	["SPT-MAG BOOM", 0.0861, 0.1403, -0.0635], ["BIO MED RCDR", -0.0629, -0.0146, -0.1050],
	["RCS HTR", -0.0066, 0.0172, -0.1050], ["BUSS TIE", 0.0166, 0.0636, -0.1050],
]


func _right_circuits() -> void:
	# Row rules and the divider before the COOLANT / EXP / SPT-MAG block
	# (the fit's y = 0.058, -0.017, -0.080 and x = 0.104 m, re-spaced).
	for y in [0.0029, -0.0467, -0.0885]:
		_line(Vector2(-0.1397, y), Vector2(0.1397, y))
	_line(Vector2(0.0688, 0.0029), Vector2(0.0688, -0.0885))
	_groups(RIGHT_GROUPS)
	_passive_levers(RIGHT_PASSIVE)


# The switch-panel strips re-space along the row only (x by SIDE_SCALE);
# their rows keep their y on the separate plate.
func _left_live_strip() -> void:
	# The drawn bottom row: legends below the eight live arming switches.
	_text("BOOST-INSERT", Vector2(-0.1185, -0.045), 0.0041)
	_text("RETRO", Vector2(-0.0602, -0.045), 0.0048)
	_text("LANDING", Vector2(-0.0007, -0.045), 0.0045)
	_text("RETRO ROCKET SQUIBS", Vector2(0.0847, -0.045), 0.0045)
	_line(Vector2(-0.1397, -0.052), Vector2(0.1397, -0.052))
	for x in [-0.0993, -0.0205, 0.0185]:
		_line(Vector2(x, -0.052), Vector2(x, 0.040))


func _right_live_strip() -> void:
	# The drawn bottom row: MAIN BATTERIES and SQUIB BATTERIES legends.
	_text("MAIN BATTERIES", Vector2(-0.0927, -0.045), 0.0047)
	_text("SQUIB BATTERIES", Vector2(0.0132, -0.045), 0.0047)
	_line(Vector2(-0.1397, -0.052), Vector2(0.1397, -0.052))
	_line(Vector2(-0.0338, -0.052), Vector2(-0.0338, 0.040))


## The fit's y on a CB plate re-spaced about the third row; switch plates
## keep their y.
static func _fit_y(y: float, cb_plate: bool) -> float:
	return CB_FIT_Y + (y - CB_FIT_Y) * SIDE_SCALE if cb_plate else y


func _retainers(height: float, cb_plate: bool) -> void:
	# End rails/latch straps frame the controls: the fit's rails (x = 0.225 m,
	# the plate height less 21 mm) re-spaced with them by SIDE_SCALE. The
	# plate-edge fasteners below stay on the edges of the unchanged plates.
	var top := _fit_y(height * 0.5 - 0.0105, cb_plate)
	var bottom := _fit_y(-height * 0.5 + 0.0105, cb_plate)
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 0.225 * SIDE_SCALE, (top + bottom) * 0.5, 0.0045), Vector3(0.006, top - bottom, 0.009), 1)
		for fit_y in [-height * 0.5 + 0.014, 0.0, height * 0.5 - 0.014]:
			var y := _fit_y(fit_y, cb_plate)
			_box(Vector3(side * 0.224 * SIDE_SCALE, y, 0.0105), Vector3(0.014, 0.006, 0.004), 1)
			_screw(Vector2(side * 0.228 * SIDE_SCALE, y), 0.013)
	# Lower-strip group captions occupy the middle edge band; keep fasteners
	# in its corners instead of stamping screws through the printed legends.
	var screw_columns := [-0.140, 0.0, 0.140] if height > 0.20 else [-0.205, 0.205]
	for x in screw_columns:
		for y in [-height * 0.5 + 0.007, height * 0.5 - 0.007]:
			_screw(Vector2(x, y), 0.002)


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
