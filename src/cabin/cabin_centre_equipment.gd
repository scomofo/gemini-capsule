## SC-4 Fig.3-5 sheet3 / NASM cube-face equipment silhouettes.
## Passive equipment only: no collision, bus bindings, or invented readings.
## OamsQty, UhfSel, SuitFanSel, OamsReg and the BEACON / TM / TAPE bank's
## nine toggles are data-driven controls placed over this art.
class_name CabinCentreEquipment
extends RefCounted

const ART := preload("res://assets/textures/cockpit/centre_equipment.svg")
# The upper ECS bank stands UPPER_BANK_OFFSET.z (60 mm) proud on the
# projecting header below the formed hatch return. Its positions are the
# sheet-3 conversion in mm on the sourced face (UPPER_*_MM, final positions);
# the group's authoring-plane copy sits UPPER_BANK_OFFSET.y (20 mm) higher
# only so its atlas ink stays clear of the meter cases' ink below it
# (_src_upper() and face_upper() in the atlas generator undo it exactly).
const UPPER_BANK_OFFSET := Vector3(0.0, -0.020, 0.060)
# Bank subplate: the drawn frame, x -133.5 to 124.3 mm, from the drawn
# bottom rule (423.5 mm) to the previous top (488.7 mm).
const UPPER_BANK_BOX_MM := Rect2(-133.5, 423.5, 257.8, 65.2)
# PUMP A / PUMP B, RAD FLOW, EVAP HEAT, EVAP MAX FLOW, PUMP A / PUMP B,
# CABIN FAN toggles (SUIT FAN is the live SuitFanSel at -118.8 / 437.3).
# y is sheet 3's (confirmed by Static Article #5). x is re-spaced from the
# photos (owner decision 2026-09-28): sheet 3 draws an even pitch, but the
# flown S/C 4 (NASM panorama, rectified) and Static Article #5 both show a
# wider gap across each group's reservoir lamp. The right half is the flown
# panorama's spacing between EVAP HEAT (-4.1) and CABIN FAN (113.6) held at
# their sheet positions; the left half, which the panorama does not show, is
# Static #5's spacing between SUIT FAN (-118.8) and EVAP HEAT. Was (-90.2,
# -61.7, -32.8, -4.1, 25.9, 54.7, 84.4, 113.6).
const UPPER_TOGGLES_MM := [Vector2(-88.4, 437.6), Vector2(-55.5, 438.6), Vector2(-28.2, 439.0),
	Vector2(-4.1, 439.8), Vector2(22.0, 440.2), Vector2(50.1, 441.0), Vector2(87.4, 441.8),
	Vector2(113.6, 442.4)]
# PRIMARY PUMP A / RES LO / PUMP B, EVAP PRESS, SECONDARY PUMP A / RES LO / PUMP B.
# Both photos put the PUMP A and PUMP B lamps over their toggles with RES LO
# midway, so the lamps move with them: SECONDARY as measured on the flown
# panorama, PRIMARY over the re-spaced toggles. Was x (-93.4, -76.8, -60.4,
# -4.8, 51.9, 68.2, 84.5).
const UPPER_LAMPS_MM := [Vector2(-88.4, 470.3), Vector2(-71.9, 470.3), Vector2(-55.5, 470.3),
	Vector2(-4.8, 472.3), Vector2(51.8, 473.1), Vector2(69.1, 473.1), Vector2(86.7, 473.1)]
# Sheet 3 draws no fasteners on the bank; the subplate keeps four [estimated]
# screws 5 mm inside its corners.
const UPPER_SCREWS_MM := [Vector2(-128.5, 428.5), Vector2(119.3, 428.5),
	Vector2(-128.5, 483.7), Vector2(119.3, 483.7)]
