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
	var pan_underlay := 0.022
	var back_underlay := 0.009
	var back_face := back.transform
	back_face.origin -= back_face.basis.z * (datum.seat_back.z * 0.5 + back_underlay)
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
		var head_side_xf := back.transform * Transform3D(
			Basis(Vector3.UP, side * deg_to_rad(12.0)),
			Vector3(side * back_w * 0.32, back_h * 0.32, -0.11))
		head_side_xf.origin += head_side_xf.basis.z * 0.0275
		_contoured_pad(foam, null, _clipped_rectangle(0.055, 0.13, 0.009),
			0.055, head_side_xf)

	var head_xf := back.transform * Transform3D(Basis.IDENTITY,
		Vector3(0, back_h * 0.34, -0.07))
	head_xf.origin += head_xf.basis.z * 0.04
	_contoured_pad(foam, null, _clipped_rectangle(back_w * 0.60, back_h * 0.20, 0.025),
		0.08, head_xf)
	# Pale back padding has a pinched waist and clipped shoulders, visible
	# in the overhead still. It sits in front of the retained datum Back.
	var pad_outline := PackedVector2Array([
		Vector2(-back_w * 0.35, -back_h * 0.43), Vector2(back_w * 0.35, -back_h * 0.43),
		Vector2(back_w * 0.40, -back_h * 0.35), Vector2(back_w * 0.33, -back_h * 0.05),
		Vector2(back_w * 0.39, back_h * 0.17), Vector2(back_w * 0.31, back_h * 0.23),
		Vector2(-back_w * 0.31, back_h * 0.23), Vector2(-back_w * 0.39, back_h * 0.17),
		Vector2(-back_w * 0.33, -back_h * 0.05), Vector2(-back_w * 0.40, -back_h * 0.35)])
	_contoured_pad(cushion, foam, pad_outline, 0.03, back_face)
	_profile_walls(foam, pad_outline, back_face, 0.0, back_underlay)
	var pan_pad_xf := Transform3D(Basis(Vector3.RIGHT, PI / 2.0),
		Vector3(0, pan_top + pan_underlay, datum.seat_pan_centre.z - 0.025))
	var pan_outline := _clipped_rectangle(w * 0.78, datum.seat_pan.z * 0.73, 0.045)
	_contoured_pad(cushion, foam, pan_outline, 0.028, pan_pad_xf)
	_profile_walls(foam, pan_outline, pan_pad_xf, 0.0, pan_underlay)

	# Two slack shoulder straps and lap lengths, rather than an occupied-seat
	# restraint pose. Routes/widths remain photo-fit estimates from 02293;
	# their final landing anchors are raised 2 mm to clear the pale pan pad.
	for side in [-1.0, 1.0]:
		var strap := PackedVector3Array([
			back_face * Vector3(side * back_w * 0.22, back_h * 0.25, -0.03),
			back_face * Vector3(side * back_w * 0.25, back_h * 0.03, -0.065),
			back_face * Vector3(side * back_w * 0.18, -back_h * 0.22, -0.075),
			# A 2 mm clearance lift keeps the thin strap's lower edge above
			# the unchanged pan-cushion face; this remains a photo-fit route.
			Vector3(side * w * 0.10, pan_top + 0.057, datum.seat_pan_centre.z + 0.02)])
		var adjuster_xf := _ribbon(webbing, strap, 0.040)
		# The stills support simple open rectangular adjusters and crossbars.
		# Their fit here follows the retained provisional strap route; no
		# release mechanism, occupied-seat routing or latch state is inferred.
		adjuster_xf.origin += adjuster_xf.basis.z * 0.0035
		_adjuster(frame, hardware, Vector2(0.048, 0.034), 0.003, adjuster_xf)
		# Z offsets eased for the 0.42 m pan: over the shorter span the old ones bent the
		# ribbon sharply enough to flip its edge normals at the middle anchor.
		var lap := PackedVector3Array([
			Vector3(side * w * 0.49, pan_top + 0.06, datum.seat_pan_centre.z + 0.05),
			Vector3(side * w * 0.29, pan_top + 0.09, datum.seat_pan_centre.z - 0.015),
			Vector3(side * w * 0.08, pan_top + 0.060, datum.seat_pan_centre.z + 0.03)])
		_ribbon(webbing, lap, 0.045)
	# Retain the former lap-buckle footprint, replacing solid blocks with
	# restrained open slots and a crossbar; neither a release lever nor labels.
	_adjuster(frame, hardware, Vector2(0.064, 0.051), 0.010,
		Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN),
			Vector3(0, pan_top + 0.077, datum.seat_pan_centre.z + 0.01)))

	var mesh := ArrayMesh.new()
	for surface in [frame, hardware, foam, cushion, webbing]:
		surface.index()
		surface.commit(mesh)
	var detail := MeshInstance3D.new()
	detail.name = "InstalledStructure"
	detail.mesh = mesh
	detail.set_meta("geometry_basis", "photo_fit_NASM2022_02293_02299")
	seat.add_child(detail)


