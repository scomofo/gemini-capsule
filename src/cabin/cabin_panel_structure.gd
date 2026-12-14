## Native photo-fit fascia, NASM A19670209000 and SEDR 300 Fig. 3-5 sheet 3.
## Topology is source supported; dimensions/profile vertices are provisional.
## These profiles replace the older uniform rectangular GLB scaffold at runtime.
class_name CabinPanelStructure
extends RefCounted

const DEPTH := 0.055
# Centre panel extent (register D5, reference/incoming/sc4/cabin/
# REQUIRED_DIMENSIONS_REGISTER_v2.md). SEDR 300 Fig. 3-5 sheet 3 draws the
# S/C 4 centre panel as an orthographic front view whose outer border is
# 904 x 1450 px at 300 dpi (tools/measure_sedr_centre_panel.py). The width is
# the register's two-method 0.295 +/- 0.025 m; the height follows from the
# sheet's aspect ratio. The face layout was first fitted at 0.36 x 0.726 m
# (CENTRE_AUTHORED); centre_face() maps that authoring plane onto the sourced
# extent, keeping the top edge under the hatch header. Vertical position is
# still an estimate: the sheets do not encode installed positions.
const CENTRE_SHEET_PX := Vector2(904.0, 1450.0)
const CENTRE_WIDTH := 0.295
const CENTRE_EXTENT := Vector2(CENTRE_WIDTH, CENTRE_WIDTH * CENTRE_SHEET_PX.y / CENTRE_SHEET_PX.x)
const CENTRE_AUTHORED := Vector2(0.36, 0.726)
const CENTRE_TOP := 0.496
const CENTRE_SCALE := Vector2(CENTRE_EXTENT.x / CENTRE_AUTHORED.x,
	CENTRE_EXTENT.y / CENTRE_AUTHORED.y)
# NASM's exposed ECS bank sits on a formed header below the aperture rim.
# The old full-height, deep extrusion crossed the closed hatch leaves.
# These are provisional fit dimensions, not a spacecraft section drawing,
# authored in the 0.36 x 0.726 m plane and mapped like the rest of the face.
const CENTRE_HEADER_START := CENTRE_TOP - (CENTRE_TOP - 0.4075) * CENTRE_SCALE.y
const CENTRE_HEADER_FACE := CENTRE_TOP - (CENTRE_TOP - 0.4105) * CENTRE_SCALE.y
const CENTRE_HEADER_TOP := CENTRE_TOP
const CENTRE_HEADER_STANDOFF := 0.060
const CENTRE_SHOULDER := CENTRE_TOP - (CENTRE_TOP - 0.486) * CENTRE_SCALE.y
const CENTRE_DEEP_END := CENTRE_TOP - (CENTRE_TOP - 0.35) * CENTRE_SCALE.y
const CENTRE_BOTTOM := CENTRE_TOP - CENTRE_EXTENT.y
const CENTRE_BANDS := [CENTRE_BOTTOM, CENTRE_DEEP_END, CENTRE_HEADER_START,
	CENTRE_HEADER_FACE, CENTRE_SHOULDER, CENTRE_HEADER_TOP]

# Pedestal (register D5; SEDR 300 Fig. 3-5 sheet 3, tools/measure_sedr_panels.py).
# At the centre panel's sheet scale (0.295 m / 904 px) the upper pedestal
# panel is 0.294 m wide at its top, tapering to 0.188 m, and 0.218 m tall;
# the separate lower SUIT FLOW / REPRESS panel below it is 0.185 -> 0.123 m
# wide and 0.109 m tall. The pedestal controls were authored on a
# 0.30 x 0.34 m plate tapering to 0.24 m (PEDESTAL_AUTHORED) and are mapped
# row by row onto the sourced trapezoid by pedestal_face().
const PEDESTAL_BOTTOM_WIDTH := 0.188
const PEDESTAL_AUTHORED := Vector2(0.30, 0.34)
const PEDESTAL_AUTHORED_BOTTOM_WIDTH := 0.24
const PEDESTAL_LOWER_TOP_WIDTH := 0.185
const PEDESTAL_LOWER_BOTTOM_WIDTH := 0.123
const PEDESTAL_LOWER_HEIGHT := 0.109
const PEDESTAL_LOWER_GAP := 0.008