# The HEATERS toggles (ECS O2, FC O2, FC H2) and the PULSE / SQUIB ink were
# authored ~27 mm inboard of and ~14 mm above sheet 3 (direct conversion,
# 0.3263 mm per 300 dpi px from the panel border), while the OAMS / RCS knob
# on the same row sits on its drawing. This re-registers that group only.
const HEATER_ROW_OFFSET := Vector3(0.027, -0.014, 0.0)
# Voice control plate (NO. 1 AUDIO, UHF / HF / KEYING, NO. 2 AUDIO), in mm
# on the sourced face: the direct sheet-3 conversion (0.3263 mm per 300 dpi
# px from the panel border). The atlas generator carries the same numbers.
const AUDIO_TOP_MM := 196.3
const AUDIO_BOTTOM_MM := 36.6
# Left and right edge of each strip (drawn dividers at -36.5 and 6.7 mm).
const AUDIO_STRIPS_MM := [Vector2(-93.4, -36.5), Vector2(-36.5, 6.7), Vector2(6.7, 61.9)]
const AUDIO_MODE_KNOBS_MM := [Vector2(-63.8, 169.9), Vector2(30.5, 171.3)]
# The drawn MODE knob disc: 97 px across at 600 dpi, 15.8 mm, on sheet 3.
const AUDIO_MODE_KNOB_RADIUS := 0.0079
# Thumbwheel pairs: NO. 1 UHF / INT / HF, NO. 2 UHF / INT / HF, then the
# centre strip's UHF and HF squelch wheels.
const AUDIO_WHEELS_MM := [Vector2(-63.4, 132.6), Vector2(-63.4, 110.0), Vector2(-62.3, 87.7),
	Vector2(31.4, 134.6), Vector2(31.8, 112.4), Vector2(32.5, 89.9),
	Vector2(-15.7, 175.4), Vector2(-14.6, 117.8)]
# Passive HF (ADPT / RNTY) and KEYING toggles; UHF is the live UhfSel.
const AUDIO_TOGGLES_MM := [Vector2(-14.2, 91.0), Vector2(-13.1, 57.0)]
const AUDIO_SCREWS_MM := [Vector2(-90.1, 189.7), Vector2(55.9, 192.7),
	Vector2(-87.0, 40.2), Vector2(58.4, 41.8)]
# BEACON CONTROL / TM CONTROL / TAPE PLYBK-ANT SEL-HF ANT bank, same
# conversion: the three boxes (x 63.0 to 141.0 mm). Its nine toggles are
# drawn, inert controls in controls.csv (Beacon*, Tm*, TapePlybk, AntSel,
# HfAnt) at their measured centres; the atlas ink letters their legends.
const TELEMETRY_BOXES_MM := [Rect2(63.0, 151.3, 78.0, 47.4), Rect2(63.0, 102.8, 78.0, 47.2),
	Rect2(63.0, 54.5, 78.0, 48.3)]
const COLOURS := [Color(0.37, 0.39, 0.36), Color(0.055, 0.058, 0.055),
	Color(0.012, 0.015, 0.013), Color(0.56, 0.55, 0.48),
	Color(0.24, 0.085, 0.018), Color(0.42, 0.14, 0.045), Color(0.54, 0.56, 0.53)]
var _surfaces: Array[SurfaceTool] = []
var _ink: SurfaceTool
var _placement_offset := Vector3.ZERO
# Coordinates below are authored on the original 0.36 x 0.726 m face and
# mapped by CabinPanelStructure.centre_face() onto the sourced extent.
# Panel-scale pieces (strips, cases, decals) scale with the face; hardware
# (toggles, lamps, knobs, screws) moves with its anchor but keeps its size.
var _anchor: Variant = null


static func build(cabin: Node3D) -> void:
	var b := CabinCentreEquipment.new()
	b._build(cabin.panel_node("CentreInstrumentPanel"))


func _map(v: Vector3) -> Vector3:
	if _anchor == null:
		var m := CabinPanelStructure.centre_face(Vector2(v.x, v.y))
		return Vector3(m.x, m.y, v.z)
	var anchor: Vector2 = _anchor
	var moved := CabinPanelStructure.centre_face(anchor) - anchor
	return v + Vector3(moved.x, moved.y, 0.0)