static func _cushion() -> StandardMaterial3D:
	if _cushion_material == null:
		_cushion_material = CabinMaterials.get_material("seat_covering") as StandardMaterial3D
	return _cushion_material


static func _webbing() -> StandardMaterial3D:
	if _webbing_material == null:
		_webbing_material = CabinMaterials.get_material("restraint_webbing") as StandardMaterial3D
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
	_profile_walls(surface, outline, xf, -depth * 0.5, depth * 0.5)


## Exposed edges only. The foam under each cushion meets the existing
## shell and cushion backs without adding coplanar faces at either end.
static func _profile_walls(surface: SurfaceTool, outline: PackedVector2Array, xf: Transform3D,
		front: float, back: float) -> void:
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		_quad(surface, xf * Vector3(a.x, a.y, front), xf * Vector3(a.x, a.y, back),
			xf * Vector3(b.x, b.y, back), xf * Vector3(b.x, b.y, front))


## Shallow crown and perimeter binding stay inside the former pad's complete
## XY outline and depth. There is no added quilt pattern: the diamond quilting
## visible behind the seats belongs to cabin insulation, not these pale pads.
static func _contoured_pad(surface: SurfaceTool, binding: SurfaceTool, outline: PackedVector2Array, depth: float, xf: Transform3D) -> void:
	# Most of the old thickness remains a firm core. Only the front 8 mm
	# crowns, especially on the short head pads, rather than forming pillows.
	var crown := minf(depth * 0.28, 0.008)
	var core := depth - crown
	_profile(surface, outline, core, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, -core * 0.5)))
	var centre := Vector2.ZERO
	for point in outline:
		centre += point
	centre /= outline.size()
	var edge := PackedVector2Array()
	for i in outline.size():
		for step in 3:
			edge.append(outline[i].lerp(outline[(i + 1) % outline.size()], step / 3.0))
	var rings := [Vector2(1.0, 0.0), Vector2(0.995, 0.10), Vector2(0.97, 0.40),
		Vector2(0.85, 0.82), Vector2(0.55, 0.96), Vector2(0.22, 1.0)]
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for ring: Vector2 in rings:
		for point in edge:
			var xy := centre + (point - centre) * ring.x
			vertices.append(Vector3(xy.x, xy.y, -core - crown * ring.y))
	for row in range(rings.size() - 1):
		for i in edge.size():
			var a := row * edge.size() + i
			var b := row * edge.size() + (i + 1) % edge.size()
			indices.append_array(PackedInt32Array([a, b, b + edge.size(), a, b + edge.size(), a + edge.size()]))
	# A triangulated flat crown avoids radial triangles converging into a
	# visible star at the centre of a short rectangular head pad.
	var crown_indices := Geometry2D.triangulate_polygon(edge)
	for index in crown_indices:
		indices.append((rings.size() - 1) * edge.size() + index)
	_smooth_faces(surface, vertices, indices, xf)
	if binding == null:
		return
	# A roughly 2 mm bound edge, with sub-millimetre relief, follows the
	# cushion surface. It does not expand the old cushion's envelope.
	vertices = PackedVector3Array()
	indices = PackedInt32Array()
	for ring: Vector3 in [Vector3(0.993, 0.124, 0.0002), Vector3(0.988, 0.184, 0.0007), Vector3(0.983, 0.244, 0.0002)]:
		for point in edge:
			var xy := centre + (point - centre) * ring.x
			vertices.append(Vector3(xy.x, xy.y, -core - crown * ring.y - ring.z))
	for row in 2:
		for i in edge.size():
			var a := row * edge.size() + i
			var b := row * edge.size() + (i + 1) % edge.size()
			indices.append_array(PackedInt32Array([a, b, b + edge.size(), a, b + edge.size(), a + edge.size()]))
	_smooth_faces(binding, vertices, indices, xf)


static func _draped_route(points: PackedVector3Array) -> PackedVector3Array:
	var curve := PackedVector3Array([points[0]])
	for i in range(points.size() - 1):
		var start := points[i]
		var end := points[i + 1]
		# Short cubic handles round the supplied route through its anchors;
		# the centreline stays within 12 mm of each straight segment. The
		# small landing-clearance adjustments are explicit in build() above.
		var handle := minf(start.distance_to(end) * 0.22, 0.016)
		var a := start + (end - points[maxi(i - 1, 0)]).normalized() * handle
		var b := end - (points[mini(i + 2, points.size() - 1)] - start).normalized() * handle
		for step in range(1, 9):
			curve.append(start.bezier_interpolate(a, b, end, step / 8.0))
	return curve


