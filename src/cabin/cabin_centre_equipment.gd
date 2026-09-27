## SC-4 Fig.3-5 sheet3 / NASM cube-face equipment silhouettes.
## Passive equipment only: no collision, bus bindings, or invented readings.
## OamsQty, UhfSel, SuitFanSel and OamsReg are live data-driven controls
## placed over this art.
class_name CabinCentreEquipment
extends RefCounted

const ART := preload("res://assets/textures/cockpit/centre_equipment.svg")
# Provisional projecting header below the formed hatch return. Source drawing
# coordinates and their artwork stay unchanged; only this entire group moves.
const UPPER_BANK_OFFSET := Vector3(0.0, -0.020, 0.060)
# The HEATERS toggles (ECS O2, FC O2, FC H2) and the PULSE / SQUIB ink were
# authored ~27 mm inboard of and ~14 mm above sheet 3 (direct conversion,
# 0.3263 mm per 300 dpi px from the panel border), while the OAMS / RCS knob
# on the same row sits on its drawing. This re-registers that group only.
const HEATER_ROW_OFFSET := Vector3(0.027, -0.014, 0.0)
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
	# Upper environmental bank, two pump/reservoir groups and central EVAP lamp.
	_placement_offset = UPPER_BANK_OFFSET
	_box(Vector3(0,0.473,0.002),Vector3(0.327,0.085,0.004),0)
	_decal(Vector2(0,0.473),Vector2(0.325,0.083),0.0045)
	# SUIT FAN (x=-0.149) is the live SuitFanSel control (controls.csv z_mm).
	for x in [-0.111,-0.072,-0.034,0.001,0.036,0.073,0.111,0.148]:
		_toggle(x,0.451)
	for x in [-0.111,-0.091,-0.072,0.0,0.073,0.092,0.111]:
		_lamp(x,0.492)
	for x in [-0.157,0.157]:
		for y in [0.437,0.509]:
			_screw(x,y,0.005)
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
	# Twin AUDIO strips, each with its MODE selector (UHF/INT/HF/HF DT).
	for x in [-0.073,0.053]:
		_box(Vector3(x,-0.065,0.002),Vector3(0.070,0.249,0.004),0)
		_decal(Vector2(x,-0.065),Vector2(0.069,0.248),0.0045)
		_knob(x,0.012)
		for y in [-0.039,-0.085,-0.131]:
			_box(Vector3(x,y,0.008),Vector3(0.052,0.018,0.012),1)
			for dx in [-0.018,0.0,0.018]:
				_box(Vector3(x+dx,y,0.0145),Vector3(0.012,0.012,0.001),2)
				for dy in [-0.005,0.005]:
					_box(Vector3(x+dx,y+dy,0.016),Vector3(0.012,0.001,0.002),6)
	# UHF / HF / KEYING centre strip, deliberately no fabricated wheel values.
	# The live UhfSel toggle (NO.1/OFF/NO.2) takes the UHF toggle at y 0.028.
	_box(Vector3(-0.010,-0.065,0.002),Vector3(0.046,0.249,0.004),0)
	_decal(Vector2(-0.010,-0.065),Vector2(0.045,0.248),0.0045)
	for y in [-0.024,-0.074]:
		_toggle(-0.010,y)
	_knob(-0.010,-0.140)
	for y in [0.027,-0.050,-0.128]:
		_box(Vector3(0.134,y,0.002),Vector3(0.071,0.070,0.004),0)
		_decal(Vector2(0.134,y),Vector2(0.070,0.069),0.0045)
		for x in [0.111,0.134,0.157]:
			_toggle(x,y-0.010)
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
