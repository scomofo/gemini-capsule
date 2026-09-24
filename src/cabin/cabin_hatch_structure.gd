## Photo-fit structural enclosure around the existing hatch datum openings.
## NASM2022-02293 (outer aperture perimeter), -02298 and -02299 (side views)
## show a rounded lip/seal, formed returns and locally deeper sill support.
## These dimensions are presentation estimates, not drawing measurements.
## The panorama's blue region is a mask, not glazing or a measured aperture
## boundary; the opening topology is corroborated by the NASM stills.
class_name CabinHatchStructure
extends RefCounted

const CORNER_STEPS := 5
const FRAME_WIDTH := 0.050
const FRAME_DEPTH := 0.105
const RETURN_DEPTH := 0.024
const CORNER_RADIUS := 0.105
const FRAME_TOP := -0.026
const SEAL_BOTTOM := -0.046
const SEAL_TOP := -0.031
const SEAL_RECESS := 0.006

static var _seal: StandardMaterial3D


## Call after CabinBlockout._build_hatches(). The fixed frame follows the
## CLOSED datum plane, while the window lip stays on the animated Plate.
static func build(cabin: Node3D, datum: CabinDatum) -> void:
	var structure := Node3D.new()
	structure.name = "HatchStructure"
	cabin.add_child(structure)
	var frame_material := CabinMaterials.get_material("hatch")
	var trim_material := CabinMaterials.get_material("bezel")
	if _seal == null:
		_seal = StandardMaterial3D.new()
		# Qualitative seal colour from NASM2022-02293, not a measured PBR value.
		_seal.albedo_color = Color(0.46, 0.070, 0.025)
		_seal.roughness = 0.82
	var opening := datum.hatch_size - Vector2.ONE * 0.034
	var outside := opening + Vector2.ONE * FRAME_WIDTH * 2.0
	var frame_mesh := _frame_with_seal_channel(outside, opening)
	var flange_mesh := _ring_mesh(outside, opening - Vector2.ONE * 0.016,
		CORNER_RADIUS + FRAME_WIDTH, CORNER_RADIUS - 0.008, -0.140, -0.128)
	var seal_mesh := _ring_mesh(opening + Vector2.ONE * SEAL_RECESS * 2.0, opening,
		CORNER_RADIUS + SEAL_RECESS, CORNER_RADIUS, SEAL_BOTTOM, SEAL_TOP)
	# Elliptical trim ring around the canted pane (TN D-3669 ~14x8 in
	# aperture). The outer ellipse overlaps the plate opening so the 35-deg
	# cant leaves no gap; the inner edge matches the pane exactly and covers
	# none of the glazing.
	var window_mesh := _outline_ring_mesh(
		_ellipse_outline(datum.window_size + Vector2(0.04, 0.05), 48),
		_ellipse_outline(datum.window_size, 48), -0.040, -0.010)
	for side in [-1.0, 1.0]:
		var frame := Node3D.new()
		frame.name = "FixedFrameL" if side < 0.0 else "FixedFrameR"
		var centre := datum.hatch_centre_cmd
		centre.x = absf(centre.x) * side
		frame.transform = Transform3D(
			Basis(Vector3.RIGHT, -deg_to_rad(datum.hatch_tilt_deg)), centre)
		structure.add_child(frame)
		# The stills show a thin returned edge beside the centre equipment,
		# with deeper reinforcement local to the outboard sill. Uniform deep
		# beams on all four sides incorrectly hung across the equipment bank.
		_add_mesh(frame, "DeepPerimeter", _formed_profile(frame_mesh, side, false), frame_material)
		_add_mesh(frame, "InnerReturn", _formed_profile(flange_mesh, side, true), frame_material)
		_add_mesh(frame, "PressureSeal", seal_mesh, _seal)
		_add_sill_brackets(frame, datum.hatch_size, side, frame_material)
		var plate := cabin.get_node_or_null("HatchL/Plate" if side < 0.0 else "HatchR/Plate") as Node3D
		if plate != null:
			# The lip rides the pane's 35-deg cant (TN D-3669), not the plate plane.
			var tilt := Basis(Vector3.RIGHT, -deg_to_rad(datum.window_tilt_deg))
			var lip := _add_mesh(plate, "WindowStructuralLip", window_mesh, trim_material)
			lip.transform = Transform3D(tilt, Vector3(0, 0, datum.window_offset_along))