func _with_anchor(anchor: Vector2, build: Callable) -> void:
	var previous: Variant = _anchor
	_anchor = anchor
	build.call()
	_anchor = previous


func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ink := false) -> void:
	var mapped := [_map(a), _map(b), _map(c)]
	var normal: Vector3 = (mapped[2] - mapped[0]).cross(mapped[1] - mapped[0]).normalized()
	for i in 3:
		var v: Vector3 = [a, b, c][i]
		surface.set_normal(normal)
		if ink:
			surface.set_uv(Vector2((v.x + 0.18) / 0.36, (0.55 - v.y) / 0.78))
		# Evaluate ink UVs in the original source plane before mapping and
		# moving the bank, so its labels remain registered to their hardware.
		surface.add_vertex(mapped[i] + _placement_offset)


func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ink := false) -> void:
	_triangle(surface, a, b, c, ink)
	_triangle(surface, a, c, d, ink)


func _box(p: Vector3, size: Vector3, material: int) -> void:
	var a := p - size / 2.0
	var b := p + size / 2.0
	var s := _surfaces[material]
	_quad(s, Vector3(a.x,a.y,b.z), Vector3(a.x,b.y,b.z), Vector3(b.x,b.y,b.z), Vector3(b.x,a.y,b.z))
	_quad(s, Vector3(b.x,a.y,a.z), Vector3(b.x,b.y,a.z), Vector3(a.x,b.y,a.z), Vector3(a.x,a.y,a.z))
	_quad(s, Vector3(a.x,a.y,a.z), Vector3(a.x,b.y,a.z), Vector3(a.x,b.y,b.z), Vector3(a.x,a.y,b.z))
	_quad(s, Vector3(b.x,a.y,b.z), Vector3(b.x,b.y,b.z), Vector3(b.x,b.y,a.z), Vector3(b.x,a.y,a.z))
	_quad(s, Vector3(a.x,b.y,b.z), Vector3(a.x,b.y,a.z), Vector3(b.x,b.y,a.z), Vector3(b.x,b.y,b.z))
	_quad(s, Vector3(a.x,a.y,a.z), Vector3(a.x,a.y,b.z), Vector3(b.x,a.y,b.z), Vector3(b.x,a.y,a.z))


func _cylinder(p: Vector3, radius: float, depth: float, material: int, segments := 12) -> void:
	var s := _surfaces[material]
	for i in range(segments):
		var a := TAU * i / segments
		var b := TAU * (i + 1) / segments
		var va := p + Vector3(cos(a) * radius, sin(a) * radius, depth / 2)
		var vb := p + Vector3(cos(b) * radius, sin(b) * radius, depth / 2)
		_triangle(s, p + Vector3(0,0,depth/2), vb, va)
		_quad(s, va, vb, vb - Vector3(0,0,depth), va - Vector3(0,0,depth))