static func _ribbon_frames(curve: PackedVector3Array) -> Array[Transform3D]:
	var frames: Array[Transform3D] = []
	# Lap straps predominantly cross seat X: start their width along Z.
	# Transport that frame continuously, instead of switching reference axes
	# near a horizontal tangent and sharply flipping the thin ribbon.
	var course := (curve[-1] - curve[0]).normalized()
	var across := Vector3.FORWARD if absf(course.x) > 0.7 else Vector3.RIGHT
	for i in curve.size():
		var along := (curve[mini(i + 1, curve.size() - 1)] - curve[maxi(i - 1, 0)]).normalized()
		across = (across - along * along.dot(across)).normalized()
		frames.append(Transform3D(Basis(across, along, across.cross(along).normalized()), curve[i]))
	return frames


static func _ribbon(surface: SurfaceTool, points: PackedVector3Array, width: float) -> Transform3D:
	var curve := _draped_route(points)
	var frames := _ribbon_frames(curve)
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in curve.size():
		var xf := frames[i]
		# A continuous thin section, with only 0.5 mm of widthwise camber,
		# replaces the disconnected 4 mm-thick rigid ribbon boxes.
		for z in [0.0012, -0.0012]:
			for x in [-width * 0.5, 0.0, width * 0.5]:
				vertices.append(xf * Vector3(x, 0, z + (0.0005 if x == 0.0 and z > 0 else 0.0)))
	for i in range(curve.size() - 1):
		var a := i * 6
		for col in 2:
			var k := a + col
			indices.append_array(PackedInt32Array([k, k+6, k+7, k, k+7, k+1,
				k+3, k+10, k+9, k+3, k+4, k+10]))
		# Keep the very thin edges separate from broad-face smoothing: their
		# normals must not turn inside-out at a rounded lap-strap bend.
		_quad(surface, vertices[a], vertices[a+3], vertices[a+9], vertices[a+6])
		_quad(surface, vertices[a+2], vertices[a+8], vertices[a+11], vertices[a+5])
	for col in 2:
		_quad(surface, vertices[col], vertices[col+1], vertices[col+4], vertices[col+3])
		var k := (curve.size() - 1) * 6 + col
		_quad(surface, vertices[k], vertices[k+3], vertices[k+4], vertices[k+1])
	_smooth_faces(surface, vertices, indices, Transform3D.IDENTITY)
	return frames[8]


static func _adjuster(metal: SurfaceTool, inset: SurfaceTool, size: Vector2, depth: float, xf: Transform3D) -> void:
	var outer := _clipped_rectangle(size.x, size.y, 0.0025)
	var inner := _clipped_rectangle(size.x - 0.007, size.y - 0.007, 0.0015)
	for i in outer.size():
		var j := (i + 1) % outer.size()
		for side in [-1.0, 1.0]:
			var z: float = side * depth * 0.5
			var a := xf * Vector3(outer[i].x, outer[i].y, z)
			var b := xf * Vector3(outer[j].x, outer[j].y, z)
			var c := xf * Vector3(inner[j].x, inner[j].y, z)
			var d := xf * Vector3(inner[i].x, inner[i].y, z)
			if side < 0:
				_quad(metal, a, b, c, d)
			else:
				_quad(metal, d, c, b, a)
		_quad(inset, xf * Vector3(outer[i].x, outer[i].y, -depth/2),
			xf * Vector3(outer[i].x, outer[i].y, depth/2),
			xf * Vector3(outer[j].x, outer[j].y, depth/2), xf * Vector3(outer[j].x, outer[j].y, -depth/2))
		_quad(inset, xf * Vector3(inner[j].x, inner[j].y, -depth/2),
			xf * Vector3(inner[j].x, inner[j].y, depth/2),
			xf * Vector3(inner[i].x, inner[i].y, depth/2), xf * Vector3(inner[i].x, inner[i].y, -depth/2))
	_box(metal, Vector3(size.x - 0.006, 0.004, depth), xf)


static func _smooth_faces(surface: SurfaceTool, vertices: PackedVector3Array, indices: PackedInt32Array, xf: Transform3D) -> void:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		var b := vertices[indices[i + 1]]
		var c := vertices[indices[i + 2]]
		var normal := (c - a).cross(b - a)
		for j in 3:
			normals[indices[i + j]] += normal
	for index in indices:
		surface.set_normal((xf.basis * normals[index]).normalized())
		surface.add_vertex(xf * vertices[index])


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
