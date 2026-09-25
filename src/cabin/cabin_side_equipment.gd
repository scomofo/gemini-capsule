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

static var _materials: Array[Material] = []
var _surfaces: Array[SurfaceTool] = []
var _xf := Transform3D.IDENTITY
var _passive_caps := 0
var _caption_count := 0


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
	for name in ["LeftCircuitBreakerPanel", "RightCircuitBreakerPanel", "LeftSwitchPanel", "RightSwitchPanel"]:
		var panel: Node3D = cabin.panel_node(name)
		if panel == null:
			continue
		_xf = cabin.global_transform.affine_inverse() * panel.global_transform
		var is_upper: bool = "CircuitBreaker" in name
		_retainers(0.30 if is_upper else 0.16)
		match name:
			"LeftCircuitBreakerPanel": _left_circuits()
			"RightCircuitBreakerPanel": _right_circuits()
			"LeftSwitchPanel": _left_live_strip()
			"RightSwitchPanel": _right_live_strip()
	var water: Node3D = cabin.panel_node("WaterManagementPanel")
	if water != null:
		_xf = cabin.global_transform.affine_inverse() * water.global_transform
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
	cabin.add_child(detail)


## Left switch/circuit breaker panel as drawn on SEDR 300 sheet 4 (S/C 4):
## three rows of lever switch/breakers at their measured positions
## (controls.csv, rows at y = 36.7, -33.3 and -105 mm). Live rows are cockpit
## controls; the drawn switches whose circuits are not modelled get passive
## levers and their printed legends here. The top band (y = 110 mm) holds the
## provisional rows the drawing places elsewhere.
const LEFT_PASSIVE := [
	["COAX CNTL", -0.1998, 0.0238], ["UHF RELAY", -0.0908, 0.0238], ["TONE VOX", -0.0545, 0.0238],
	["ADAPT", -0.0185, 0.0238], ["RE-ENTRY", 0.0177, 0.0238], ["ANT CNTL", 0.0530, 0.0238],
	["HF", 0.0889, 0.0238], ["UHF", 0.1265, 0.0238], ["DIPLEX", 0.1613, 0.0238],
	["ELECT TIMER", -0.2000, -0.0398], ["ELECT TIMER", -0.1632, -0.0398],
	["ECS IND LTS", 0.0536, -0.0398], ["IND LT TEST", 0.0905, -0.0398],
	["LDG", -0.1631, -0.1050],
]
## Printed group headings: caption, left x, right x, row y (m).
const LEFT_GROUPS := [
	["AUDIO & UHF T/R", -0.179, -0.112, 0.0238], ["HF XMTR RCVR", -0.035, 0.035, 0.0238],
	["WHIP ANTENNAS", 0.073, 0.177, 0.0238],
	["BOOST CUTOFF", -0.143, -0.074, -0.0398], ["RETRO", -0.070, -0.001, -0.0398],
	["SEQ LIGHTS", 0.110, 0.180, -0.0398],
	["ATT IND CNTL", -0.215, -0.146, -0.1050], ["BOOST-INSERT", -0.142, -0.073, -0.1050],
	["RETRO SEQ", -0.069, -0.002, -0.1050], ["LANDING SEQ", 0.005, 0.074, -0.1050],
	["SEQ LIGHTS", 0.084, 0.171, -0.1050],
]


func _left_circuits() -> void:
	for y in [0.060, -0.015, -0.0795]:
		_line(Vector2(-0.211, y), Vector2(0.211, y))
	for g in LEFT_GROUPS:
		var y: float = g[3] + 0.019
		_text(g[0], Vector2((float(g[1]) + float(g[2])) * 0.5, y), 0.0043)
		_line(Vector2(g[1], y - 0.0045), Vector2(g[2], y - 0.0045))
	for sw in LEFT_PASSIVE:
		_lever(Vector2(sw[1], sw[2]))
		# Legends print below, where CockpitLayout puts the live captions.
		_text(sw[0], Vector2(sw[1], float(sw[2]) - 0.022), 0.0034)


## A drawn lever switch/breaker whose circuit is not modelled: hex bushing and
## a lever standing in its up (closed) position. No collision, no binding.
func _lever(pos: Vector2) -> void:
	_passive_caps += 1
	_cylinder(Vector3(pos.x, pos.y, 0.0030), 0.0075, 0.004, 1, 6)
	_cylinder(Vector3(pos.x, pos.y + 0.004, 0.012), 0.0028, 0.016, 1, 10)
	_cylinder(Vector3(pos.x, pos.y + 0.006, 0.0205), 0.0036, 0.003, 1, 10)


