## Hatch window pane outline in the window's local X/Z plane (X across the
## hatch, Z along it), extruded along local Y like the hatch plate.
##
## NASA TN D-3669 (1966) and NASA Ames (Oct 1968) both call the pane
## "approximately elliptical" with a 14 in major and 8 in minor axis; the
## TN D-5471 (1969) schlieren photographs (hatch-window/, figs. 5-7) show a
## truncated ellipse: a rounded narrow end and a blunt, nearly straight end
## on the major axis. The outline below is that shape fitted to the
## schlieren profile: an ellipse whose semi-major axis is ELLIPSE_REACH of
## the pane length, cut by a straight blunt edge, with the two cut corners
## rounded. The fit is [estimated]: the photographs have no solved camera.
## The extent is exactly window_size, which is the [drawing] value.
class_name CabinWindowOutline
extends RefCounted

## Semi-major axis over pane length. 0.5 would be a full ellipse; the
## schlieren profile reaches full height about 0.6 of the way from the tip.
const ELLIPSE_REACH := 0.6
## Blunt-end corner radius, a presentation estimate from the same photos.
const CORNER_RADIUS := 0.02
const STEPS := 64


## narrow_sign is +1 when the narrow end is at +X, -1 when it is at -X.
static func points(size: Vector2, narrow_sign: float, grow := 0.0) -> PackedVector2Array:
	var a := size.x
	var semi := Vector2(ELLIPSE_REACH * a, size.y * 0.5)
	var centre_x := narrow_sign * (a * 0.5 - semi.x)
	var cut_x := -narrow_sign * a * 0.5
	# Where the ellipse meets the blunt cut.
	var cut_u := (cut_x - centre_x) / semi.x
	var cut_angle := acos(clampf(cut_u, -1.0, 1.0))
	# Sweep the arc through the narrow end: through 0 rad for a +X tip.
	var start := -cut_angle if narrow_sign > 0.0 else cut_angle
	var end := cut_angle if narrow_sign > 0.0 else TAU - cut_angle
	var sharp := PackedVector2Array()
	for i in STEPS + 1:
		var angle := lerpf(start, end, float(i) / STEPS)
		sharp.append(Vector2(centre_x + semi.x * cos(angle), semi.y * sin(angle)))
	# Offsetting in and back out rounds only the convex cut corners; the
	# ellipse's own curvature everywhere is gentler than CORNER_RADIUS.
	var rounded := Geometry2D.offset_polygon(sharp, -CORNER_RADIUS)[0]
	return Geometry2D.offset_polygon(rounded, CORNER_RADIUS + grow, Geometry2D.JOIN_ROUND)[0]


## The unrounded shape, for the wall shader's cut-out and for tests.
static func contains(size: Vector2, narrow_sign: float, p: Vector2) -> bool:
	var a := size.x
	var semi := Vector2(ELLIPSE_REACH * a, size.y * 0.5)
	var q := Vector2((p.x - narrow_sign * (a * 0.5 - semi.x)) / semi.x, p.y / semi.y)
	return q.length_squared() <= 1.0 and -narrow_sign * p.x <= a * 0.5


static func rect(size: Vector2) -> PackedVector2Array:
	var h := size * 0.5
	return PackedVector2Array([Vector2(h.x, h.y), Vector2(-h.x, h.y),
		Vector2(-h.x, -h.y), Vector2(h.x, -h.y)])