func _turned(p: Vector3, rings: Array[Vector2], material: int, segments := 12, flute := 0.0, cap := true) -> void:
	# Radius/depth sections give collars, bevels and lenses distinct silhouettes.
	# Alternating radii model barrel ribs without separate tiny rib meshes.
	var s := _surfaces[material]
	for j in range(rings.size() - 1):
		for i in range(segments):
			var angle_a := TAU * i / segments
			var angle_b := TAU * (i + 1) / segments
			var rib_a := flute if i % 2 == 1 else 0.0
			var rib_b := flute if (i + 1) % 2 == 1 else 0.0
			var a := p + Vector3(cos(angle_a) * (rings[j].x - rib_a), sin(angle_a) * (rings[j].x - rib_a), rings[j].y)
			var b := p + Vector3(cos(angle_b) * (rings[j].x - rib_b), sin(angle_b) * (rings[j].x - rib_b), rings[j].y)
			if rings[j + 1].x == 0.0:
				_triangle(s, a, p + Vector3(0, 0, rings[j + 1].y), b)
			else:
				var c := p + Vector3(cos(angle_a) * (rings[j + 1].x - rib_a), sin(angle_a) * (rings[j + 1].x - rib_a), rings[j + 1].y)
				var d := p + Vector3(cos(angle_b) * (rings[j + 1].x - rib_b), sin(angle_b) * (rings[j + 1].x - rib_b), rings[j + 1].y)
				_quad(s, a, c, d, b)
	var last := rings[-1]
	if cap and last.x > 0.0:
		for i in range(segments):
			var angle_a := TAU * i / segments
			var angle_b := TAU * (i + 1) / segments
			var radius_a := last.x - (flute if i % 2 == 1 else 0.0)
			var radius_b := last.x - (flute if (i + 1) % 2 == 1 else 0.0)
			_triangle(s, p + Vector3(0, 0, last.y),
				p + Vector3(cos(angle_b) * radius_b, sin(angle_b) * radius_b, last.y),
				p + Vector3(cos(angle_a) * radius_a, sin(angle_a) * radius_a, last.y))


func _chamfer_outline(size: Vector2, corner: float) -> PackedVector2Array:
	var h := size / 2.0
	return PackedVector2Array([Vector2(-h.x + corner, -h.y), Vector2(-h.x, -h.y + corner),
		Vector2(-h.x, h.y - corner), Vector2(-h.x + corner, h.y),
		Vector2(h.x - corner, h.y), Vector2(h.x, h.y - corner),
		Vector2(h.x, -h.y + corner), Vector2(h.x - corner, -h.y)])


func _outline_join(p: Vector3, a: PackedVector2Array, az: float, b: PackedVector2Array, bz: float, material: int) -> void:
	for i in range(a.size()):
		var next := (i + 1) % a.size()
		_quad(_surfaces[material], p + Vector3(a[i].x, a[i].y, az),
			p + Vector3(a[next].x, a[next].y, az), p + Vector3(b[next].x, b[next].y, bz),
			p + Vector3(b[i].x, b[i].y, bz))


func _decal(center: Vector2, size: Vector2, z: float) -> void:
	var a := center - size/2
	var b := center + size/2
	_quad(_ink, Vector3(a.x,a.y,z), Vector3(a.x,b.y,z), Vector3(b.x,b.y,z), Vector3(b.x,a.y,z), true)


func _screw(x: float, y: float, z: float, crossed := true) -> void:
	_with_anchor(Vector2(x, y), _screw_at.bind(x, y, z, crossed))


func _screw_at(x: float, y: float, z: float, crossed := true) -> void:
	_turned(Vector3(x, y, z), [Vector2(0.0027, -0.0009),
		Vector2(0.0031, 0.0002), Vector2(0.0026, 0.0009)], 6, 8)
	# Source fasteners show dark slot/cross recesses, not unreadable bright dots.
	# Inset-colour faces stay within the original head radius and depth budget.
	var front := z + 0.00091
	_quad(_surfaces[1], Vector3(x-0.0022,y-0.0004,front), Vector3(x-0.0022,y+0.0004,front),
		Vector3(x+0.0022,y+0.0004,front), Vector3(x+0.0022,y-0.0004,front))
	if crossed:
		_quad(_surfaces[1], Vector3(x-0.0004,y-0.0018,front), Vector3(x-0.0004,y+0.0018,front),
			Vector3(x+0.0004,y+0.0018,front), Vector3(x+0.0004,y-0.0018,front))