# Instrument wings (register D5; SEDR 300 Fig. 3-5 sheet 3). Each wing is
# drawn rotated on the page; it is read in a frame rotated back by
# COMMAND_WING_ROTATION / PILOT_WING_ROTATION (crops (300, 800, 1750, 2450)
# and (2550, 800, 4000, 2450), PIL rotate with expand). Frame pixels convert
# at the sheet scale, anchored at each wing's inboard-bottom corner:
# +/-0.164 m, -0.20 m in wing-local coordinates (inboard is +X on the left
# wing). The datum wing centre puts that corner 16 mm below the centre
# panel's bottom edge, as sheet 3 and Fig. 3-1 draw it (2026-09-27; it was
# 0.156 m below, left over from the taller pre-2026-09-24 centre face).
const SHEET_SCALE := 0.295 / 904.0
const COMMAND_WING_ROTATION := -15.0
const PILOT_WING_ROTATION := 11.4
const COMMAND_WING_ANCHOR := Vector2(1500, 1478)
const PILOT_WING_ANCHOR := Vector2(270, 1405)
const WING_ANCHOR_M := Vector2(0.164, -0.20)
# Drawn borders in frame pixels: bottom edge, inboard edge along the hatch
# actuator rod, the raised ABORT section, and the outboard shoulder.
const COMMAND_WING_BORDER := [Vector2(345, 1475), Vector2(1500, 1480), Vector2(1690, 455),
	Vector2(1330, 435), Vector2(1000, 580), Vector2(620, 640), Vector2(610, 725),
	Vector2(460, 750), Vector2(345, 880)]
const PILOT_WING_BORDER := [Vector2(270, 1405), Vector2(1395, 1405), Vector2(1400, 845),
	Vector2(1350, 730), Vector2(1135, 645), Vector2(1125, 555), Vector2(725, 500),
	Vector2(560, 400), Vector2(430, 355), Vector2(60, 355)]

# Side switch/circuit breaker panels (SEDR 300 Fig. 3-5 sheet 4). Each is one
# plate whose drawn frame, read at 600 dpi and fitted to the plate frame
# through the lever centres (0.3266 / 0.3275 mm per 300 dpi px against the
# 0.3263 sheet scale), is 332 x 222-192 mm (left) and 331 x 220-195 mm
# (right). The model uses their mean for both, mirrored: bottom edge along
# the rows, square ends, and a top edge that drops SIDE_TAPER from the aft
# end to the forward end. The bottom edge is parallel to the rows and the
# rows themselves do not converge, so the taper is drawn, not perspective.
const SIDE_LENGTH := 0.331
const SIDE_AFT_HEIGHT := 0.221
const SIDE_TAPER := 0.027
# The sidewall sill the side plate is seated on: SIDE_SILL_MARGIN proud of
# the plate outline, from SIDE_SILL_FRONT to SIDE_SILL_BACK behind the face
# (was one 0.49 x 0.52 m box behind the old CB and switch plates).
const SIDE_SILL_MARGIN := 0.020
const SIDE_SILL_FRONT := -0.005
const SIDE_SILL_BACK := -0.050


## Command pilot wing (LeftInstrumentPanel): sheet 3 frame pixel -> local m.
static func command_wing_point(px: Vector2) -> Vector2:
	return WING_ANCHOR_M + Vector2(px.x - COMMAND_WING_ANCHOR.x, COMMAND_WING_ANCHOR.y - px.y) * SHEET_SCALE