## A flat pane of the outline between local y = bottom and y = top.
static func pane_mesh(outline: PackedVector2Array, bottom: float, top: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre := Vector2.ZERO
	for p in outline:
		centre += p
	centre /= outline.size()
	for i in outline.size():
		var p := outline[i]
		var n := outline[(i + 1) % outline.size()]
		_triangle(surface, Vector3(centre.x, top, centre.y), Vector3(p.x, top, p.y),
			Vector3(n.x, top, n.y), Vector3.UP)
		_triangle(surface, Vector3(centre.x, bottom, centre.y), Vector3(p.x, bottom, p.y),
			Vector3(n.x, bottom, n.y), Vector3.DOWN)
		var outward := Vector3(n.y - p.y, 0.0, p.x - n.x).normalized()
		if outward.dot(Vector3(p.x - centre.x, 0.0, p.y - centre.y)) < 0.0:
			outward = -outward
		_quad(surface, Vector3(p.x, bottom, p.y), Vector3(n.x, bottom, n.y),
			Vector3(n.x, top, n.y), Vector3(p.x, top, p.y), outward)
	return surface.commit()


## A flat ring between two convex outlines that both enclose the origin.
## Both are sampled on the same rays (every vertex direction of either), so
## a rectangle's corners and the pane's curve are each kept exactly.
static func ring_mesh(outer: PackedVector2Array, inner: PackedVector2Array,
		bottom: float, top: float) -> ArrayMesh:
	var angles: Array[float] = []
	for p in outer:
		angles.append(fposmod(p.angle(), TAU))
	for p in inner:
		angles.append(fposmod(p.angle(), TAU))
	angles.sort()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in angles.size():
		var a0 := angles[i]
		var a1 := angles[(i + 1) % angles.size()]
		if is_equal_approx(a0, a1):
			continue
		var o0 := _ray_hit(outer, a0)
		var o1 := _ray_hit(outer, a1)
		var i0 := _ray_hit(inner, a0)
		var i1 := _ray_hit(inner, a1)
		_quad(surface, Vector3(o0.x, top, o0.y), Vector3(o1.x, top, o1.y),
			Vector3(i1.x, top, i1.y), Vector3(i0.x, top, i0.y), Vector3.UP)
		_quad(surface, Vector3(o0.x, bottom, o0.y), Vector3(o1.x, bottom, o1.y),
			Vector3(i1.x, bottom, i1.y), Vector3(i0.x, bottom, i0.y), Vector3.DOWN)
		var outward := Vector3(o1.y - o0.y, 0.0, o0.x - o1.x).normalized()
		if outward.dot(Vector3(o0.x, 0.0, o0.y)) < 0.0:
			outward = -outward
		_quad(surface, Vector3(o0.x, bottom, o0.y), Vector3(o1.x, bottom, o1.y),
			Vector3(o1.x, top, o1.y), Vector3(o0.x, top, o0.y), outward)
		var inward := Vector3(i1.y - i0.y, 0.0, i0.x - i1.x).normalized()
		if inward.dot(Vector3(i0.x, 0.0, i0.y)) > 0.0:
			inward = -inward
		_quad(surface, Vector3(i0.x, bottom, i0.y), Vector3(i1.x, bottom, i1.y),
			Vector3(i1.x, top, i1.y), Vector3(i0.x, top, i0.y), inward)
	return surface.commit()


static func _ray_hit(poly: PackedVector2Array, angle: float) -> Vector2:
	var d := Vector2(cos(angle), sin(angle))
	var best := INF
	for i in poly.size():
		var a := poly[i]
		var e := poly[(i + 1) % poly.size()] - a
		var denom := d.cross(e)
		if absf(denom) < 1e-12:
			continue
		var t := a.cross(e) / denom
		var s := a.cross(d) / denom
		# Rays are cast through the (float32) vertices themselves, so the
		# edge parameter needs a tolerance at both ends.
		if t > 0.0 and s >= -1e-5 and s <= 1.0 + 1e-5:
			best = minf(best, t)
	return d * best


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, normal: Vector3) -> void:
	_triangle(surface, a, b, c, normal)
	_triangle(surface, a, c, d, normal)


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		normal: Vector3) -> void:
	# Godot front faces use clockwise winding (see CabinHatchStructure).
	var points := [a, b, c] if (b - a).cross(c - a).dot(normal) < 0.0 else [a, c, b]
	for point in points:
		surface.set_normal(normal)
		surface.set_uv(Vector2(point.x, point.z))
		surface.add_vertex(point)
