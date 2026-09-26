## SC-4 overhead switch/circuit-breaker bank, SEDR 300 Vol. I Fig. 3-5
## sheet 4, p. 3-24. The drawing supports seven rows, retaining rails and
## five tethered pull handles. The sheet is a flat front view; it is placed
## at the sheet scale (SCALE, tools/measure_sedr_panels.py), so the bank is
## 0.261 m wide at its aft end, ~0.22 m at the handle end and 0.397 m long
## including the handle strip. Depths and hardware sizes remain fits.
## Every head is drawn as the same lever switch/breaker glyph as the side
## panels (hex nut, dark field, white bat lever); SEDR 300 names the bank the
## "overhead switch/circuit breaker panel". The sixteen OAMS TCA heads, the
## eleven identified breakers and the DC-DC CONV bar-knob selector are live
## CSV controls; this helper draws the remaining heads, the group borders,
## legends and TCA numerals.
class_name CabinOverheadEquipment
extends RefCounted

const SOURCE := "SEDR300_VOL1_FIG3-5_SHEET4_SC4_P3-24; overhead switch/circuit breaker panel"
# Approximate centres in an upright crop of the native 4742 x 3300 sheet:
# crop origin (2040, 450). These are diagram samples, not physical dimensions.
# The third row has eight lever heads and, left of them, the DC-DC CONV
# bar-knob selector (DCDC_CONV_AT).
const ROW_X := [
	[145, 218, 274, 327, 383, 442, 500, 558, 615, 675],
	[147, 212, 266, 322, 377, 435, 492, 550, 608, 665],
	[260, 319, 378, 433, 491, 546, 604, 662],
	[166, 254, 312, 370, 428, 486, 545, 603, 661],
	[145, 226, 284, 344, 402, 460, 518, 577, 636],
	[144, 222, 279, 337, 397, 455, 514, 573, 632],
	[142, 211, 276, 332, 390, 449, 508, 568, 627],
]
const ROW_Y := [134, 258, 370, 475, 590, 715, 847]
const ROW_BOUNDS := [60, 184, 308, 426, 551, 675, 802, 941]
const ROW_LEFT := [110, 93, 99, 96, 91, 84, 79]
const ROW_RIGHT := [704, 696, 688, 682, 668, 661, 651]
# A 15.5 mm local downward fit clears the existing central spine by at
# least 1 mm while keeping the lower tether frame inside the datum outline.
# This moves only passive detail; the panel datum and cabin structure stay put.
const DETAIL_Y_OFFSET := 0.0
# Sheet scale (m per sheet pixel at 300 dpi): the centre panel's 0.295 m over
# 904 px; the toggle nuts on both sheets agree (tools/measure_sedr_panels.py).
const SCALE := 0.295 / 904.0
# Crop-pixel origin of the panel frame: the horizontal centre of the drawn
# border and its top (aft) edge.
const ORIGIN_X := 416.0
const TOP_Y := 32.0
# Drawn outer border in crop pixels: aft corners, the handle strip's forward
# corners, and the left knee where the near-vertical left border (which
# carries the retaining rail) steps in (sheet 4 page corners (2064, 482),
# (2862, 512), (2778, 1720), (2090, 1720), (2070, 1220) less the crop origin).
const BORDER := [Vector2(24, 32), Vector2(822, 62), Vector2(738, 1270), Vector2(50, 1270), Vector2(30, 770)]
# The fifth handle's caption, stacked as sheet 4 prints it, right of its cable.
const RECOCK_CAPTION := Vector2(700, 1090)
# Zero-based source rows and left-to-right TCA identities after the row's
# driver selector. Fig. 3-5 sheet 4 labels every one of these heads; unlike
# broad equipment headings, these provide an individual control identity.
# CockpitLayout builds their live replacements after this passive helper.
## CTR LIGHT WHT/OFF/RED (SEDR 300 p. 3-20: the centre floodlight switch is
## in the overhead's forward row), third row first head; a live CSV toggle.
const CTR_LIGHT_HEAD := Vector2i(2, 0)
## Heads whose circuits are live CSV breakers (row, head) -> control id.
## DC-DC CONV, LIGHTS CABIN, SUIT FANS 1 and RCS SQUIB 1/2 carry exactly
## those legends;
## O2 RATE CNTL (the O2 HI RATE feed) and ACME 1 CNTL (the ACME CNTL feed)
## are matched by legend only. SUIT FANS 2 feeds fan 2 (SUIT FAN NO. 1 & 2).
## Owner decisions (2026-09-26): LIGHTS ATT IND gates the attitude-indicator
## lighting load split out of instrument lighting, and OAMS CNTL PROP arms
## the PROPELLANT OAMS switch (inferred from the legend; Section VIII is
## missing). ACME 2 CNTL stays passive. CABIN FAN runs the cabin fan load
## (behind the O2 HI RATE equipment disconnect, like the suit fans).
const LIVE_BREAKER_HEADS := {
	Vector2i(0, 0): "CbDcdcConv", Vector2i(2, 2): "CbCabinLights", Vector2i(2, 7): "CbSeqFeed16",
	Vector2i(2, 1): "CbAttIndLights",
	Vector2i(1, 9): "CbSuitFan", Vector2i(1, 8): "CbSuitFan2", Vector2i(1, 7): "CbCabinFan",
	Vector2i(3, 2): "CbSeqFeed19", Vector2i(3, 7): "CbSeqFeed17", Vector2i(3, 8): "CbSeqFeed18",
	Vector2i(3, 4): "CbOamsCntlProp",
}
## The DC-DC CONV SEC / OFF / PRI selector, a black bar knob with side lugs
## (sheet 4; the same bar-knob rotary style as COMPUTER and ATT CONTROL on
## sheet 3), is the live `DcdcConv` rotary; its breaker is row 0 head 0.
## Crop pixels: the knob centre measured at 600 dpi (4421, 1616 -> 170.5),
## on the third row's ROW_Y like CTR LIGHT beside it.
const DCDC_CONV_AT := Vector2(170, 370)
const LIVE_OAMS_ROW_TCAS := {
	4: [9, 10, 11, 12, 13, 14, 15, 16],
	5: [1, 2, 3, 4, 5, 6, 7, 8],
}
## Lever switch/breaker hardware, shared by every drawn lever head: the
## passive and live overhead heads, and the passive and live side-panel
## levers (CabinSideEquipment, switch_breaker.gd). Sheet 4 draws one glyph
## for all of them, 101-102 px across corners and 88-89 px across flats
## (outer edge, ~4 px line) at 600 dpi on the overhead and both side panels
## alike; at the sheet scale (SCALE / 2 = 0.163 mm per 600 dpi px) the line
## centres give a nut ~15.8 mm across corners and ~13.7 mm across flats.
## Depths and the dark field (sized in proportion to the nut) are fits.
const NUT_RADIUS := 0.0079
const NUT_DEPTH := 0.005
const NUT_Z := 0.0035
const FIELD_RADIUS := 0.0057
const FIELD_DEPTH := 0.005
const FIELD_Z := 0.0075
## Fits, not measurements: the 25-degree throw and 15 mm pivot-to-tip
## length put the tip about 6.3 mm off the head centre, close to the drawn
## 6.7 mm bat. The front view cannot give the lever's standing height.
const LEVER_PIVOT_Z := 0.008
const LEVER_LENGTH := 0.015
const LEVER_THROW_DEG := 25.0
const LEVER_RADIUS := 0.0013
const LEVER_TIP_RADIUS := 0.0022
## Rows 0-2 print their legends upside down in this frame (see _point).
const INVERTED_ROWS := 3
## Passive heads drawn in another pose, relative to their own legend: 0 is
## centred (ACME BIAS PWR SEC/OFF/PRI, seen end-on), -1 is down (the SEC/PRI
## drivers and ACME LOGIC and the JETS selector, drawn at PRI or YAW-ROLL).
## Every other head stands up, closed or ON: the sheet draws its levers at
## the lower legend throughout, and T/M AC prints ON above and OFF below.
const PASSIVE_POSE := {
	Vector2i(3, 0): 0, Vector2i(3, 1): -1, Vector2i(4, 0): -1, Vector2i(5, 0): -1,
	Vector2i(6, 0): -1, Vector2i(6, 1): -1, Vector2i(6, 2): -1,
}
## The TCA numerals print below their heads: the drawing puts each numeral
## centre 35 px (11.4 mm) below its own head centre (34.5-37 px on the nine
## heads whose outline separates cleanly from the neighbouring ink). The model's heads sit on ROW_Y, so the numerals do too. (Against
## ROW_Y itself the drawn offset runs +22 to +39 px along a row, because the
## sheet is slightly skewed.)
const TCA_NUMERAL_DY := 35.0