## Second astronaut's wing (RightInstrumentPanel): inboard is -X.
static func pilot_wing_point(px: Vector2) -> Vector2:
	return Vector2(-WING_ANCHOR_M.x, WING_ANCHOR_M.y) \
		+ Vector2(px.x - PILOT_WING_ANCHOR.x, PILOT_WING_ANCHOR.y - px.y) * SHEET_SCALE


static func _wing_outline(border: Array, pilot: bool) -> PackedVector2Array:
	var points := PackedVector2Array()
	for px in border:
		points.append(pilot_wing_point(px) if pilot else command_wing_point(px))
	if Geometry2D.is_polygon_clockwise(points):
		points.reverse()
	return points


## Side switch/CB plate outline. Plate +x is forward on the left wall
## (toe +69.5) and aft on the right wall (toe -69.5); the tall end is aft.
static func side_outline(aft_sign: float) -> PackedVector2Array:
	var hx := SIDE_LENGTH / 2.0
	var hy := SIDE_AFT_HEIGHT / 2.0
	return PackedVector2Array([Vector2(-hx, -hy), Vector2(hx, -hy),
		Vector2(hx, hy - (SIDE_TAPER if aft_sign < 0.0 else 0.0)),
		Vector2(-hx, hy - (SIDE_TAPER if aft_sign > 0.0 else 0.0))])


## Map a point authored on the original 0.30 x 0.34 m pedestal onto a
## pedestal of [param size] whose width tapers to PEDESTAL_BOTTOM_WIDTH.
static func pedestal_face(p: Vector2, size: Vector2) -> Vector2:
	var t := clampf((p.y + PEDESTAL_AUTHORED.y / 2.0) / PEDESTAL_AUTHORED.y, 0.0, 1.0)
	var authored_half := lerpf(PEDESTAL_AUTHORED_BOTTOM_WIDTH, PEDESTAL_AUTHORED.x, t) / 2.0
	var half := lerpf(PEDESTAL_BOTTOM_WIDTH, size.x, t) / 2.0
	return Vector2(p.x * half / authored_half, -size.y / 2.0 + t * size.y)


## Map a point authored on the original 0.36 x 0.726 m centre face onto the
## sourced extent (see CENTRE_EXTENT).
static func centre_face(p: Vector2) -> Vector2:
	return Vector2(p.x * CENTRE_SCALE.x, CENTRE_TOP - (CENTRE_TOP - p.y) * CENTRE_SCALE.y)


static func outline(p: Dictionary) -> PackedVector2Array:
	var half: Vector2 = p["size"] / 2.0
	match str(p["name"]):
		"LeftInstrumentPanel":
			return _wing_outline(COMMAND_WING_BORDER, false)
		"RightInstrumentPanel":
			return _wing_outline(PILOT_WING_BORDER, true)
		"CentreInstrumentPanel":
			var w := CENTRE_EXTENT.x / 2.0
			var top_w := centre_face(Vector2(0.17, 0.0)).x
			return PackedVector2Array([Vector2(-w, CENTRE_BOTTOM), Vector2(w, CENTRE_BOTTOM),
				Vector2(w, CENTRE_SHOULDER), Vector2(top_w, CENTRE_HEADER_TOP),
				Vector2(-top_w, CENTRE_HEADER_TOP), Vector2(-w, CENTRE_SHOULDER)])
		"OverheadPanel":
			return CabinOverheadEquipment.outline()
		"LeftCircuitBreakerPanel":
			return side_outline(-1.0)
		"RightCircuitBreakerPanel":
			return side_outline(1.0)
		"Pedestal":
			var bottom := PEDESTAL_BOTTOM_WIDTH / 2.0
			return PackedVector2Array([Vector2(-bottom, -half.y),
				Vector2(bottom, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)])
	return PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(half.x, half.y), Vector2(-half.x, half.y)])


static func contains(p: Dictionary, point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, outline(p))


