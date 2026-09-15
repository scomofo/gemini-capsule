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
	var fdai := Vector2(0.082, 0.035)
	_square_aperture(housing, fdai, 0.120, 0.045, 0.002, 0.024)
	_ring(metal, fdai, 0.0465, 0.0445, 0.026)
	_ball_face(ink, ivory, fdai, 0.043)
	_screws(metal, ink, fdai, Vector2(0.105, 0.105))
	# Small upper round instrument: sheet 3 supports its silhouette but its
	# identity is not settled here. Tick art only; no invented legend/needle.
	var secondary := Vector2(0.172, 0.085)
	_box(housing, Vector3(0.048, 0.048, 0.013), Vector3(secondary.x, secondary.y, 0.008))
	_disc(ink, secondary, 0.020, 0.016)
	_ring(metal, secondary, 0.022, 0.020, 0.017)
	for i in 12:
		var a := float(i) * TAU / 12.0
		_line(ivory, secondary + Vector2(cos(a), sin(a)) * 0.015,
			secondary + Vector2(cos(a), sin(a)) * 0.018, 0.0007, 0.018)
	_screws(metal, ink, secondary, Vector2(0.040, 0.040))

	# The actual NASM face resolves this rectangle as two selector handles,
	# not a second attitude display. Parked geometry only, without actions.
	var rate := Vector2(0.172, 0.005)
	_box(housing, Vector3(0.052, 0.065, 0.016), Vector3(rate.x, rate.y, 0.009))
	_box(ink, Vector3(0.042, 0.053, 0.001), Vector3(rate.x, rate.y, 0.018))
	for x in [-0.012, 0.012]:
		_disc(metal, rate + Vector2(x, -0.010), 0.009, 0.020)
		_disc(ink, rate + Vector2(x, -0.010), 0.008, 0.021)
		_box(ink, Vector3(0.006, 0.020, 0.010), Vector3(rate.x + x, rate.y - 0.006, 0.025))
	_label(root, "PlatformSelector", "PLAT\nRDR COMP", Vector3(rate.x - 0.012, rate.y + 0.016, 0.020), 0.0030)
	_label(root, "RateSelector", "MIX\nRATE ATT", Vector3(rate.x + 0.012, rate.y + 0.016, 0.020), 0.0030)
	_screws(metal, ink, rate, Vector2(0.044, 0.057))

	# Lower computer interface. The ADDRESS/MESSAGE slots remain blank.
	# Decorative pushbuttons/keycaps have no collision or input behaviour.
	var computer := Vector2(0.055, -0.128)
	_box(housing, Vector3(0.130, 0.070, 0.013), Vector3(computer.x, computer.y, 0.008))
	_box(ink, Vector3(0.119, 0.023, 0.002), Vector3(computer.x, computer.y + 0.013, 0.016))
	for i in 10:
		var x := computer.x - 0.053 + float(i) * 0.0118
		# Recess frames only: the readout carries no fabricated current value.
		_line(metal, Vector2(x, computer.y + 0.004), Vector2(x, computer.y + 0.021), 0.0005, 0.0175)
	_label(root, "AddressMessage", "ADDRESS        MESSAGE", Vector3(computer.x, computer.y + 0.027, 0.018), 0.0045)
	for i in 3:
		var pos := Vector2(computer.x - 0.010 + float(i) * 0.030, computer.y - 0.018)
		_box(metal, Vector3(0.024, 0.018, 0.006), Vector3(pos.x, pos.y, 0.019))
		_label(root, "ComputerKey" + str(i), ["READ\nOUT", "CLEAR", "ENTER"][i],
			Vector3(pos.x, pos.y, 0.0225), 0.0034, true)
	_disc(metal, computer + Vector2(-0.047, -0.018), 0.008, 0.020)
	_disc(ink, computer + Vector2(-0.047, -0.018), 0.005, 0.021)
	_label(root, "ComputerOn", "ON", Vector3(computer.x - 0.047, computer.y - 0.005, 0.018), 0.0030)
	_label(root, "ComputerOff", "OFF", Vector3(computer.x - 0.047, computer.y - 0.030, 0.018), 0.0030)
	_screws(metal, ink, computer, Vector2(0.119, 0.059))

	var keypad := Vector2(0.170, -0.125)
	_box(housing, Vector3(0.070, 0.092, 0.014), Vector3(keypad.x, keypad.y, 0.009))
	for row in 3:
		var y := keypad.y + 0.026 - float(row) * 0.023
		for col in 3:
			var x := keypad.x - 0.022 + float(col) * 0.022
			_box(metal, Vector3(0.018, 0.019, 0.007), Vector3(x, y, 0.020))
			# Glyph meshes share the ink batch, so each numeral is centred on
			# its own key without relying on proportional-font space widths.
			_text_mesh(ink, str(7 - row * 3 + col), Vector3(x, y, 0.024), 0.0060)
	_box(metal, Vector3(0.045, 0.012, 0.006), Vector3(keypad.x, keypad.y - 0.036, 0.020))
	_label(root, "ZeroKey", "ZERO", Vector3(keypad.x, keypad.y - 0.036, 0.024), 0.0042, true)
	_screws(metal, ink, keypad, Vector2(0.062, 0.084))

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
		var oa := pos + a * (size * 0.5 / maxf(absf(a.x), absf(a.y)))
		var ob := pos + b * (size * 0.5 / maxf(absf(b.x), absf(b.y)))
		var ia := pos + a * radius
		var ib := pos + b * radius
		_quad(surface, Vector3(ia.x, ia.y, front), Vector3(ib.x, ib.y, front),
			Vector3(ob.x, ob.y, front), Vector3(oa.x, oa.y, front))
		_quad(surface, Vector3(oa.x, oa.y, front), Vector3(ob.x, ob.y, front),
			Vector3(ob.x, ob.y, back), Vector3(oa.x, oa.y, back))