static var _ink_material: StandardMaterial3D
static var _meshes := {}
var _metal: SurfaceTool
var _dark: SurfaceTool
var _ink: SurfaceTool


static func build(cabin: Node3D) -> void:
	var panel: Node3D = cabin.panel_node("OverheadPanel")
	if panel == null:
		return
	var previous := panel.get_node_or_null("OverheadEquipment")
	if previous != null:
		panel.remove_child(previous)
		previous.queue_free()
	var builder := CabinOverheadEquipment.new()
	builder._build(panel)


func _build(panel: Node3D) -> void:
	if _ink_material == null:
		_ink_material = StandardMaterial3D.new()
		_ink_material.albedo_color = Color(0.020, 0.022, 0.020)
		_ink_material.roughness = 0.85
	_metal = _surface(CabinMaterials.get_material("hatch"))
	_dark = _surface(CabinMaterials.get_material("bezel"))
	_ink = _surface(_ink_material)
	for row in ROW_X.size():
		_draw_grouping(row)
		for head in ROW_X[row].size():
			if LIVE_OAMS_ROW_TCAS.has(row) and head > 0:
				continue
			if row == CTR_LIGHT_HEAD.x and head == CTR_LIGHT_HEAD.y:
				continue
			if LIVE_BREAKER_HEADS.has(Vector2i(row, head)):
				continue
			var lean: float = PASSIVE_POSE.get(Vector2i(row, head), 1) * legend_up(row)
			_lever_head(_point(Vector2(ROW_X[row][head], ROW_Y[row])), lean)
	# The DC-DC CONV bar knob (DCDC_CONV_AT) is the live DcdcConv rotary.
	_draw_rails()
	_draw_tethers()
	_draw_legends()
	_draw_tca_numerals()
	var mesh := ArrayMesh.new()
	for surface in [_metal, _dark, _ink]:
		surface.index()
		surface.commit(mesh)
	var detail := MeshInstance3D.new()
	detail.name = "OverheadEquipment"
	detail.mesh = mesh
	detail.position.y = DETAIL_Y_OFFSET
	detail.set_meta("source", SOURCE)
	detail.set_meta("confidence", "D")
	detail.set_meta("status", "visual_only")
	detail.set_meta("visual_only", true)
	detail.set_meta("placement_basis", "sheet 4 drawing at the sheet scale (0.3263 mm/px)")
	detail.set_meta("passive_head_count", 36)
	detail.set_meta("head_style", "lever")
	detail.set_meta("tca_numeral_count", 16)
	detail.set_meta("expected_live_breaker_count", LIVE_BREAKER_HEADS.size())
	detail.set_meta("expected_live_toggle_count", 1)
	detail.set_meta("expected_live_oams_breaker_count", 16)
	detail.set_meta("guarded_device_count", 0)
	detail.set_meta("expected_live_rotary_count", 1)
	detail.set_meta("retaining_rail_count", 2)
	detail.set_meta("tethered_handle_count", 5)
	detail.set_meta("passive_tethered_handle_count", 4)
	detail.set_meta("expected_live_pull_handle_count", 1)
	detail.set_meta("inverted_legend_rows", 3)
	panel.add_child(detail)


