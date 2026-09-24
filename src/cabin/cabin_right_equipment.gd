## Visual-only right-wing equipment. Source: SEDR 300 Vol. I Fig. 3-5
## sheet 3 (S/C 4), checked against NASM A19670209000 cockpit imagery.
## Equipment identities/adjacency are sourced; all mesh dimensions and local
## placements are provisional photo fits. Existing cockpit rows remain intact.
class_name CabinRightEquipment
extends RefCounted

static var _ink: StandardMaterial3D
static var _ivory: StandardMaterial3D


static func build(cabin: Node3D) -> void:
	var panel: Node3D = cabin.panel_node("RightInstrumentPanel")
	if panel == null:
		return
	var previous := panel.get_node_or_null("RightEquipment")
	if previous != null:
		panel.remove_child(previous)
		previous.queue_free()
	var root := Node3D.new()
	root.name = "RightEquipment"
	root.set_meta("visual_only", true)
	root.set_meta("source", "SEDR300_VOL1_FIG3-5_SHEET3_SC4_P3-23; NASM-A19670209000")
	root.set_meta("status", "photo_fit_unpowered_placeholder")
	root.set_meta("attitude_reference", "parked reference pose; not live telemetry")
	panel.add_child(root)
	var housing := _surface(CabinMaterials.get_material("bezel"))
	var metal := _surface(CabinMaterials.get_material("hatch"))
	var ink := _surface(_face_material())
	var ivory := _surface(_ivory_material())

	# The 120 mm square FDAI housing is the dominant right-wing instrument.
	# Its parked face deliberately has no channel subscription or fake values.
	# Group centres are the sheet 3 drawing positions (frame pixels, see
	# CabinPanelStructure.pilot_wing_point); housings keep their fitted sizes.
	var fdai := CabinPanelStructure.pilot_wing_point(Vector2(875, 872))
	_square_aperture(housing, fdai, 0.120, 0.045, 0.002, 0.024)
	_aperture_lip(housing, fdai)
	_ring(metal, fdai, 0.0443, 0.0434, 0.02725)
	_ball_face(ink, ivory, fdai, 0.043)
	_screws(metal, ink, fdai, Vector2(0.105, 0.105), 0.024)
	# Small upper round instrument: sheet 3 supports its silhouette but its
	# identity is not settled here. Tick art only; no invented legend/needle.
	var secondary := CabinPanelStructure.pilot_wing_point(Vector2(1165, 800))
	_box(housing, Vector3(0.048, 0.048, 0.013), Vector3(secondary.x, secondary.y, 0.008))
	_disc(ink, secondary, 0.020, 0.016)
	_ring(metal, secondary, 0.022, 0.020, 0.017)
	for i in 12:
		var a := float(i) * TAU / 12.0
		_line(ivory, secondary + Vector2(cos(a), sin(a)) * 0.015,
			secondary + Vector2(cos(a), sin(a)) * 0.018, 0.0007, 0.018)
	_screws(metal, ink, secondary, Vector2(0.040, 0.040), 0.0145)

	# The actual NASM face resolves this rectangle as two selector handles,
	# not a second attitude display. Parked geometry only, without actions.
	var rate := CabinPanelStructure.pilot_wing_point(Vector2(1215, 1000))
	_box(housing, Vector3(0.052, 0.065, 0.016), Vector3(rate.x, rate.y, 0.009))
	_box(ink, Vector3(0.042, 0.053, 0.001), Vector3(rate.x, rate.y, 0.018))
	for x in [-0.012, 0.012]:
		_disc(metal, rate + Vector2(x, -0.010), 0.009, 0.020)
		_disc(ink, rate + Vector2(x, -0.010), 0.008, 0.021)
		_bevelled_box(ink, Vector3(0.006, 0.020, 0.010), Vector3(rate.x + x, rate.y - 0.006, 0.025), 0.001)
	_label(root, "PlatformSelector", "PLAT\nRDR COMP", Vector3(rate.x - 0.012, rate.y + 0.016, 0.020), 0.0030)
	_label(root, "RateSelector", "MIX\nRATE ATT", Vector3(rate.x + 0.012, rate.y + 0.016, 0.020), 0.0030)
	_screws(metal, ink, rate, Vector2(0.044, 0.057), 0.017)

	# Lower computer interface. The ADDRESS/MESSAGE slots remain blank.
	# Decorative pushbuttons/keycaps have no collision or input behaviour.
	var computer := CabinPanelStructure.pilot_wing_point(Vector2(860, 1240))
	_box(housing, Vector3(0.130, 0.070, 0.013), Vector3(computer.x, computer.y, 0.008))
	_box(ink, Vector3(0.119, 0.023, 0.002), Vector3(computer.x, computer.y + 0.013, 0.016))
	for i in 10:
		var x := computer.x - 0.053 + float(i) * 0.0118
		# Recess frames only: the readout carries no fabricated current value.
		_line(metal, Vector2(x, computer.y + 0.004), Vector2(x, computer.y + 0.021), 0.0005, 0.0175)
	_label(root, "AddressMessage", "ADDRESS        MESSAGE", Vector3(computer.x, computer.y + 0.027, 0.018), 0.0045)
	for i in 3:
		var pos := Vector2(computer.x - 0.010 + float(i) * 0.030, computer.y - 0.018)
		_bevelled_box(metal, Vector3(0.024, 0.018, 0.006), Vector3(pos.x, pos.y, 0.019), 0.0008)
		_label(root, "ComputerKey" + str(i), ["READ\nOUT", "CLEAR", "ENTER"][i],
			Vector3(pos.x, pos.y, 0.0225), 0.0034, true)
	_disc(metal, computer + Vector2(-0.047, -0.018), 0.008, 0.020)
	_disc(ink, computer + Vector2(-0.047, -0.018), 0.005, 0.021)
	_label(root, "ComputerOn", "ON", Vector3(computer.x - 0.047, computer.y - 0.005, 0.018), 0.0030)
	_label(root, "ComputerOff", "OFF", Vector3(computer.x - 0.047, computer.y - 0.030, 0.018), 0.0030)
	_screws(metal, ink, computer, Vector2(0.119, 0.059), 0.0145)

	# The fitted keypad housing is 12 mm taller than drawn; its centre sits
	# 5 px lower than drawn so it clears the selector box above.
	var keypad := CabinPanelStructure.pilot_wing_point(Vector2(1210, 1252))
	_box(housing, Vector3(0.070, 0.092, 0.014), Vector3(keypad.x, keypad.y, 0.009))
	for row in 3:
		var y := keypad.y + 0.026 - float(row) * 0.023
		for col in 3:
			var x := keypad.x - 0.022 + float(col) * 0.022
			_bevelled_box(metal, Vector3(0.018, 0.019, 0.007), Vector3(x, y, 0.020), 0.0008)
			# Glyph meshes share the ink batch, so each numeral is centred on
			# its own key without relying on proportional-font space widths.
			_text_mesh(ink, str(7 - row * 3 + col), Vector3(x, y, 0.024), 0.0060)
	_bevelled_box(metal, Vector3(0.045, 0.012, 0.006), Vector3(keypad.x, keypad.y - 0.036, 0.020), 0.0008)
	_label(root, "ZeroKey", "ZERO", Vector3(keypad.x, keypad.y - 0.036, 0.024), 0.0042, true)
	_screws(metal, ink, keypad, Vector2(0.062, 0.084), 0.016)

	var mesh := ArrayMesh.new()
	for surface in [housing, metal, ink, ivory]:
		surface.index()
		surface.commit(mesh)
	var detail := MeshInstance3D.new()
	detail.name = "EquipmentFacesAndHousings"
	detail.mesh = mesh
	root.add_child(detail)


