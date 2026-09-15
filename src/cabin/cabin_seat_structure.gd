## Installed-seat silhouettes read from NASM2022-02293 and NASM2022-02299:
## shaped side guards, metal shoulders, dark headrest, pale inset pads and
## hanging harness. These are photo-fit presentation meshes, not measured
## ejection-seat hardware. All dimensions beyond CabinDatum are estimates.
## The seat parent retains the sourced 12-degree outboard / 8-degree forward
## installation; Pan, Back and DesignEyePoint retain their datum transforms.
class_name CabinSeatStructure
extends RefCounted

static var _cushion_material: StandardMaterial3D
static var _webbing_material: StandardMaterial3D


## Called after the datum Pan and Back have been added to each seat.
## One MeshInstance3D with five material surfaces contains the added detail;
## no new interactables, collision bodies, labels or lights are introduced.
static func build(seat: Node3D, datum: CabinDatum) -> void:
	var old := seat.get_node_or_null("InstalledStructure")
	if old != null:
		seat.remove_child(old)
		old.queue_free()
	var pan := seat.get_node_or_null("Pan") as MeshInstance3D
	var back := seat.get_node_or_null("Back") as MeshInstance3D
	if pan == null or back == null:
		return
	# Keep both compatibility nodes and their shared seat material. Their
	# meshes acquire clipped corners instead of remaining full cuboids.
	pan.mesh = _single_profile(_clipped_rectangle(datum.seat_pan.x, datum.seat_pan.z, 0.035),
		datum.seat_pan.y, Basis(Vector3.RIGHT, -PI / 2.0))
	back.mesh = _single_profile(_clipped_rectangle(datum.seat_back.x, datum.seat_back.y, 0.05),
		datum.seat_back.z)

	var frame := _surface(CabinMaterials.get_material("hatch"))
	var hardware := _surface(CabinMaterials.get_material("bezel"))
	var foam := _surface(CabinMaterials.get_material("seat"))
	var cushion := _surface(_cushion())
	var webbing := _surface(_webbing())
	var w := datum.seat_pan.x
	var pan_top := datum.seat_pan_centre.y + datum.seat_pan.y * 0.5
	var back_face := back.transform
	back_face.origin -= back_face.basis.z * (datum.seat_back.z * 0.5 + 0.009)
	var back_h := datum.seat_back.y
	var back_w := datum.seat_back.x

	# The photograph shows broad guards around the pan, with a low front lip
	# and a taller shoulder at the rear, rather than conventional armrests.
	# Profile X is forward (-Z); Y is seat-up. All profile offsets are photo-fit.
	var guard_outline := PackedVector2Array([
		Vector2(-0.25, pan_top - 0.04), Vector2(0.22, pan_top - 0.04),
		Vector2(0.25, pan_top + 0.025), Vector2(0.20, pan_top + 0.13),
		Vector2(0.04, pan_top + 0.18), Vector2(-0.15, pan_top + 0.15),
		Vector2(-0.25, pan_top + 0.08)])
	var guard_basis := Basis(Vector3.FORWARD, Vector3.UP, Vector3.RIGHT)
	for side in [-1.0, 1.0]:
		_profile(frame, guard_outline, 0.018,
			Transform3D(guard_basis, Vector3(side * (w * 0.5 + 0.007), 0, datum.seat_pan_centre.z)))
		# Rails stay parallel to seat-local Y, the installed ejection axis.
		_box(hardware, Vector3(0.025, back_h + 0.07, 0.028),
			Transform3D(Basis.IDENTITY, Vector3(side * back_w * 0.39,
				datum.seat_back_centre.y, datum.seat_back_centre.z + 0.09)))
		var shoulder := PackedVector2Array([
			Vector2(-0.04, -0.10), Vector2(0.055, -0.10),
			Vector2(0.055, 0.075), Vector2(0.0, 0.12), Vector2(-0.04, 0.07)])
		var shoulder_xf := back.transform * Transform3D(Basis.IDENTITY,
			Vector3(side * back_w * 0.42, back_h * 0.36, -0.055))
		_profile(frame, shoulder, 0.10, shoulder_xf)
		# A short dark pad inside each metal shoulder reads as the padded
		# head support visible in 02293; it does not assert a measured contour.
		_box(foam, Vector3(0.055, 0.13, 0.055), back.transform * Transform3D(
			Basis(Vector3.UP, side * deg_to_rad(12.0)),
			Vector3(side * back_w * 0.32, back_h * 0.32, -0.11)))

	var head_xf := back.transform * Transform3D(Basis.IDENTITY,
		Vector3(0, back_h * 0.34, -0.07))
	_profile(foam, _clipped_rectangle(back_w * 0.60, back_h * 0.20, 0.025), 0.08, head_xf)
	# Pale back padding has a pinched waist and clipped shoulders, visible
	# in the overhead still. It sits in front of the retained datum Back.
	var pad_outline := PackedVector2Array([
		Vector2(-back_w * 0.35, -back_h * 0.43), Vector2(back_w * 0.35, -back_h * 0.43),
		Vector2(back_w * 0.40, -back_h * 0.35), Vector2(back_w * 0.33, -back_h * 0.05),
		Vector2(back_w * 0.39, back_h * 0.17), Vector2(back_w * 0.31, back_h * 0.23),
		Vector2(-back_w * 0.31, back_h * 0.23), Vector2(-back_w * 0.39, back_h * 0.17),
		Vector2(-back_w * 0.33, -back_h * 0.05), Vector2(-back_w * 0.40, -back_h * 0.35)])
	_beveled_pad(cushion, pad_outline, 0.03, back_face)
	var pan_pad_xf := Transform3D(Basis(Vector3.RIGHT, PI / 2.0),
		Vector3(0, pan_top + 0.022, datum.seat_pan_centre.z - 0.025))
	_beveled_pad(cushion, _clipped_rectangle(w * 0.78, datum.seat_pan.z * 0.73, 0.045),
		0.028, pan_pad_xf)

	# Two slack shoulder straps and lap lengths, rather than an occupied-seat
	# restraint pose. Route points and widths are estimates from 02293.
	for side in [-1.0, 1.0]:
		var strap := PackedVector3Array([
			back_face * Vector3(side * back_w * 0.22, back_h * 0.25, -0.03),
			back_face * Vector3(side * back_w * 0.25, back_h * 0.03, -0.065),
			back_face * Vector3(side * back_w * 0.18, -back_h * 0.22, -0.075),
			Vector3(side * w * 0.10, pan_top + 0.055, datum.seat_pan_centre.z + 0.02)])
		_ribbon(webbing, strap, 0.040)
		var lap := PackedVector3Array([
			Vector3(side * w * 0.49, pan_top + 0.06, datum.seat_pan_centre.z + 0.07),
			Vector3(side * w * 0.29, pan_top + 0.09, datum.seat_pan_centre.z - 0.015),
			Vector3(side * w * 0.08, pan_top + 0.058, datum.seat_pan_centre.z + 0.015)])
		_ribbon(webbing, lap, 0.045)
	_box(hardware, Vector3(0.064, 0.016, 0.051), Transform3D(Basis.IDENTITY,
		Vector3(0, pan_top + 0.071, datum.seat_pan_centre.z + 0.01)))
	_box(frame, Vector3(0.035, 0.005, 0.032), Transform3D(Basis.IDENTITY,
		Vector3(0, pan_top + 0.083, datum.seat_pan_centre.z + 0.01)))

	var mesh := ArrayMesh.new()
	for surface in [frame, hardware, foam, cushion, webbing]:
		surface.commit(mesh)
	var detail := MeshInstance3D.new()
	detail.name = "InstalledStructure"
	detail.mesh = mesh
	detail.set_meta("geometry_basis", "photo_fit_NASM2022_02293_02299")
	seat.add_child(detail)