## Source image Y increases down; panel-local Y increases up. The upper
## three rows retain their 180-degree legend orientation within this frame.
static func _point(p: Vector2) -> Vector2:
	return Vector2((p.x - ORIGIN_X) * SCALE, extent().y / 2.0 - (p.y - TOP_Y) * SCALE)


## Panel-local +y for a lever standing up relative to its row's legend.
static func legend_up(row: int) -> float:
	return -1.0 if row < INVERTED_ROWS else 1.0


## Length along the panel is the drawn border's; width is its aft edge.
static func extent() -> Vector2:
	return Vector2((BORDER[1] - BORDER[0]).length() * SCALE, (BORDER[3].y - BORDER[0].y) * SCALE)


## The drawn outer border in panel-local metres.
static func outline() -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner in BORDER:
		points.append(_point(corner))
	return points


## Panel-local CSV location of the live CTR LIGHT switch, millimetres.
static func ctr_light_position_mm() -> Vector2:
	var p := _point(Vector2(ROW_X[CTR_LIGHT_HEAD.x][CTR_LIGHT_HEAD.y], ROW_Y[CTR_LIGHT_HEAD.x]))
	p.y += DETAIL_Y_OFFSET
	return p * 1000.0


## Panel-local CSV location of the live DC-DC CONV selector, millimetres.
static func dcdc_conv_position_mm() -> Vector2:
	var p := _point(DCDC_CONV_AT)
	p.y += DETAIL_Y_OFFSET
	return p * 1000.0