func _case(center: Vector2, size: Vector2, face_material := 2) -> void:
	# The NASM cases have a continuous chamfered rim around a recessed well.
	# All rings stay within the previous case width/height and 19.5 mm rim depth.
	var p := Vector3(center.x, center.y, 0)
	var outer := _chamfer_outline(size, 0.003)
	var lip := _chamfer_outline(size - Vector2.ONE * 0.0015, 0.0025)
	var inner := _chamfer_outline(size - Vector2.ONE * 0.0065, 0.0015)
	var well := _chamfer_outline(size - Vector2(0.008,0.009), 0.001)
	_outline_join(p, outer, 0.0, outer, 0.0165, 1)
	_outline_join(p, outer, 0.0165, lip, 0.0195, 1)
	_outline_join(p, lip, 0.0195, inner, 0.0195, 1)
	_outline_join(p, inner, 0.0195, well, 0.015, 1)
	_box(Vector3(center.x,center.y,0.0145),Vector3(size.x-0.008,size.y-0.009,0.001),face_material)
	for sx in [-1.0,1.0]:
		for sy in [-1.0,1.0]:
			_screw(center.x+sx*(size.x/2-0.0035),center.y+sy*(size.y/2-0.0035),0.020)
	_decal(center,size-Vector2(0.009,0.009),0.0153)


## Authoring-plane point for a position in mm on the sourced face (the
## inverse of CabinPanelStructure.centre_face()).
func _src(mm: Vector2) -> Vector2:
	var m := mm / 1000.0
	return Vector2(m.x / CabinPanelStructure.CENTRE_SCALE.x, CabinPanelStructure.CENTRE_TOP
		- (CabinPanelStructure.CENTRE_TOP - m.y) / CabinPanelStructure.CENTRE_SCALE.y)


## Authoring-plane point for an upper-bank position given in final face mm:
## undoes the group's UPPER_BANK_OFFSET.y translation.
func _src_upper(mm: Vector2) -> Vector2:
	return _src(mm - Vector2(0.0, UPPER_BANK_OFFSET.y * 1000.0))


func _src_size(mm: Vector2) -> Vector2:
	return mm / 1000.0 / CabinPanelStructure.CENTRE_SCALE


## A drawn thumbwheel window (27.5 x 12 mm) with its two wheels and ribs.
func _wheel_pair(centre_mm: Vector2) -> void:
	var c := _src(centre_mm)
	var bezel := _src_size(Vector2(27.5, 12.0))
	_box(Vector3(c.x,c.y,0.008),Vector3(bezel.x,bezel.y,0.012),1)
	var wheel := _src_size(Vector2(11.0, 10.0))
	var rib := _src_size(Vector2(11.0, 0.8))
	for dx in [-6.5, 6.5]:
		var w := _src(centre_mm + Vector2(dx, 0.0))
		_box(Vector3(w.x,w.y,0.0145),Vector3(wheel.x,wheel.y,0.001),2)
		for dy in [-3.3, 3.3]:
			var r := _src(centre_mm + Vector2(dx, dy))
			_box(Vector3(r.x,r.y,0.016),Vector3(rib.x,rib.y,0.002),6)


func _toggle(x: float, y: float) -> void:
	_with_anchor(Vector2(x, y), _toggle_at.bind(x, y))


func _toggle_at(x: float, y: float) -> void:
	# Beveled hex mounting nut, orange insulating collar and rounded metal tip.
	_turned(Vector3(x,y,0), [Vector2(0.0068,0.0045), Vector2(0.0074,0.0052),
		Vector2(0.0074,0.0088), Vector2(0.0068,0.0095)], 6, 6)
	_cylinder(Vector3(x,y,0.010),0.0052,0.002,5)
	_cylinder(Vector3(x,y,0.015),0.0028,0.010,6,8)
	var p := Vector3(x,y+0.003,0)
	var outline := _chamfer_outline(Vector2(0.0045,0.010),0.0018)
	var end := _chamfer_outline(Vector2(0.0031,0.0086),0.0012)
	_outline_join(p,end,0.0175,outline,0.0182,6)
	_outline_join(p,outline,0.0182,outline,0.0218,6)
	_outline_join(p,outline,0.0218,end,0.0225,6)
	for i in range(1,end.size()-1):
		_triangle(_surfaces[6],p+Vector3(end[0].x,end[0].y,0.0225),
			p+Vector3(end[i].x,end[i].y,0.0225),p+Vector3(end[i+1].x,end[i+1].y,0.0225))