static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Godot's visible winding is clockwise. Supply flat normals explicitly.
	var normal := (c - a).cross(b - a).normalized()
	# Preserve the 0.5 m tile on the face. On a return, map U along the
	# edge and V along depth so the two sides of the extrusion have distinct UVs.
	var u := Vector3(-normal.y, normal.x, 0.0).normalized()
	if absf(normal.z) > 0.0001:
		u = Vector3.RIGHT.slide(normal).normalized()
	var v := normal.cross(u)
	for point: Vector3 in [a, b, c]:
		st.set_normal(normal)
		st.set_uv(Vector2(point.dot(u), point.dot(v)) * 2.0)
		st.add_vertex(point)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangle(st, a, b, c)
	_triangle(st, a, c, d)


static func _finish(st: SurfaceTool) -> ArrayMesh:
	st.generate_tangents()
	st.index()
	return st.commit()


static func plate_mesh(p: Dictionary) -> ArrayMesh:
	if p["name"] == "CentreInstrumentPanel":
		return _centre_plate_mesh()
	return _prism_mesh(outline(p))


static func _prism_mesh(poly: PackedVector2Array, front: float = 0.0, back: float = -DEPTH) -> ArrayMesh:
	if Geometry2D.is_polygon_clockwise(poly):
		poly = poly.duplicate()
		poly.reverse()
	var indices := Geometry2D.triangulate_polygon(poly)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, indices.size(), 3):
		var a := poly[indices[i]]
		var b := poly[indices[i + 1]]
		var c := poly[indices[i + 2]]
		_triangle(st, Vector3(a.x, a.y, front), Vector3(c.x, c.y, front), Vector3(b.x, b.y, front))
		_triangle(st, Vector3(a.x, a.y, back), Vector3(b.x, b.y, back), Vector3(c.x, c.y, back))
	for i in range(poly.size()):
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		_quad(st, Vector3(a.x, a.y, front), Vector3(b.x, b.y, front),
			Vector3(b.x, b.y, back), Vector3(a.x, a.y, back))
	return _finish(st)


## Keep the lower operational face planar. Only the short ledge above the
## tall meter cases comes cabinward to support the translated ECS subplate.
static func _centre_front_z(y: float) -> float:
	return CENTRE_HEADER_STANDOFF * clampf(
		(y - CENTRE_HEADER_START) / (CENTRE_HEADER_FACE - CENTRE_HEADER_START), 0.0, 1.0)


static func _centre_half_width(y: float) -> float:
	return lerpf(CENTRE_EXTENT.x / 2.0, centre_face(Vector2(0.17, 0.0)).x,
		clampf((y - CENTRE_SHOULDER) / (CENTRE_HEADER_TOP - CENTRE_SHOULDER), 0.0, 1.0))


## Sweep a mitred trim strip around the plate, following every fold of
## the centre header. The open inner side seats against the plate edge.
## Width and depth are presentation estimates. The control plane stays clear.
static func lip_mesh(p: Dictionary, width: float, depth: float) -> ArrayMesh:
	var centre: bool = p["name"] == "CentreInstrumentPanel"
	var path := PackedVector3Array()
	if centre:
		for y: float in CENTRE_BANDS:
			var corner := Vector3(_centre_half_width(y), y, _centre_front_z(y))
			path.append(corner)
			path.insert(0, Vector3(-corner.x, y, corner.z))
	else:
		var poly := outline(p)
		if Geometry2D.is_polygon_clockwise(poly):
			poly.reverse()
		for point in poly:
			path.append(Vector3(point.x, point.y, 0))
	var bevel := minf(depth, width) * 0.5
	var profile := PackedVector2Array([Vector2.ZERO, Vector2(0, depth - bevel),
		Vector2(bevel, depth), Vector2(width - bevel, depth),
		Vector2(width, depth - bevel), Vector2(width, -bevel), Vector2(0, -bevel)])
	var sections: Array[PackedVector3Array] = []
	for i in path.size():
		var before := path[i] - path[i - 1]
		var after := path[(i + 1) % path.size()] - path[i]
		var a := Vector2(before.x, before.y).normalized()
		var b := Vector2(after.x, after.y).normalized()
		# Intersection of the two outward offset lines, per metre of width.
		var miter := Vector2(a.y + b.y, -a.x - b.x) / (1.0 + a.dot(b))
		# Narrow the top return to the trim depth to clear the fixed hatch rims.
		if centre and is_equal_approx(path[i].y, CENTRE_HEADER_TOP):
			miter *= depth / width
		var section := PackedVector3Array()
		for point in profile:
			section.append(path[i] + Vector3(miter.x * point.x, miter.y * point.x, point.y))
		sections.append(section)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in sections.size():
		var a := sections[i]
		var b := sections[(i + 1) % sections.size()]
		for j in profile.size() - 1:
			_quad(st, a[j], b[j], b[j + 1], a[j + 1])
	return _finish(st)