## Panel-local CSV locations of the live circuit breakers, millimetres.
static func live_breaker_positions_mm() -> Dictionary:
	var positions := {}
	for head in LIVE_BREAKER_HEADS:
		var p := _point(Vector2(ROW_X[head.x][head.y], ROW_Y[head.x]))
		p.y += DETAIL_Y_OFFSET
		positions[LIVE_BREAKER_HEADS[head]] = p * 1000.0
	return positions


## Panel-local CSV locations, including the passive bank's installation fit.
## These are presentation coordinates in millimetres, not measured hardware.
static func oams_control_positions_mm() -> Dictionary:
	var positions := {}
	for row in LIVE_OAMS_ROW_TCAS:
		var tcas: Array = LIVE_OAMS_ROW_TCAS[row]
		for head in tcas.size():
			var p := _point(Vector2(ROW_X[row][head + 1], ROW_Y[row]))
			p.y += DETAIL_Y_OFFSET
			positions[tcas[head]] = p * 1000.0
	return positions


## Panel-local centres of the printed TCA numerals, metres, keyed by TCA.
static func tca_numeral_positions() -> Dictionary:
	var positions := {}
	for row in LIVE_OAMS_ROW_TCAS:
		var tcas: Array = LIVE_OAMS_ROW_TCAS[row]
		for head in tcas.size():
			var p := _point(Vector2(ROW_X[row][head + 1], ROW_Y[row] + TCA_NUMERAL_DY))
			p.y += DETAIL_Y_OFFSET
			positions[tcas[head]] = p
	return positions


func _draw_grouping(row: int) -> void:
	var left: float = ROW_LEFT[row]
	var right: float = ROW_RIGHT[row]
	var top: float = ROW_BOUNDS[row]
	var bottom: float = ROW_BOUNDS[row + 1]
	_outline(_point(Vector2(left, top)), _point(Vector2(right, bottom)))
	var caption_y := top + 28.0 if row < 3 else bottom - 26.0
	_line(_ink, _point(Vector2(left, caption_y)), _point(Vector2(right, caption_y)), 0.00065, 0.0012)
	var centres: Array = ROW_X[row].duplicate()
	if row == 2:
		centres.push_front(DCDC_CONV_AT.x)
	for i in centres.size() - 1:
		var x: float = (float(centres[i]) + float(centres[i + 1])) * 0.5
		var from_y := caption_y if row < 3 else top
		var to_y := bottom if row < 3 else caption_y
		_line(_ink, _point(Vector2(x, from_y)), _point(Vector2(x, to_y)), 0.00055, 0.0012)