static func _face_material() -> StandardMaterial3D:
	if _ink == null:
		_ink = StandardMaterial3D.new()
		_ink.albedo_color = Color(0.025, 0.026, 0.027)
		_ink.roughness = 0.72
	return _ink


static func _ivory_material() -> StandardMaterial3D:
	if _ivory == null:
		_ivory = StandardMaterial3D.new()
		_ivory.albedo_color = CabinMaterials.lettering_colour()
		_ivory.roughness = 0.75
	return _ivory


static func _label(root: Node3D, node_name: String, text: String, pos: Vector3,
		height: float, dark: bool = false) -> void:
	var label := Label3D.new()
	label.name = node_name
	label.text = text
	label.position = pos
	label.font_size = 64
	label.pixel_size = height / 64.0
	label.outline_size = 0
	label.modulate = Color(0.025, 0.026, 0.027) if dark else CabinMaterials.lettering_colour()
	label.no_depth_test = false
	root.add_child(label)


static func _surface(material: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	return surface


static func _text_mesh(surface: SurfaceTool, text: String, pos: Vector3, height: float) -> void:
	var text_mesh := TextMesh.new()
	text_mesh.font = ThemeDB.fallback_font
	text_mesh.font_size = 64
	text_mesh.pixel_size = height / 64.0
	text_mesh.curve_step = 4.0
	text_mesh.depth = 0.0001
	text_mesh.text = text
	text_mesh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_mesh.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var faces := text_mesh.get_faces()
	for i in range(0, faces.size(), 3):
		_triangle(surface, faces[i] + pos, faces[i + 1] + pos, faces[i + 2] + pos)


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	surface.set_normal((c - a).cross(b - a).normalized())
	for p in [a, b, c]:
		surface.set_uv(Vector2(p.x, p.y))
		surface.add_vertex(p)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangle(surface, a, b, c)
	_triangle(surface, a, c, d)


static func _box(surface: SurfaceTool, size: Vector3, pos: Vector3) -> void:
	var box := BoxMesh.new()
	box.size = size
	var faces := box.get_faces()
	for i in range(0, faces.size(), 3):
		_triangle(surface, faces[i] + pos, faces[i + 1] + pos, faces[i + 2] + pos)


static func _disc(surface: SurfaceTool, pos: Vector2, radius: float, z: float) -> void:
	for i in 32:
		var a := float(i) * TAU / 32.0
		var b := float(i + 1) * TAU / 32.0
		_triangle(surface, Vector3(pos.x, pos.y, z),
			Vector3(pos.x + cos(b) * radius, pos.y + sin(b) * radius, z),
			Vector3(pos.x + cos(a) * radius, pos.y + sin(a) * radius, z))


static func _ring(surface: SurfaceTool, pos: Vector2, outer: float, inner: float, z: float) -> void:
	for i in 32:
		var a := Vector2(cos(float(i) * TAU / 32.0), sin(float(i) * TAU / 32.0))
		var b := Vector2(cos(float(i + 1) * TAU / 32.0), sin(float(i + 1) * TAU / 32.0))
		_quad(surface, Vector3(pos.x + a.x * inner, pos.y + a.y * inner, z),
			Vector3(pos.x + b.x * inner, pos.y + b.y * inner, z),
			Vector3(pos.x + b.x * outer, pos.y + b.y * outer, z),
			Vector3(pos.x + a.x * outer, pos.y + a.y * outer, z))


static func _square_aperture(surface: SurfaceTool, pos: Vector2, size: float, radius: float,
		back: float, front: float) -> void:
	for i in 32:
		var a := Vector2(cos(float(i) * TAU / 32.0), sin(float(i) * TAU / 32.0))
		var b := Vector2(cos(float(i + 1) * TAU / 32.0), sin(float(i + 1) * TAU / 32.0))
		var oa := pos + _clipped_square_edge(a, size * 0.5, 0.006)
		var ob := pos + _clipped_square_edge(b, size * 0.5, 0.006)
		var fa := pos + _clipped_square_edge(a, size * 0.5 - 0.0015, 0.0045)
		var fb := pos + _clipped_square_edge(b, size * 0.5 - 0.0015, 0.0045)
		var ia := pos + a * radius
		var ib := pos + b * radius
		_quad(surface, Vector3(ia.x, ia.y, front), Vector3(ib.x, ib.y, front),
			Vector3(fb.x, fb.y, front), Vector3(fa.x, fa.y, front))
		_quad(surface, Vector3(fa.x, fa.y, front), Vector3(fb.x, fb.y, front),
			Vector3(ob.x, ob.y, front - 0.003), Vector3(oa.x, oa.y, front - 0.003))
		_quad(surface, Vector3(oa.x, oa.y, front - 0.003), Vector3(ob.x, ob.y, front - 0.003),
			Vector3(ob.x, ob.y, back), Vector3(oa.x, oa.y, back))


static func _clipped_square_edge(direction: Vector2, half_size: float, corner: float) -> Vector2:
	return direction * minf(half_size / maxf(absf(direction.x), absf(direction.y)),
		(2.0 * half_size - corner) / (absf(direction.x) + absf(direction.y)))


static func _aperture_lip(surface: SurfaceTool, pos: Vector2) -> void:
	# The reference shows a rounded dark lip and a thin metallic inner rim.
	var profile := [Vector2(0.048, 0.024), Vector2(0.0467, 0.0265),
		Vector2(0.0445, 0.0272), Vector2(0.043, 0.0265)]
	for row in range(profile.size() - 1):
		for i in 32:
			var a := Vector2(cos(float(i) * TAU / 32.0), sin(float(i) * TAU / 32.0))
			var b := Vector2(cos(float(i + 1) * TAU / 32.0), sin(float(i + 1) * TAU / 32.0))
			var outer: Vector2 = profile[row]
			var inner: Vector2 = profile[row + 1]
			_quad(surface, Vector3(pos.x + a.x * inner.x, pos.y + a.y * inner.x, inner.y),
				Vector3(pos.x + b.x * inner.x, pos.y + b.y * inner.x, inner.y),
				Vector3(pos.x + b.x * outer.x, pos.y + b.y * outer.x, outer.y),
				Vector3(pos.x + a.x * outer.x, pos.y + a.y * outer.x, outer.y))


static func _bevelled_box(surface: SurfaceTool, size: Vector3, pos: Vector3, bevel: float) -> void:
	var outline := PackedVector2Array([
		Vector2(-size.x * 0.5 + bevel, -size.y * 0.5), Vector2(size.x * 0.5 - bevel, -size.y * 0.5),
		Vector2(size.x * 0.5, -size.y * 0.5 + bevel), Vector2(size.x * 0.5, size.y * 0.5 - bevel),
		Vector2(size.x * 0.5 - bevel, size.y * 0.5), Vector2(-size.x * 0.5 + bevel, size.y * 0.5),
		Vector2(-size.x * 0.5, size.y * 0.5 - bevel), Vector2(-size.x * 0.5, -size.y * 0.5 + bevel),
	])
	var inset := Vector2((size.x - bevel * 2.0) / size.x, (size.y - bevel * 2.0) / size.y)
	for i in 8:
		var a := outline[i]
		var b := outline[(i + 1) % 8]
		var top_a := pos + Vector3(a.x * inset.x, a.y * inset.y, size.z * 0.5)
		var top_b := pos + Vector3(b.x * inset.x, b.y * inset.y, size.z * 0.5)
		var rim_a := pos + Vector3(a.x, a.y, size.z * 0.5 - bevel)
		var rim_b := pos + Vector3(b.x, b.y, size.z * 0.5 - bevel)
		_triangle(surface, pos + Vector3(0, 0, size.z * 0.5), top_b, top_a)
		_quad(surface, top_a, top_b, rim_b, rim_a)
		_quad(surface, rim_a, rim_b, pos + Vector3(b.x, b.y, -size.z * 0.5),
			pos + Vector3(a.x, a.y, -size.z * 0.5))


static func _line(surface: SurfaceTool, a: Vector2, b: Vector2, width: float, z: float) -> void:
	var cross_axis := Vector2(-(b - a).y, (b - a).x).normalized() * width * 0.5
	_quad(surface, Vector3(a.x - cross_axis.x, a.y - cross_axis.y, z),
		Vector3(a.x + cross_axis.x, a.y + cross_axis.y, z),
		Vector3(b.x + cross_axis.x, b.y + cross_axis.y, z),
		Vector3(b.x - cross_axis.x, b.y - cross_axis.y, z))


static func _screws(metal: SurfaceTool, ink: SurfaceTool, pos: Vector2, spacing: Vector2, seat_z: float) -> void:
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			var centre := pos + Vector2(x, y) * spacing * 0.5
			# Broad, domed heads replace flat white dots; the dark slot remains
			# unlabelled, as on the photographed equipment mounting screws.
			for i in 12:
				var a := Vector2(cos(float(i) * TAU / 12.0), sin(float(i) * TAU / 12.0))
				var b := Vector2(cos(float(i + 1) * TAU / 12.0), sin(float(i + 1) * TAU / 12.0))
				_quad(metal, Vector3(centre.x + a.x * 0.0014, centre.y + a.y * 0.0014, seat_z + 0.001),
					Vector3(centre.x + b.x * 0.0014, centre.y + b.y * 0.0014, seat_z + 0.001),
					Vector3(centre.x + b.x * 0.0024, centre.y + b.y * 0.0024, seat_z),
					Vector3(centre.x + a.x * 0.0024, centre.y + a.y * 0.0024, seat_z))
				_triangle(metal, Vector3(centre.x, centre.y, seat_z + 0.0012),
					Vector3(centre.x + b.x * 0.0014, centre.y + b.y * 0.0014, seat_z + 0.001),
					Vector3(centre.x + a.x * 0.0014, centre.y + a.y * 0.0014, seat_z + 0.001))
			_line(ink, centre - Vector2(0.0015, 0), centre + Vector2(0.0015, 0), 0.0004, seat_z + 0.00135)


static func _ball_face(ink: SurfaceTool, ivory: SurfaceTool, pos: Vector2, radius: float) -> void:
	# A spherical cap gives the parked globe true curvature and changing
	# normals. The grid follows that same sphere, without invented telemetry.
	var sphere_radius := _globe_radius(radius)
	var sphere_centre := Vector3(pos.x, pos.y, 0.0394 - sphere_radius)
	for ring in 8:
		var inner := float(ring) * radius / 8.0
		var outer := float(ring + 1) * radius / 8.0
		for i in 64:
			var a := float(i) * TAU / 64.0
			var b := float(i + 1) * TAU / 64.0
			var surface := ivory if sin((a + b) * 0.5) > 0.0 else ink
			var ia := _globe_point(pos, Vector2(cos(a), sin(a)) * inner, radius)
			var ib := _globe_point(pos, Vector2(cos(b), sin(b)) * inner, radius)
			var oa := _globe_point(pos, Vector2(cos(a), sin(a)) * outer, radius)
			var ob := _globe_point(pos, Vector2(cos(b), sin(b)) * outer, radius)
			_globe_triangle(surface, ia, ob, oa, sphere_centre)
			if ring > 0:
				_globe_triangle(surface, ia, ib, ob, sphere_centre)
	for y in [-0.028, -0.014, 0.0, 0.014, 0.028]:
		var extent := sqrt(radius * radius - y * y) * 0.95
		for step in 16:
			var a := Vector2(lerpf(-extent, extent, float(step) / 16.0), y)
			var b := Vector2(lerpf(-extent, extent, float(step + 1) / 16.0), y)
			_globe_line(ivory if y <= 0 else ink, pos, a, b, radius)
	for x in [-0.020, 0.0, 0.020]:
		var longitude := asin(x / sphere_radius)
		var extent := sqrt((radius * radius - x * x) / pow(cos(longitude), 2.0)) * 0.95
		for half: float in [-1.0, 1.0]:
			for step in 12:
				var ya := half * extent * float(step) / 12.0
				var yb := half * extent * float(step + 1) / 12.0
				var a := Vector2(sin(longitude) * sqrt(sphere_radius * sphere_radius - ya * ya), ya)
				var b := Vector2(sin(longitude) * sqrt(sphere_radius * sphere_radius - yb * yb), yb)
				_globe_line(ink if half > 0.0 else ivory, pos, a, b, radius)


static func _globe_radius(aperture: float) -> float:
	# A 14.8 mm rise leaves every point, including the grid, below 40 mm.
	return (aperture * aperture + 0.0148 * 0.0148) / (2.0 * 0.0148)


static func _globe_point(pos: Vector2, local: Vector2, radius: float, lift: float = 0.0) -> Vector3:
	var sphere_radius := _globe_radius(radius)
	return Vector3(pos.x + local.x, pos.y + local.y,
		0.0394 - sphere_radius + sqrt(maxf(0.0, sphere_radius * sphere_radius - local.length_squared())) + lift)


static func _globe_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, centre: Vector3) -> void:
	for point in [a, b, c]:
		surface.set_normal((point - centre).normalized())
		surface.set_uv(Vector2(point.x, point.y))
		surface.add_vertex(point)


static func _globe_line(surface: SurfaceTool, pos: Vector2, a: Vector2, b: Vector2, radius: float) -> void:
	var side := Vector2(-(b - a).y, (b - a).x).normalized() * 0.0003
	_quad(surface, _globe_point(pos, a - side, radius, 0.00025),
		_globe_point(pos, a + side, radius, 0.00025),
		_globe_point(pos, b + side, radius, 0.00025),
		_globe_point(pos, b - side, radius, 0.00025))