static func _cushion() -> StandardMaterial3D:
	if _cushion_material == null:
		_cushion_material = StandardMaterial3D.new()
		# Qualitative colour reading, not a calibrated material measurement.
		_cushion_material.albedo_color = Color(0.51, 0.49, 0.43)
		_cushion_material.roughness = 0.98
	return _cushion_material


static func _webbing() -> StandardMaterial3D:
	if _webbing_material == null:
		_webbing_material = StandardMaterial3D.new()
		_webbing_material.albedo_color = Color(0.34, 0.35, 0.32)
		_webbing_material.roughness = 1.0
	return _webbing_material


static func _surface(material: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	return surface


static func _clipped_rectangle(width: float, height: float, clip: float) -> PackedVector2Array:
	var x := width * 0.5
	var y := height * 0.5
	return PackedVector2Array([Vector2(-x + clip, -y), Vector2(x - clip, -y),
		Vector2(x, -y + clip), Vector2(x, y - clip), Vector2(x - clip, y),
		Vector2(-x + clip, y), Vector2(-x, y - clip), Vector2(-x, -y + clip)])


static func _single_profile(outline: PackedVector2Array, depth: float, basis: Basis = Basis.IDENTITY) -> ArrayMesh:
	var surface := _surface(null)
	_profile(surface, outline, depth, Transform3D(basis, Vector3.ZERO))
	return surface.commit()


static func _box(surface: SurfaceTool, size: Vector3, xf: Transform3D) -> void:
	_profile(surface, PackedVector2Array([Vector2(-size.x, -size.y) * 0.5,
		Vector2(size.x, -size.y) * 0.5, Vector2(size.x, size.y) * 0.5,
		Vector2(-size.x, size.y) * 0.5]), size.z, xf)


static func _profile(surface: SurfaceTool, outline: PackedVector2Array, depth: float, xf: Transform3D) -> void:
	var indices := Geometry2D.triangulate_polygon(outline)
	for i in range(0, indices.size(), 3):
		var a := outline[indices[i]]
		var b := outline[indices[i + 1]]
		var c := outline[indices[i + 2]]
		_triangle(surface, xf * Vector3(a.x, a.y, -depth * 0.5),
			xf * Vector3(b.x, b.y, -depth * 0.5), xf * Vector3(c.x, c.y, -depth * 0.5))
		_triangle(surface, xf * Vector3(c.x, c.y, depth * 0.5),
			xf * Vector3(b.x, b.y, depth * 0.5), xf * Vector3(a.x, a.y, depth * 0.5))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		_quad(surface, xf * Vector3(a.x, a.y, -depth * 0.5),
			xf * Vector3(a.x, a.y, depth * 0.5), xf * Vector3(b.x, b.y, depth * 0.5),
			xf * Vector3(b.x, b.y, -depth * 0.5))


## A broad front face with a shallow bevel keeps padding from reading as a
## rigid slab without requiring a high-poly or subdivided cushion mesh.
static func _beveled_pad(surface: SurfaceTool, outline: PackedVector2Array, depth: float, xf: Transform3D) -> void:
	var inset := PackedVector2Array()
	for point in outline:
		inset.append(point * 0.93)
	var indices := Geometry2D.triangulate_polygon(inset)
	for i in range(0, indices.size(), 3):
		var a := inset[indices[i]]
		var b := inset[indices[i + 1]]
		var c := inset[indices[i + 2]]
		_triangle(surface, xf * Vector3(a.x, a.y, -depth),
			xf * Vector3(b.x, b.y, -depth), xf * Vector3(c.x, c.y, -depth))
	for i in outline.size():
		var j := (i + 1) % outline.size()
		_quad(surface, xf * Vector3(inset[i].x, inset[i].y, -depth),
			xf * Vector3(outline[i].x, outline[i].y, 0),
			xf * Vector3(outline[j].x, outline[j].y, 0),
			xf * Vector3(inset[j].x, inset[j].y, -depth))


static func _ribbon(surface: SurfaceTool, points: PackedVector3Array, width: float) -> void:
	for i in range(points.size() - 1):
		var start := points[i]
		var end := points[i + 1]
		var along := (end - start).normalized()
		var across := Vector3.RIGHT - along * along.dot(Vector3.RIGHT)
		if across.length_squared() < 0.05:
			across = Vector3.FORWARD - along * along.dot(Vector3.FORWARD)
		across = across.normalized()
		var normal := across.cross(along).normalized()
		_box(surface, Vector3(width, start.distance_to(end) + 0.004, 0.004),
			Transform3D(Basis(across, along, normal), (start + end) * 0.5))


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangle(surface, a, b, c)
	_triangle(surface, a, c, d)


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Godot front faces wind clockwise. Reverse the geometric cross product
	# for outward lighting normals while preserving that winding.
	surface.set_normal((c - a).cross(b - a).normalized())
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