func _draw_rails() -> void:
	# The drawing shows two long retaining rails with three inward tabs each.
	for side in [-1.0, 1.0]:
		var x := _point(Vector2(52 if side < 0.0 else 735, 0)).x
		var top := _point(Vector2(0, 218)).y
		var bottom := _point(Vector2(0, 765)).y
		_tube(_metal, PackedVector3Array([Vector3(x, top, 0.016), Vector3(x, bottom, 0.016)]), 0.0018)
		for source_y in [258, 475, 715]:
			var y := _point(Vector2(0, source_y)).y
			_box(_metal, Vector3(x - side * 0.006, y, 0.018), Vector3(0.014, 0.003, 0.004))
		for y in [top, bottom]:
			_cylinder(_metal, Vector3(x, y, 0.006), 0.0040, 0.004, 8)


func _draw_tethers() -> void:
	# Four grips remain passive. The source-resolved fifth O2 HI RATE RECOCK
	# loop and its upper cable are supplied by the installed live pull handle.
	_outline(_point(Vector2(62, 967)), _point(Vector2(689, 1242)))
	var starts := [84, 206, 374, 558, 678]
	var ends := [132, 253, 369, 489, 612]
	for i in starts.size():
		var loop := _point(Vector2(starts[i], 1000))
		if i != 4:
			var path := PackedVector3Array()
			for step in 13:
				var angle := TAU * float(step) / 12.0
				path.append(Vector3(loop.x + cos(angle) * 0.0026, loop.y + sin(angle) * 0.009, 0.009))
			_tube(_metal, path, 0.00075)
		var end := _point(Vector2(ends[i], 1206))
		var bend := _point(Vector2(ends[i], 1138))
		var cable := PackedVector3Array([Vector3(bend.x, bend.y, 0.004), Vector3(end.x, end.y, 0.004)])
		if i != 4:
			cable.insert(0, Vector3(loop.x, loop.y - 0.008, 0.007))
		_tube(_dark, cable, 0.00085)
		_box(_metal, Vector3(end.x, end.y, 0.003), Vector3(0.006, 0.010, 0.005))
		_box(_dark, Vector3(end.x, end.y, 0.006), Vector3(0.002, 0.006, 0.001))


func _draw_legends() -> void:
	# Only clearly readable major source groups are transcribed here, plus
	# the TCA numerals (_draw_tca_numerals), which identify live controls. No
	# current ratings or other per-device legends are added.
	for label in [["BEACONS", Vector2(307, 74)], ["COOLANT PUMPS", Vector2(585, 74)],
			["XMTRS", Vector2(310, 198)], ["SUIT FANS", Vector2(639, 198)],
			["LIGHTS", Vector2(352, 322)]]:
		_text(str(label[0]), _point(label[1]), 0.0038, PI)
	# The DC-DC CONV selector's legend and detents, inverted like its row.
	# Offsets from the knob are read off sheet 4 at 600 dpi.
	_text("DC-DC\nCONV", _point(Vector2(DCDC_CONV_AT.x, 322)), 0.0028, PI)
	for label in [["PRI", Vector2(-39, 23)], ["OFF", Vector2(-3, 39)], ["SEC", Vector2(34, 24)]]:
		_text(str(label[0]), _point(DCDC_CONV_AT + label[1]), 0.0026, PI)
	for label in [["ACME", Vector2(340, 538)], ["OAMS CNTL", Vector2(489, 538)],
			["RCS SQUIB", Vector2(626, 538)], ["MANEUVER THRUSTERS", Vector2(427, 662)],
			["ATTITUDE THRUSTERS", Vector2(423, 789)], ["ACME LOGIC", Vector2(194, 928)],
			["RCS A", Vector2(420, 928)], ["RCS B", Vector2(597, 928)]]:
		_text(str(label[0]), _point(label[1]), 0.0038)
	# Put these captions beside their stems, retaining source order without
	# running the rendered physical cables through the printed glyphs.
	for label in [["CABIN\nRECIRC", Vector2(164, 1085)], ["SNORKEL", Vector2(278, 1085)],
			["CABIN\nVENT", Vector2(421, 1085)], ["WATER\nSEAL", Vector2(574, 1085)]]:
		_text(str(label[0]), _point(label[1]), 0.0034)
	# Full-resolution sheet 4 resolves the fifth handle. Its caption is stacked
	# to the right of the live cable, clear of the neighboring WATER SEAL legend.
	_text("O2\nHI RATE\nRECOCK", _point(RECOCK_CAPTION), 0.0034)


