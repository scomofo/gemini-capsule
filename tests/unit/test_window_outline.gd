## Hatch window pane shape (register D7): the TN D-3669 14 x 8 in extent,
## carried by an "approximately elliptical" truncated outline whose narrow
## end sits where CabinDatum.window_narrow_end_inboard puts it.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const SIZE := Vector2(0.356, 0.203)


func _extent(points: PackedVector2Array) -> Rect2:
	var r := Rect2(points[0], Vector2.ZERO)
	for p in points:
		r = r.expand(p)
	return r


func _height_at(points: PackedVector2Array, x: float) -> float:
	var lo := INF
	var hi := -INF
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		if (a.x - x) * (b.x - x) <= 0.0 and not is_equal_approx(a.x, b.x):
			var y := lerpf(a.y, b.y, (x - a.x) / (b.x - a.x))
			lo = minf(lo, y)
			hi = maxf(hi, y)
	return hi - lo


func test_outline_spans_exactly_the_sourced_extent() -> void:
	for narrow in [-1.0, 1.0]:
		var r := _extent(CabinWindowOutline.points(SIZE, narrow))
		assert_almost_eq(r.size.x, SIZE.x, 1e-3, "14 in across")
		assert_almost_eq(r.size.y, SIZE.y, 1e-3, "8 in along")
		assert_almost_eq(r.get_center().x, 0.0, 1e-3, "centred on the window datum")
		assert_almost_eq(r.get_center().y, 0.0, 1e-3)


func test_shape_is_a_truncated_ellipse_not_a_rectangle() -> void:
	var outline := CabinWindowOutline.points(SIZE, 1.0)
	var half := SIZE.x * 0.5
	# Narrow, rounded end at +X; blunt end at -X.
	var near_tip := _height_at(outline, half * 0.8)
	var near_blunt := _height_at(outline, -half * 0.8)
	assert_lt(near_tip, SIZE.y * 0.65, "narrow end tapers")
	assert_gt(near_blunt, SIZE.y * 0.7, "blunt end stays tall")
	assert_false(CabinWindowOutline.contains(SIZE, 1.0, Vector2(half, SIZE.y * 0.5) * 0.98),
		"no glass in the narrow-end corner of the extent")
	for p in outline:
		assert_true(CabinWindowOutline.contains(SIZE, 1.0, p * 0.995),
			"rounded outline lies within the analytic shape the wall shader cuts")
	var mirrored := CabinWindowOutline.points(SIZE, -1.0)
	assert_almost_eq(_height_at(mirrored, -half * 0.8), near_tip, 1e-4, "mirror image")


func test_cabin_places_narrow_ends_per_the_owner_datum() -> void:
	for inboard in [true, false]:
		var cabin: Node3D = CABIN.instantiate()
		cabin.datum = CabinDatum.new()
		cabin.datum.window_narrow_end_inboard = inboard
		add_child_autofree(cabin)
		for pair in [["L", -1.0], ["R", 1.0]]:
			var window := cabin.get_node("Hatch" + pair[0] + "/Plate/Window") as MeshInstance3D
			var sign: float = window.get_meta("narrow_sign")
			var inboard_sign: float = -pair[1]
			assert_eq(sign, inboard_sign if inboard else -inboard_sign,
				"%s: narrow end %s" % [pair[0], "inboard" if inboard else "outboard"])
			var faces := window.mesh.get_faces()
			var tip := 0.0
			for v in faces:
				if sign * v.x > tip:
					tip = sign * v.x
			assert_almost_eq(tip, cabin.datum.window_size.x * 0.5, 1e-3, pair[0] + ": pane reaches the narrow end")


func test_bezel_and_lip_rings_are_bounded() -> void:
	# Rays cast through float32 outline vertices once missed every edge and
	# left infinite vertices, which swept the rings through the whole cabin.
	for narrow in [-1.0, 1.0]:
		var outline := CabinWindowOutline.points(SIZE, narrow)
		var bezel := CabinWindowOutline.ring_mesh(CabinWindowOutline.rect(SIZE), outline, -0.015, 0.015).get_aabb()
		assert_almost_eq(bezel.size.x, SIZE.x, 1e-4, "bezel fills exactly the plate hole")
		assert_almost_eq(bezel.size.z, SIZE.y, 1e-4)
		var lip := CabinWindowOutline.ring_mesh(CabinWindowOutline.points(SIZE, narrow, 0.013),
			outline, -0.035, -0.016).get_aabb()
		assert_almost_eq(lip.size.x, SIZE.x + 0.026, 2e-3, "lip is a 13 mm band round the pane")
		assert_almost_eq(lip.size.z, SIZE.y + 0.026, 2e-3)