static func _line(surface: SurfaceTool, a: Vector2, b: Vector2, width: float, z: float) -> void:
	var cross_axis := Vector2(-(b - a).y, (b - a).x).normalized() * width * 0.5
	_quad(surface, Vector3(a.x - cross_axis.x, a.y - cross_axis.y, z),
		Vector3(a.x + cross_axis.x, a.y + cross_axis.y, z),
		Vector3(b.x + cross_axis.x, b.y + cross_axis.y, z),
		Vector3(b.x - cross_axis.x, b.y - cross_axis.y, z))


static func _screws(metal: SurfaceTool, ink: SurfaceTool, pos: Vector2, spacing: Vector2) -> void:
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			var centre := pos + Vector2(x, y) * spacing * 0.5
			_disc(metal, centre, 0.0024, 0.025)
			_line(ink, centre - Vector2(0.0015, 0), centre + Vector2(0.0015, 0), 0.0004, 0.0255)


static func _ball_face(ink: SurfaceTool, ivory: SurfaceTool, pos: Vector2, radius: float) -> void:
	# A shallow split face suggests the globe without pretending to receive
	# live attitude. Static grid only; no added needle, flags or numeric value.
	for i in 64:
		var a := float(i) * TAU / 64.0
		var b := float(i + 1) * TAU / 64.0
		var surface := ivory if sin((a + b) * 0.5) > 0.0 else ink
		_triangle(surface, Vector3(pos.x, pos.y, 0.030),
			Vector3(pos.x + cos(b) * radius, pos.y + sin(b) * radius, 0.026),
			Vector3(pos.x + cos(a) * radius, pos.y + sin(a) * radius, 0.026))
	for y in [-0.028, -0.014, 0.0, 0.014, 0.028]:
		var extent := sqrt(radius * radius - y * y) * 0.95
		_line(ivory if y <= 0 else ink, pos + Vector2(-extent, y), pos + Vector2(extent, y), 0.0006, 0.031)
	for x in [-0.020, 0.0, 0.020]:
		var extent := sqrt(radius * radius - x * x) * 0.95
		_line(ink, pos + Vector2(x, 0.0), pos + Vector2(x, extent), 0.0006, 0.031)
		_line(ivory, pos + Vector2(x, -extent), pos + Vector2(x, 0.0), 0.0006, 0.031)