func _draw_tca_numerals() -> void:
	# Rows 4 and 5 are upright rows, so the numerals read upright too.
	var positions := tca_numeral_positions()
	for tca in positions:
		var p: Vector2 = positions[tca]
		_text(str(tca), Vector2(p.x, p.y - DETAIL_Y_OFFSET), 0.0034)


## A hexagonal nut and dark field with the lever leaning `lean` along panel
## y (+1 up, -1 down, 0 centred). No amperage or trip state is claimed.
func _lever_head(p: Vector2, lean: float) -> void:
	_cylinder(_metal, Vector3(p.x, p.y, NUT_Z), NUT_RADIUS, NUT_DEPTH, 6)
	_cylinder(_dark, Vector3(p.x, p.y, FIELD_Z), FIELD_RADIUS, FIELD_DEPTH, 12)
	add_lever(_metal, Vector3(p.x, p.y, LEVER_PIVOT_Z), lean)


## A bat lever from `pivot`: a thin shaft and a thicker, closed tip, thrown
## LEVER_THROW_DEG toward panel +y times `lean` (0 stands straight out).
static func add_lever(surface: SurfaceTool, pivot: Vector3, lean: float) -> void:
	var theta := deg_to_rad(LEVER_THROW_DEG) * signf(lean)
	var along := Vector3(0, sin(theta), cos(theta))
	var tip := pivot + along * LEVER_LENGTH
	var tip_start := tip - along * LEVER_TIP_RADIUS
	var tip_end := tip + along * LEVER_TIP_RADIUS
	_tube(surface, PackedVector3Array([pivot, tip_start]), LEVER_RADIUS)
	_tube(surface, PackedVector3Array([tip_start, tip_end]), LEVER_TIP_RADIUS)
	# Close both tip faces on _tube's own ring.
	var u := along.cross(Vector3.BACK).normalized()
	if u.length_squared() < 0.01:
		u = along.cross(Vector3.UP).normalized()
	var v := along.cross(u).normalized()
	for i in 6:
		var a := TAU * float(i) / 6.0
		var b := TAU * float(i + 1) / 6.0
		var va := (u * cos(a) + v * sin(a)) * LEVER_TIP_RADIUS
		var vb := (u * cos(b) + v * sin(b)) * LEVER_TIP_RADIUS
		_triangle(surface, tip_end, tip_end + vb, tip_end + va)
		_triangle(surface, tip_start, tip_start + va, tip_start + vb)


## The lever standing straight out from a pivot at the origin; the live
## switch/breaker rotates its Lever node to throw it.
static func lever_mesh() -> ArrayMesh:
	if not _meshes.has("lever"):
		var surface := _surface(CabinMaterials.get_material("hatch"))
		add_lever(surface, Vector3.ZERO, 0.0)
		surface.index()
		_meshes["lever"] = surface.commit()
	return _meshes["lever"]


## The hex nut and dark field centred on the origin, for the live heads
## and the side banks.
static func nut_mesh() -> ArrayMesh:
	return cylinder_mesh(NUT_RADIUS, NUT_DEPTH, 6, "hatch")


static func field_mesh() -> ArrayMesh:
	return cylinder_mesh(FIELD_RADIUS, FIELD_DEPTH, 12, "bezel")


## A low-poly cylinder centred on the origin with this bank's polygon phase,
## winding and material, for the live heads.
static func cylinder_mesh(radius: float, depth: float, sides: int, material_name: String) -> ArrayMesh:
	var key := "%s/%s/%s/%s" % [radius, depth, sides, material_name]
	if not _meshes.has(key):
		var surface := _surface(CabinMaterials.get_material(material_name))
		_cylinder(surface, Vector3.ZERO, radius, depth, sides)
		surface.index()
		_meshes[key] = surface.commit()
	return _meshes[key]