func _lamp(x: float, y: float) -> void:
	_with_anchor(Vector2(x, y), _lamp_at.bind(x, y))


func _lamp_at(x: float, y: float) -> void:
	# Photo-fit hardware relief; existing 8 mm radius / 24 mm projection retained.
	# The amber dome is dark, opaque and non-emissive: no new indication state.
	var p := Vector3(x,y,0)
	_turned(p,[Vector2(0.0073,0.002),Vector2(0.008,0.003),Vector2(0.0073,0.0045)],6,12,0.0,false)
	_turned(p,[Vector2(0.0069,0.004),Vector2(0.0078,0.005),Vector2(0.0078,0.018)],1,24,0.00055,false)
	_turned(p,[Vector2(0.0078,0.0175),Vector2(0.008,0.019),Vector2(0.008,0.021),
		Vector2(0.0071,0.022)],1,12,0.0,true)
	_turned(p,[Vector2(0.0058,0.0221),Vector2(0.0050,0.0231),
		Vector2(0.0030,0.0238),Vector2(0.0,0.024)],4,12)


func _knob(x: float, y: float, radius := 0.011) -> void:
	_with_anchor(Vector2(x, y), _knob_at.bind(x, y, radius))


func _knob_at(x: float, y: float, radius := 0.011) -> void:
	_cylinder(Vector3(x,y,0.010),radius,0.012,1,16)
	_box(Vector3(x,y,0.019),Vector3(0.004,radius*1.65,0.006),1)
	_box(Vector3(x,y+radius*0.55,0.023),Vector3(0.0013,0.004,0.0006),3)


