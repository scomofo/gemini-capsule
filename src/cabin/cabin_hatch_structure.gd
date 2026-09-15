## Photo-fit structural enclosure around the existing hatch datum openings.
## NASM2022-02293 (outer aperture perimeter), -02298 and -02299 (side views)
## show a deep rounded frame, an inner return flange and a narrow red-orange
## seal. These dimensions are presentation estimates, not drawing measurements.
## The photographed large blue/black region is an OPEN hatch, not glazing.
class_name CabinHatchStructure
extends RefCounted

const CORNER_STEPS := 5
const FRAME_WIDTH := 0.050
const FRAME_DEPTH := 0.105
const CORNER_RADIUS := 0.105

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
	var frame_mesh := _ring_mesh(outside, opening,
		CORNER_RADIUS + FRAME_WIDTH, CORNER_RADIUS, -0.026 - FRAME_DEPTH, -0.026)
	# The return flange is a separate thin step, rather than a floating trim.
	var flange_mesh := _ring_mesh(outside, opening - Vector2.ONE * 0.016,
		CORNER_RADIUS + FRAME_WIDTH, CORNER_RADIUS - 0.008, -0.140, -0.128)
	var seal_mesh := _ring_mesh(opening + Vector2.ONE * 0.012, opening,
		CORNER_RADIUS + 0.006, CORNER_RADIUS, -0.046, -0.031)
	# The exact rectangular window opening is retained. This lip cannot
	# cover any of the pane or change the shader's window cut-out dimensions.
	var window_mesh := _ring_mesh(datum.window_size + Vector2.ONE * 0.026,
		datum.window_size, 0.0, 0.0, -0.035, -0.016)
	for side in [-1.0, 1.0]:
		var frame := Node3D.new()
		frame.name = "FixedFrameL" if side < 0.0 else "FixedFrameR"
		var centre := datum.hatch_centre_cmd
		centre.x = absf(centre.x) * side
		frame.transform = Transform3D(
			Basis(Vector3.RIGHT, -deg_to_rad(datum.hatch_tilt_deg)), centre)
		structure.add_child(frame)
		_add_mesh(frame, "DeepPerimeter", frame_mesh, frame_material)
		_add_mesh(frame, "InnerReturn", flange_mesh, frame_material)
		_add_mesh(frame, "PressureSeal", seal_mesh, _seal)
		_add_sill_brackets(frame, datum.hatch_size, side, frame_material)
		var plate := cabin.get_node_or_null("HatchL/Plate" if side < 0.0 else "HatchR/Plate") as Node3D
		if plate != null:
			var lip := _add_mesh(plate, "WindowStructuralLip", window_mesh, trim_material)
			lip.position.z = datum.window_offset_along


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
	var outer := _outline(outer_size, outer_radius)
	var inner := _outline(inner_size, inner_radius)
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
		_quad(surface, ot, ont, itn, it, Vector3.UP)
		_quad(surface, ob, ib, inb, onb, Vector3.DOWN)
		_quad(surface, ob, onb, ont, ot, outward)
		_quad(surface, ib, it, itn, inb, -outward)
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