static func _surface(material: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	return surface


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for p in [a, b, c]:
		surface.set_normal(normal)
		surface.set_uv(Vector2(p.x, p.y))
		surface.add_vertex(p)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangle(surface, a, b, c)
	_triangle(surface, a, c, d)


static func _box(surface: SurfaceTool, centre: Vector3, size: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	var faces := box.get_faces()
	for i in range(0, faces.size(), 3):
		_triangle(surface, faces[i] + centre, faces[i + 1] + centre, faces[i + 2] + centre)


static func _cylinder(surface: SurfaceTool, centre: Vector3, radius: float, depth: float, segments: int) -> void:
	for i in segments:
		var a := TAU * float(i) / float(segments)
		var b := TAU * float(i + 1) / float(segments)
		var va := centre + Vector3(cos(a) * radius, sin(a) * radius, depth * 0.5)
		var vb := centre + Vector3(cos(b) * radius, sin(b) * radius, depth * 0.5)
		_triangle(surface, centre + Vector3(0, 0, depth * 0.5), vb, va)
		_quad(surface, va, vb, vb - Vector3(0, 0, depth), va - Vector3(0, 0, depth))


func _outline(a: Vector2, b: Vector2) -> void:
	_line(_ink, a, Vector2(b.x, a.y), 0.0007, 0.0012)
	_line(_ink, Vector2(b.x, a.y), b, 0.0007, 0.0012)
	_line(_ink, b, Vector2(a.x, b.y), 0.0007, 0.0012)
	_line(_ink, Vector2(a.x, b.y), a, 0.0007, 0.0012)


static func _line(surface: SurfaceTool, a: Vector2, b: Vector2, width: float, z: float) -> void:
	var cross_axis := Vector2(-(b - a).y, (b - a).x).normalized() * width * 0.5
	_quad(surface, Vector3(a.x - cross_axis.x, a.y - cross_axis.y, z),
		Vector3(a.x + cross_axis.x, a.y + cross_axis.y, z),
		Vector3(b.x + cross_axis.x, b.y + cross_axis.y, z),
		Vector3(b.x - cross_axis.x, b.y - cross_axis.y, z))


static func _tube(surface: SurfaceTool, points: PackedVector3Array, radius: float) -> void:
	for segment in points.size() - 1:
		var start := points[segment]
		var end := points[segment + 1]
		var along := (end - start).normalized()
		var u := along.cross(Vector3.BACK).normalized()
		if u.length_squared() < 0.01:
			u = along.cross(Vector3.UP).normalized()
		var v := along.cross(u).normalized()
		for i in 6:
			var a := TAU * float(i) / 6.0
			var b := TAU * float(i + 1) / 6.0
			var va := (u * cos(a) + v * sin(a)) * radius
			var vb := (u * cos(b) + v * sin(b)) * radius
			_quad(surface, start + va, end + va, end + vb, start + vb)


func _text(text: String, pos: Vector2, height: float, angle: float = 0.0) -> void:
	var glyphs := TextMesh.new()
	glyphs.font = ThemeDB.fallback_font
	# TextMesh clamps pixel_size at 0.0001 m; reach small heights through
	# font size instead (see CabinSideEquipment._text).
	glyphs.pixel_size = 0.0001
	glyphs.font_size = maxi(1, roundi(height / 0.0001))
	glyphs.curve_step = 4.0
	glyphs.depth = 0.0001
	glyphs.text = text
	glyphs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyphs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var xf := Transform3D(Basis(Vector3.BACK, angle), Vector3(pos.x, pos.y, 0.0018))
	var faces := glyphs.get_faces()
	for i in range(0, faces.size(), 3):
		# Printed legends need only the triangulated front, including accurate
		# glyph holes. TextMesh also generates a back and extrusion walls;
		# those hidden triangles add no visible detail at a 0.1 mm depth.
		var normal := (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i]).normalized()
		if normal.z < 0.999:
			continue
		_triangle(_ink, xf * faces[i], xf * faces[i + 1], xf * faces[i + 2])