func _right_circuits() -> void:
	# Source groups absent from the functional inventory. These caps carry
	# neither individual circuit IDs nor ratings. In particular, no main,
	# squib-battery or bus-tie switches are duplicated in this upper region.
	_group("BOOST INST", -0.179, 0.105, 0.066, [-0.179])
	_group("RETRO INST", -0.109, 0.105, 0.066, [-0.109])
	_group("DCS PWR", -0.039, 0.105, 0.066, [-0.039])
	_group("FC O2 & H2", 0.117, 0.105, 0.185, [0.058, 0.117, 0.176])
	_group("RADAR", -0.179, 0.031, 0.066, [-0.179])
	_group("RCS HTRS", -0.095, 0.031, 0.095, [-0.119, -0.071])
	_group("TAPE RCDR", 0.016, 0.031, 0.108, [-0.012, 0.044])
	_group("FUEL CELL", 0.150, 0.031, 0.116, [0.109, 0.150, 0.191])
	_group("AC POWER", -0.159, -0.044, 0.105, [-0.186, -0.132])
	_group("BIOMED RCDR", -0.024, -0.044, 0.135, [-0.062, 0.014])
	_group("RCS HTRS", 0.145, -0.044, 0.130, [0.110, 0.180])
	_group("SPT-MAG BOOM", -0.126, -0.114, 0.165, [-0.171, -0.081])
	_group("E-S SENSOR", 0.144, -0.114, 0.130, [0.144])


func _left_live_strip() -> void:
	# The drawn bottom row: legends below the eight live arming switches.
	_text("BOOST-INSERT", Vector2(-0.179, -0.045), 0.0041)
	_text("RETRO", Vector2(-0.091, -0.045), 0.0048)
	_text("LANDING", Vector2(-0.001, -0.045), 0.0045)
	_text("RETRO ROCKET SQUIBS", Vector2(0.128, -0.045), 0.0045)
	_line(Vector2(-0.211, -0.052), Vector2(0.211, -0.052))
	for x in [-0.150, -0.031, 0.028]:
		_line(Vector2(x, -0.052), Vector2(x, 0.040))


func _right_live_strip() -> void:
	# Preserve all four main-battery, three squib-battery and two bus-tie rows.
	_text("MAIN BATTERIES", Vector2(-0.112, 0.009), 0.0047)
	_text("SQUIB BATTERIES", Vector2(0.120, 0.009), 0.0047)
	_text("BUS TIE", Vector2(0.140, 0.073), 0.0045)
	_line(Vector2(0.018, -0.067), Vector2(0.018, 0.025))
	_line(Vector2(0.047, 0.026), Vector2(0.211, 0.026))


func _group(caption: String, x: float, y: float, width: float, caps: Array) -> void:
	# A printed border, not another raised plate over the operative surface.
	var lo := Vector2(x - width * 0.5, y - 0.020)
	var hi := Vector2(x + width * 0.5, y + 0.032)
	_rect(lo, hi)
	_line(Vector2(lo.x, y + 0.015), Vector2(hi.x, y + 0.015))
	_text(caption, Vector2(x, y + 0.024), 0.0043)
	for cap_x in caps:
		_cap(Vector2(float(cap_x), y))


func _cap(pos: Vector2) -> void:
	_passive_caps += 1
	_cylinder(Vector3(pos.x, pos.y, 0.0038), 0.0080, 0.005, 1, 6)
	_cylinder(Vector3(pos.x, pos.y, 0.010), 0.0053, 0.008, 0, 12)
	_cylinder(Vector3(pos.x, pos.y, 0.0144), 0.0044, 0.001, 2, 12)
	# Tiny central witness spot; deliberately no amperage or on/off marking.
	_cylinder(Vector3(pos.x, pos.y, 0.0151), 0.0010, 0.0003, 3, 8)


func _retainers(height: float) -> void:
	# End rails/latch straps stay in the 24 mm border outside existing controls.
	for side in [-1.0, 1.0]:
		_box(Vector3(side * 0.225, 0, 0.0045), Vector3(0.006, height - 0.021, 0.009), 1)
		for y in [-height * 0.5 + 0.014, 0.0, height * 0.5 - 0.014]:
			_box(Vector3(side * 0.224, y, 0.0105), Vector3(0.014, 0.006, 0.004), 1)
			_screw(Vector2(side * 0.228, y), 0.013)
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


func _text(text: String, pos: Vector2, height: float) -> void:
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
	glyphs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var faces := glyphs.get_faces()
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