func _build(panel: Node3D) -> void:
	for index in range(COLOURS.size()):
		var color: Color = COLOURS[index]
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.72
		# Qualitative NASM photo fits only, not measured optical properties.
		# Opaque, unpowered lenses and bare fasteners read smoother than paint.
		if index == 4:
			material.roughness = 0.28
		elif index == 6:
			material.roughness = 0.36
		material.metallic = 0.6 if color == COLOURS[6] else 0.0
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		s.set_material(material)
		_surfaces.append(s)
	_ink = SurfaceTool.new()
	_ink.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ink_mat := StandardMaterial3D.new()
	ink_mat.albedo_texture = ART
	ink_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	ink_mat.alpha_scissor_threshold = 0.2
	ink_mat.roughness = 0.85
	ink_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ink.set_material(ink_mat)
	# Upper environmental bank, two pump/reservoir groups and central EVAP
	# lamp, at the sheet-3 positions (UPPER_*_MM). SUIT FAN is the live
	# SuitFanSel control (controls.csv z_mm).
	_placement_offset = UPPER_BANK_OFFSET
	var bank := _src_upper(UPPER_BANK_BOX_MM.get_center())
	var bank_size := _src_size(UPPER_BANK_BOX_MM.size)
	_box(Vector3(bank.x,bank.y,0.002),Vector3(bank_size.x,bank_size.y,0.004),0)
	_decal(bank,bank_size-Vector2(0.002,0.002),0.0045)
	for toggle: Vector2 in UPPER_TOGGLES_MM:
		var t := _src_upper(toggle)
		_toggle(t.x,t.y)
	for lamp: Vector2 in UPPER_LAMPS_MM:
		var l := _src_upper(lamp)
		_lamp(l.x,l.y)
	for screw: Vector2 in UPPER_SCREWS_MM:
		var f := _src_upper(screw)
		_screw(f.x,f.y,0.005)
	_placement_offset = Vector3.ZERO
	for x in [-0.088,-0.015,0.058]:
		_case(Vector2(x,0.348),Vector2(0.058,0.118))
	for y in [0.388,0.351,0.314]:
		_box(Vector3(0.136,y,0.005),Vector3(0.06,0.03,0.010),0)
		_decal(Vector2(0.136,y),Vector2(0.057,0.027),0.0105)
		_screw(0.110,y,0.011,false)
		_screw(0.162,y,0.011,false)
	_case(Vector2(-0.077,0.200),Vector2(0.064,0.170))
	_case(Vector2(0.025,0.200),Vector2(0.113,0.170),3)
	# Knurled checklist advance wheels, paper intentionally blank.
	for y in [0.135,0.265]:
		_with_anchor(Vector2(0.079,y), _cylinder.bind(Vector3(0.079,y,0.020),0.006,0.009,0))
	# Right-hand PROP opening is occupied by live OamsQty's vertical face.
	# HEATERS toggles and their ink (with PULSE / SQUIB) move as one group.
	# OAMS REG PULSE/SQUIB (authored x=0.040) is the live OamsReg control at
	# its drawn position; its toggle draws its own fixed channel guard.
	_placement_offset = HEATER_ROW_OFFSET
	for x in [-0.089,-0.049,-0.009]:
		_toggle(x,0.099)
	_decal(Vector2(-0.03,0.097),Vector2(0.18,0.052),0.002)
	_placement_offset = Vector3.ZERO
	_knob(0.128,0.083,0.015)
	_decal(Vector2(0.11,0.097),Vector2(0.10,0.052),0.002)
	# NO. 1 AUDIO / UHF-HF-KEYING / NO. 2 AUDIO plate, laid out from the
	# sheet-3 conversion (AUDIO_* in mm on the sourced face) and mapped back
	# to the authoring plane, so hardware, decals and the atlas ink
	# (tools/art/build_centre_equipment_art.py, same numbers) stay registered.
	# No fabricated wheel values. The live UhfSel takes the UHF toggle.
	var plate_y := (AUDIO_TOP_MM + AUDIO_BOTTOM_MM) / 2.0
	for strip: Vector2 in AUDIO_STRIPS_MM:
		var c := _src(Vector2((strip.x + strip.y) / 2.0, plate_y))
		var size := _src_size(Vector2(strip.y - strip.x, AUDIO_TOP_MM - AUDIO_BOTTOM_MM))
		_box(Vector3(c.x,c.y,0.002),Vector3(size.x,size.y,0.004),0)
		_decal(c,size-Vector2(0.001,0.001),0.0045)
	for knob: Vector2 in AUDIO_MODE_KNOBS_MM:
		var k := _src(knob)
		_knob(k.x,k.y,AUDIO_MODE_KNOB_RADIUS)
	for wheels: Vector2 in AUDIO_WHEELS_MM:
		_wheel_pair(wheels)
	for toggle: Vector2 in AUDIO_TOGGLES_MM:
		var t := _src(toggle)
		_toggle(t.x,t.y)
	for screw: Vector2 in AUDIO_SCREWS_MM:
		var f := _src(screw)
		_screw(f.x,f.y,0.005)
	# BEACON / TM / TAPE bank from the sheet-3 conversion (TELEMETRY_*); its
	# nine toggles are the drawn, inert controls placed over this art.
	for box: Rect2 in TELEMETRY_BOXES_MM:
		var c := _src(box.get_center())
		var size := _src_size(box.size)
		_box(Vector3(c.x,c.y,0.002),Vector3(size.x,size.y,0.004),0)
		_decal(c,size-Vector2(0.001,0.001),0.0045)
	var mesh := ArrayMesh.new()
	for s in _surfaces:
		s.index()
		s.commit(mesh)
	_ink.index()
	_ink.commit(mesh)
	var detail := MeshInstance3D.new()
	detail.name = "CentreEquipment"
	detail.mesh = mesh
	detail.set_meta("visual_only",true)
	detail.set_meta("source","SC-4 Fig.3-5 sheet3 p3-23; NASM A19670209000 cube face")
	detail.set_meta("confidence","D")
	panel.add_child(detail)