static func _centre_back_z(y: float) -> float:
	# The upper header is a 2 mm face with a further 2 mm returned carrier.
	# A full 55/120 mm extrusion here would pass back through the hatch rim.
	var thickness := lerpf(DEPTH, 0.002,
		clampf((y - CENTRE_DEEP_END) / (CENTRE_HEADER_START - CENTRE_DEEP_END), 0.0, 1.0))
	return _centre_front_z(y) - thickness


static func _centre_carrier_back_z(y: float) -> float:
	var depth := lerpf(0.12, 0.004,
		clampf((y - CENTRE_DEEP_END) / (CENTRE_HEADER_START - CENTRE_DEEP_END), 0.0, 1.0))
	return _centre_front_z(y) - depth


static func _centre_plate_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each horizontal band has its own front/back quads: triangulating the
	# whole outline first would bend the lower face toward the raised header.
	for band in CENTRE_BANDS.size() - 1:
		var lo: float = CENTRE_BANDS[band]
		var hi: float = CENTRE_BANDS[band + 1]
		var wl := _centre_half_width(lo)
		var wh := _centre_half_width(hi)
		var fl := _centre_front_z(lo)
		var fh := _centre_front_z(hi)
		var bl := _centre_back_z(lo)
		var bh := _centre_back_z(hi)
		_quad(st, Vector3(-wl, lo, fl), Vector3(-wh, hi, fh),
			Vector3(wh, hi, fh), Vector3(wl, lo, fl))
		_quad(st, Vector3(-wl, lo, bl), Vector3(wl, lo, bl),
			Vector3(wh, hi, bh), Vector3(-wh, hi, bh))
		_quad(st, Vector3(-wl, lo, fl), Vector3(-wl, lo, bl),
			Vector3(-wh, hi, bh), Vector3(-wh, hi, fh))
		_quad(st, Vector3(wl, lo, bl), Vector3(wl, lo, fl),
			Vector3(wh, hi, fh), Vector3(wh, hi, bh))
	for y: float in [CENTRE_BANDS[0], CENTRE_HEADER_TOP]:
		var w := _centre_half_width(y)
		var front := _centre_front_z(y)
		var back := _centre_back_z(y)
		if y == CENTRE_HEADER_TOP:
			_quad(st, Vector3(-w, y, front), Vector3(-w, y, back), Vector3(w, y, back), Vector3(w, y, front))
		else:
			_quad(st, Vector3(-w, y, back), Vector3(-w, y, front), Vector3(w, y, front), Vector3(w, y, back))
	return _finish(st)