## Retain the seal seat and aperture, then fold the lower return up on the
## forward, aft and inboard runs. The outboard sill retains its original
## depth and brackets. The blend and sheet depths are provisional fits;
## NASM photographs establish this topology, not a measured section.
static func _formed_profile(mesh: Mesh, side: float, return_lip: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := mesh.get_faces()
	for i in range(0, faces.size(), 3):
		var triangle := PackedVector3Array()
		for j in 3:
			var p := faces[i + j]
			var outboard := smoothstep(0.24, 0.34, side * p.x)
			if return_lip:
				p.y = lerpf(lerpf(-0.054, -0.140, outboard),
					lerpf(-0.050, -0.128, outboard), (p.y + 0.140) / 0.012)
			elif p.y < SEAL_BOTTOM:
				var bottom := FRAME_TOP - lerpf(RETURN_DEPTH, FRAME_DEPTH, outboard)
				p.y = lerpf(SEAL_BOTTOM, bottom,
					(SEAL_BOTTOM - p.y) / (SEAL_BOTTOM - FRAME_TOP + FRAME_DEPTH))
			triangle.append(p)
		# Recalculate each folded face's normal instead of preserving the
		# old beam's vertical/horizontal lighting across the sloped return.
		var normal := (triangle[2] - triangle[0]).cross(triangle[1] - triangle[0]).normalized()
		for point in triangle:
			surface.set_normal(normal)
			surface.set_uv(Vector2(point.x, point.z))
			surface.add_vertex(point)
	return surface.commit()


## NASM2022-02293 shows the orange seal as a distinct band beside the metal
## frame. The earlier trim occupied the same volume/inner face as the frame,
## making its visibility depend on z-fighting. Recess the frame behind it.
## Channel depth is a presentation estimate; the clear opening is unchanged.
static func _frame_with_seal_channel(outside: Vector2, opening: Vector2) -> ArrayMesh:
	var outer := _outline(outside, CORNER_RADIUS + FRAME_WIDTH)
	var inner := _outline(opening, CORNER_RADIUS)
	var recessed := _outline(opening + Vector2.ONE * SEAL_RECESS * 2.0,
		CORNER_RADIUS + SEAL_RECESS)
	var bottom := FRAME_TOP - FRAME_DEPTH
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outer.size():
		var next := (i + 1) % outer.size()
		var outward := Vector3(outer[next].y - outer[i].y, 0.0,
			outer[i].x - outer[next].x).normalized()
		var ob := Vector3(outer[i].x, bottom, outer[i].y)
		var onb := Vector3(outer[next].x, bottom, outer[next].y)
		var ot := Vector3(outer[i].x, FRAME_TOP, outer[i].y)
		var ont := Vector3(outer[next].x, FRAME_TOP, outer[next].y)
		var sections: Array[PackedVector3Array] = []
		for row in [[inner, bottom], [inner, SEAL_BOTTOM], [recessed, SEAL_BOTTOM],
				[recessed, SEAL_TOP], [inner, SEAL_TOP], [inner, FRAME_TOP]]:
			var outline: PackedVector2Array = row[0]
			var y: float = row[1]
			sections.append(PackedVector3Array([
				Vector3(outline[i].x, y, outline[i].y),
				Vector3(outline[next].x, y, outline[next].y)]))
		_quad(surface, ob, onb, ont, ot, outward)
		_quad(surface, ob, sections[0][0], sections[0][1], onb, Vector3.DOWN)
		_quad(surface, ot, ont, sections[5][1], sections[5][0], Vector3.UP)
		for band in sections.size() - 1:
			var normal := -outward
			if band == 1:
				normal = Vector3.UP
			elif band == 3:
				normal = Vector3.DOWN
			_quad(surface, sections[band][0], sections[band + 1][0],
				sections[band + 1][1], sections[band][1], normal)
	return surface.commit()


static func _add_mesh(parent: Node3D, mesh_name: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = mesh_name
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance


## Two compact triangular webs tie the outboard sill to its inner return.
## Placement/size are photo-fit estimates of the broad structural brackets
## visible along the NASM aperture; individual latches/rivets are not invented.
static func _add_sill_brackets(frame: Node3D, hatch_size: Vector2, side: float, material: Material) -> void:
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x_outer := side * (hatch_size.x * 0.5 + 0.026)
	var x_inner := side * (hatch_size.x * 0.5 - 0.036)
	for station in [-0.28, 0.28]:
		var a := Vector3(x_outer, -0.045, station)
		var b := Vector3(x_outer, -0.193, station)
		var c := Vector3(x_inner, -0.132, station)
		var delta := Vector3(0.0, 0.0, 0.012)
		_triangle(batch, a - delta, c - delta, b - delta, Vector3.FORWARD)
		_triangle(batch, a + delta, b + delta, c + delta, Vector3.BACK)
		_quad(batch, a - delta, a + delta, b + delta, b - delta, Vector3(side, 0, 0))
		_quad(batch, b - delta, b + delta, c + delta, c - delta,
			Vector3(-side, -1, 0).normalized())
		_quad(batch, c - delta, c + delta, a + delta, a - delta,
			Vector3(-side, 1, 0).normalized())
	_add_mesh(frame, "SillBrackets", batch.commit(), material)


## Hollow rounded rectangle in the local X/Z hatch plane, extruded along Y.
## All loops have matching vertices, so every ring is one closed draw surface.
static func _ring_mesh(outer_size: Vector2, inner_size: Vector2, outer_radius: float,
		inner_radius: float, bottom: float, top: float) -> ArrayMesh:
	return _outline_ring_mesh(_outline(outer_size, outer_radius),
		_outline(inner_size, inner_radius), bottom, top)


## Ring between two pre-built outlines with matching vertex counts, extruded
## along Y. Used for the elliptical window trim and the hatch plate's
## elliptical opening, which _outline() cannot produce.
static func _outline_ring_mesh(outer: PackedVector2Array, inner: PackedVector2Array,
		bottom: float, top: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in outer.size():
		var next := (i + 1) % outer.size()
		var ob := Vector3(outer[i].x, bottom, outer[i].y)
		var onb := Vector3(outer[next].x, bottom, outer[next].y)
		var ot := Vector3(outer[i].x, top, outer[i].y)
		var ont := Vector3(outer[next].x, top, outer[next].y)
		var ib := Vector3(inner[i].x, bottom, inner[i].y)
		var inb := Vector3(inner[next].x, bottom, inner[next].y)
		var it := Vector3(inner[i].x, top, inner[i].y)
		var itn := Vector3(inner[next].x, top, inner[next].y)
		var outward := Vector3(outer[next].y - outer[i].y, 0.0,
			outer[i].x - outer[next].x).normalized()
		var mid := (outer[i] + outer[next]) * 0.5
		if outward.dot(Vector3(mid.x, 0.0, mid.y)) < 0.0:
			outward = -outward
		_quad(surface, ot, ont, itn, it, Vector3.UP)
		_quad(surface, ob, ib, inb, onb, Vector3.DOWN)
		_quad(surface, ob, onb, ont, ot, outward)
		_quad(surface, ib, it, itn, inb, -outward)
	return surface.commit()


## Ellipse outline in the local X/Z plane, centred on the origin.
static func _ellipse_outline(size: Vector2, steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var half_size := size * 0.5
	for i in steps:
		var angle := TAU * float(i) / float(steps)
		points.append(Vector2(cos(angle) * half_size.x, sin(angle) * half_size.y))
	return points


## Hatch leaf: rounded-rectangle plate with the elliptical window opening.
## The opening (0.38 x 0.29 m) is the 0.356 x 0.203 m TN D-3669 aperture
## swept by its 35-deg cant through the 0.03 m plate, plus blockout margin;
## it is not a drawing dimension.
static func hatch_plate_mesh(datum: CabinDatum) -> ArrayMesh:
	return _outline_ring_mesh(_outline(datum.hatch_size, 0.06),
		_ellipse_outline(Vector2(0.38, 0.29), 24), -0.015, 0.015)


## Approximately elliptical window pane (TN D-3669 / NASA Ames: ~14 in
## horizontal major axis, ~8 in vertical minor axis), 0.01 m glazing prism.
## Mount it with the datum window tilt; see the blockout hatch builder.
static func window_pane_mesh(datum: CabinDatum) -> ArrayMesh:
	var outline := _ellipse_outline(datum.window_size, 48)
	var t := 0.005
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre_top := Vector3(0.0, t, 0.0)
	var centre_bottom := Vector3(0.0, -t, 0.0)
	for i in outline.size():
		var next := (i + 1) % outline.size()
		var a := Vector3(outline[i].x, t, outline[i].y)
		var b := Vector3(outline[next].x, t, outline[next].y)
		var c := Vector3(outline[next].x, -t, outline[next].y)
		var d := Vector3(outline[i].x, -t, outline[i].y)
		_triangle(surface, centre_top, a, b, Vector3.UP)
		_triangle(surface, centre_bottom, c, d, Vector3.DOWN)
		var edge := outline[next] - outline[i]
		var outward := Vector3(edge.y, 0.0, -edge.x).normalized()
		var mid := (outline[i] + outline[next]) * 0.5
		if outward.dot(Vector3(mid.x, 0.0, mid.y)) < 0.0:
			outward = -outward
		_quad(surface, d, c, b, a, outward)
	return surface.commit()


static func _outline(size: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var half_size := size * 0.5
	if radius <= 0.0:
		return PackedVector2Array([
			Vector2(half_size.x, half_size.y), Vector2(-half_size.x, half_size.y),
			Vector2(-half_size.x, -half_size.y), Vector2(half_size.x, -half_size.y)])
	var r := minf(radius, minf(half_size.x, half_size.y))
	var centres := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for corner in 4:
		var centre: Vector2 = centres[corner] * (half_size - Vector2.ONE * r)
		for step in CORNER_STEPS + 1:
			var angle := (float(corner) + float(step) / CORNER_STEPS) * PI * 0.5
			points.append(centre + Vector2(cos(angle), sin(angle)) * r)
	return points


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, normal: Vector3) -> void:
	_triangle(surface, a, b, c, normal)
	_triangle(surface, a, c, d, normal)


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		normal: Vector3) -> void:
	# Godot front faces use clockwise winding. Explicit normals keep hard
	# flange edges crisp without smoothing across the 90-degree returns.
	var points := [a, b, c] if (b - a).cross(c - a).dot(normal) < 0.0 else [a, c, b]
	for point in points:
		surface.set_normal(normal)
		surface.set_uv(Vector2(point.x, point.z))
		surface.add_vertex(point)