static func _centre_carrier_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for band in CENTRE_BANDS.size() - 1:
		var lo: float = CENTRE_BANDS[band]
		var hi: float = CENTRE_BANDS[band + 1]
		for side in [-1.0, 1.0]:
			var a := Vector3(side * _centre_half_width(lo), lo, _centre_back_z(lo))
			var b := Vector3(side * _centre_half_width(hi), hi, _centre_back_z(hi))
			var c := Vector3(b.x, hi, _centre_carrier_back_z(hi))
			var d := Vector3(a.x, lo, _centre_carrier_back_z(lo))
			if side > 0:
				_quad(st, a, b, c, d)
			else:
				_quad(st, a, d, c, b)
	for y: float in [CENTRE_BANDS[0], CENTRE_HEADER_TOP]:
		var w := _centre_half_width(y)
		var front := _centre_back_z(y)
		var back := _centre_carrier_back_z(y)
		if y == CENTRE_HEADER_TOP:
			_quad(st, Vector3(-w, y, front), Vector3(-w, y, back), Vector3(w, y, back), Vector3(w, y, front))
		else:
			_quad(st, Vector3(-w, y, back), Vector3(-w, y, front), Vector3(w, y, front), Vector3(w, y, back))
	return _finish(st)


static func _mesh(parent: Node3D, mesh_name: String, mesh: Mesh, xf: Transform3D, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = mesh_name
	node.mesh = mesh
	node.transform = xf
	node.material_override = material
	parent.add_child(node)
	return node


static func _box(parent: Node3D, mesh_name: String, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent, mesh_name, mesh, Transform3D(Basis.IDENTITY, pos), material)


static func _bridge(parent: Node3D, mesh_name: String, front_a: Vector3, front_b: Vector3, width_a: float, width_b: float, material: Material) -> void:
	# Centre tower / pedestal / roof joints are actual surfaces, not floating trim.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := front_a + Vector3(-width_a, 0, 0)
	var b := front_a + Vector3(width_a, 0, 0)
	var c := front_b + Vector3(width_b, 0, 0)
	var d := front_b + Vector3(-width_b, 0, 0)
	_quad(st, a, d, c, b)
	_quad(st, a, b, c, d)
	_mesh(parent, mesh_name, _finish(st), Transform3D.IDENTITY, material)


static func build(cabin: Node3D, datum: CabinDatum) -> void:
	var root := Node3D.new()
	root.name = "PanelStructure"
	cabin.add_child(root)
	var metal := CabinMaterials.get_material("panel_face")
	var dark := CabinMaterials.get_material("seat")
	var hatch := CabinMaterials.get_material("hatch")
	var by_name := {}
	for p in datum.panels:
		by_name[p["name"]] = p
		var mount: Transform3D = CabinDatum.panel_transform(p)
		# A deep flange ties each instrument wing to the forward structure.
		# The thin top lip follows the source silhouette and stays outside controls.
		if p["name"] in ["LeftInstrumentPanel", "RightInstrumentPanel", "CentreInstrumentPanel"]:
			if p["name"] == "CentreInstrumentPanel":
				_mesh(root, "CentreInstrumentPanelCarrier", _centre_carrier_mesh(), mount, hatch)
				continue
			var profile := outline(p)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(profile.size()):
				var a := profile[i]
				var b := profile[(i + 1) % profile.size()]
				_quad(st, Vector3(a.x, a.y, -DEPTH), Vector3(b.x, b.y, -DEPTH),
					Vector3(b.x, b.y, -0.12), Vector3(a.x, a.y, -0.12))
			_mesh(root, str(p["name"]) + "Carrier", _finish(st), mount, hatch)
	var centre: Transform3D = CabinDatum.panel_transform(by_name["CentreInstrumentPanel"])
	var overhead: Transform3D = CabinDatum.panel_transform(by_name["OverheadPanel"])
	var pedestal: Transform3D = CabinDatum.panel_transform(by_name["Pedestal"])
	# Meet the overhead's drawn forward (handle-strip) edge, no wider than it.
	var overhead_edge := CabinOverheadEquipment.outline()
	var forward_y := overhead_edge[3].y
	var forward_half := minf(absf(overhead_edge[2].x), absf(overhead_edge[3].x))
	_bridge(root, "TowerToOverhead", centre * Vector3(0, CENTRE_HEADER_TOP, CENTRE_HEADER_STANDOFF),
		overhead * Vector3(0, forward_y, 0.0), _centre_half_width(CENTRE_HEADER_TOP), forward_half, metal)
	var pedestal_size: Vector2 = by_name["Pedestal"]["size"]
	_bridge(root, "TowerToPedestal", centre * Vector3(0, CENTRE_BOTTOM, -0.002),
		pedestal * Vector3(0, pedestal_size.y / 2.0, -0.002), CENTRE_EXTENT.x / 2.0,
		pedestal_size.x / 2.0, metal)
	# Sheet 3's separate lower pedestal panel (SUIT FLOW levers, REPRESS
	# valve) below the control pedestal, in the same plane. Passive plate:
	# its levers and valve are not modelled.
	var lower_top := -pedestal_size.y / 2.0 - PEDESTAL_LOWER_GAP
	var lower := PackedVector2Array([
		Vector2(-PEDESTAL_LOWER_BOTTOM_WIDTH / 2.0, lower_top - PEDESTAL_LOWER_HEIGHT),
		Vector2(PEDESTAL_LOWER_BOTTOM_WIDTH / 2.0, lower_top - PEDESTAL_LOWER_HEIGHT),
		Vector2(PEDESTAL_LOWER_TOP_WIDTH / 2.0, lower_top),
		Vector2(-PEDESTAL_LOWER_TOP_WIDTH / 2.0, lower_top)])
	_mesh(root, "PedestalLowerPanel", _prism_mesh(lower), pedestal, metal)
	# Spine between the two hatch apertures, visible above and behind the tower.
	_box(root, "HatchCentreSpine", Vector3(0.11, 0.07, 0.85), Vector3(0, 0.70, 0.20), hatch)
	# Narrow central console and side walls descend from the pedestal between
	# the legs. Their approximate dimensions are NOT a seat-clearance survey.
	# The console roof must stay below the landing-button faces on the low
	# end of the sloped pedestal; a knee-height box encloses those controls.
	_box(root, "CentreConsole", Vector3(0.20, 0.16, 0.62), Vector3(0, -0.61, -0.03), metal)
	for side in [-1.0, 1.0]:
		var suffix := "L" if side < 0 else "R"
		_box(root, "ConsoleRail" + suffix, Vector3(0.025, 0.025, 0.62), Vector3(side * 0.11, -0.515, -0.03), dark)
		# Low foot-well floor and outboard return close the space beneath each
		# wing without putting a false flat bulkhead across the crew's leg space.
		_box(root, "FootWellFloor" + suffix, Vector3(0.43, 0.035, 0.48), Vector3(side * 0.39, -0.51, -0.59), dark)
		_box(root, "FootWellOuter" + suffix, Vector3(0.045, 0.22, 0.48), Vector3(side * 0.63, -0.385, -0.59), hatch)
	# Sheet 4 and S65-18695 draw each side switch/CB panel, arming or battery
	# row included, as ONE plate. It is seated on a sidewall sill that follows
	# its outline, SIDE_SILL_MARGIN proud of it all round.
	for name in ["LeftCircuitBreakerPanel", "RightCircuitBreakerPanel"]:
		var p: Dictionary = by_name.get(name, {})
		if p.is_empty():
			continue
		var suffix := "L" if name.begins_with("Left") else "R"
		_mesh(root, "SideBankSill" + suffix, _prism_mesh(side_sill_outline(p), SIDE_SILL_FRONT, SIDE_SILL_BACK),
			CabinDatum.panel_transform(p), hatch)


## The sill behind a side plate: its outline grown by SIDE_SILL_MARGIN,
## keeping straight edges and square corners.
static func side_sill_outline(p: Dictionary) -> PackedVector2Array:
	var grown := Geometry2D.offset_polygon(outline(p), SIDE_SILL_MARGIN, Geometry2D.JOIN_MITER)
	var sill: PackedVector2Array = grown[0] if not grown.is_empty() else outline(p)
	# _prism_mesh winds its faces for a counter-clockwise outline.
	if Geometry2D.is_polygon_clockwise(sill):
		sill.reverse()
	return sill
