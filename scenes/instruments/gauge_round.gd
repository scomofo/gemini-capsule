## Round analogue gauge with one or two needles. Each needle maps a bus
## channel (SI) through a named unit conversion and a linear or curve
## calibration onto a sweep of the dial. Needle geometry is real so it
## reads correctly in VR.
extends Node3D

@export var channel: String = ""
@export var channel2: String = ""            ## optional second needle
@export var converter: String = "none"       ## see Units.convert
@export var min_value: float = 0.0           ## display units
@export var max_value: float = 100.0
@export var min_angle_deg: float = -135.0    ## needle angle at min (CW positive)
@export var max_angle_deg: float = 135.0
## Optional non-linear scale: maps normalised value (0..1) to normalised sweep.
@export var calibration: Curve
## Drawn dial as "value:angle" pairs in rising value order (angle CW positive
## from the top). When set, the needle interpolates between them and each is
## a numbered mark, replacing the linear min/max sweep and its eleven marks.
@export var scale_points: PackedStringArray = PackedStringArray()
## Unpowered gauges park at min; set to a bus voltage channel to model it.
@export var power_channel: String = ""
@export var power_min_volts: float = 20.0
## Provisional presentation; the bus binding and calibration stay identical.
@export_enum("round", "vertical") var face_style: String = "round"
@export var face_caption: String = ""
## Estimated print intervals in display units. They do not change needle
## calibration. A positive scale_step numbers each interval of a round dial.
## A divisor shortens the printed values and requires a matching face legend.
@export var scale_step := 0.0
@export var minor_step := 0.0
@export var scale_divisor := 1.0

const VERTICAL_MIN_Y := -0.052
const VERTICAL_MAX_Y := 0.052

var value: float = 0.0
var value2: float = 0.0
var _powered: bool = true
var _response_s := 0.0
var _last_get := -INF
var _drawn := Vector2.ZERO
var _target := Vector2.ZERO

@onready var _needle: Node3D = $Needle
@onready var _needle2: Node3D = get_node_or_null("Needle2")


func _ready() -> void:
	_apply_face()
	if face_style == "vertical":
		_build_vertical_face()
	else:
		_build_scale()
	if _needle2:
		_needle2.visible = channel2 != ""
	if channel != "":
		Bus.subscribe(channel, _on_value)
	if channel2 != "":
		Bus.subscribe(channel2, _on_value2)
	if power_channel != "":
		Bus.subscribe(power_channel, _on_power)
	_update()


## Provisional presentation of the existing display range, not a sourced
## instrument-face drawing. Batch each weight of print in one MultiMesh.
func _build_scale() -> void:
	var bezel: MeshInstance3D = $Bezel
	bezel.transform = Transform3D.IDENTITY
	bezel.mesh = _round_bezel_mesh()
	bezel.material_override = CabinMaterials.get_material("bezel")
	var ink := StandardMaterial3D.new()
	ink.albedo_color = CabinMaterials.lettering_colour()
	ink.roughness = 0.9
	var mark := BoxMesh.new()
	mark.size = Vector3.ONE
	mark.material = ink
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mark
	var marks := _mark_values()
	instances.instance_count = marks.size()
	var ticks := MultiMeshInstance3D.new()
	ticks.name = "ScaleMarks"
	ticks.multimesh = instances
	ticks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ticks)
	var numerals := Node3D.new()
	numerals.name = "Numerals"
	add_child(numerals)
	for i in marks.size():
		var display: float = marks[i]
		var angle := deg_to_rad(scale_angle_for(display))
		var major := scale_step > 0.0 or i % 5 == 0 or not scale_points.is_empty()
		var length := 0.0036 if major else 0.0020
		var radius := 0.025 - length / 2.0
		var basis := Basis(Vector3.BACK, -angle) * Basis.from_scale(Vector3(0.0009, length, 0.0002))
		instances.set_instance_transform(i, Transform3D(basis,
			Vector3(sin(angle) * radius, cos(angle) * radius, 0.0078)))
		if major:
			var label := Label3D.new()
			label.name = "N%d" % i
			label.text = _format_tick(display / scale_divisor)
			label.font_size = 64
			# Limit long ranges (e.g. 100000 ft) to the same face footprint.
			label.pixel_size = minf(0.000085, 0.00038 / maxf(label.text.length(), 1)) * 48.0 / 64.0
			label.outline_size = 0
			label.modulate = CabinMaterials.lettering_colour()
			label.shaded = true
			label.double_sided = false
			label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			label.position = Vector3(sin(angle) * 0.0165, cos(angle) * 0.0165, 0.0079)
			numerals.add_child(label)
	if minor_step > 0.0:
		_add_minor_ticks(marks, mark)
	if face_caption != "":
		_face_label(self, "FaceCaption", face_caption, Vector3(0, -0.018, 0.0079), 0.000085)


## Interpolate in display units so the descent dial's uneven spacing
## follows its calibrated needle, even when that needle is parked.
func _add_minor_ticks(marks: Array, mesh: Mesh) -> void:
	var subdivisions := PackedFloat32Array()
	for i in range(1, marks.size()):
		var start := float(marks[i - 1])
		var span := float(marks[i]) - start
		for j in range(1, roundi(span / minor_step)):
			subdivisions.append(start + j * minor_step)
	if subdivisions.is_empty():
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mesh
	instances.instance_count = subdivisions.size()
	for i in subdivisions.size():
		var angle := deg_to_rad(scale_angle_for(subdivisions[i]))
		var basis := Basis(Vector3.BACK, -angle) * Basis.from_scale(Vector3(0.00055, 0.0019, 0.0002))
		instances.set_instance_transform(i, Transform3D(basis,
			Vector3(sin(angle) * 0.02405, cos(angle) * 0.02405, 0.0078)))
	var ticks := MultiMeshInstance3D.new()
	ticks.name = "MinorMarks"
	ticks.multimesh = instances
	ticks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ticks)


## Shared bezel, a hub, and a cheap cover glass. Estimated presentation
## only — not a drawing of any particular McDonnell instrument.
func _apply_face() -> void:
	var bezel := get_node_or_null("Bezel") as MeshInstance3D
	if bezel:
		bezel.material_override = CabinMaterials.get_material("bezel")
	var needle_mesh := get_node_or_null("Needle/Mesh") as MeshInstance3D
	if needle_mesh and needle_mesh.material_override is StandardMaterial3D:
		var nm := needle_mesh.material_override as StandardMaterial3D
		nm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# The rotary hub and the round cover glass belong to the round face. The vertical
	# linear face has a rectangular bezel and no pivot to cap.
	if face_style == "vertical":
		return
	if has_node("Hub") or has_node("Glass"):
		return
	var hub := MeshInstance3D.new()
	hub.name = "Hub"
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.0028
	hub_mesh.bottom_radius = 0.0028
	hub_mesh.height = 0.003
	hub.mesh = hub_mesh
	hub.material_override = CabinMaterials.get_material("bezel")
	hub.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.0, 0.0085))
	add_child(hub)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var glass_mesh := CylinderMesh.new()
	glass_mesh.top_radius = 0.027
	glass_mesh.bottom_radius = 0.027
	glass_mesh.height = 0.001
	glass.mesh = glass_mesh
	glass.material_override = CabinMaterials.get_material("instrument_glass")
	glass.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.0, 0.011))
	add_child(glass)

## A formed annular rim catches light on its outer chamfer and inner return,
## instead of reading as a cylinder behind a disc. NASM's panel close-up
## supports this treatment, not these estimated section dimensions. Keep the
## original 30 mm radius and every scale/needle/attachment coordinate.
func _round_bezel_mesh() -> ArrayMesh:
	var section := PackedVector2Array([
		Vector2(0.0300, 0.0000), Vector2(0.0300, 0.0055),
		Vector2(0.0291, 0.0087), Vector2(0.0272, 0.0093),
		Vector2(0.0262, 0.0085), Vector2(0.0262, 0.0070)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS := 48
	for band in section.size() - 1:
		var a := section[band]
		var b := section[band + 1]
		var normal_section := Vector2(b.y - a.y, a.x - b.x).normalized()
		for i in SEGMENTS:
			var angle_a := TAU * float(i) / SEGMENTS
			var angle_b := TAU * float(i + 1) / SEGMENTS
			# Smooth around the circumference, with intentional hard changes
			# between the five machined section bands.
			for vertex in [[a, angle_a], [b, angle_a], [b, angle_b],
					[a, angle_a], [b, angle_b], [a, angle_b]]:
				var rz: Vector2 = vertex[0]
				var angle: float = vertex[1]
				var radial := Vector2(cos(angle), sin(angle))
				surface.set_normal(Vector3(radial.x * normal_section.x,
					radial.y * normal_section.x, normal_section.y))
				surface.add_vertex(Vector3(radial.x * rz.x, radial.y * rz.x, rz.y))
	surface.index()
	return surface.commit()


## A narrow recessed linear face. Its dimensions and styling are provisional,
## not a claim that the existing quantity channel is a historical linear meter.
## Replace the scene's round meshes in place so named nodes remain compatible.
func _build_vertical_face() -> void:
	var bezel: MeshInstance3D = $Bezel
	bezel.transform = Transform3D.IDENTITY
	bezel.mesh = _vertical_bezel_mesh()
	bezel.material_override = CabinMaterials.get_material("bezel")
	var dial: MeshInstance3D = $Dial
	var face := BoxMesh.new()
	face.size = Vector3(0.054, 0.139, 0.002)
	dial.mesh = face
	dial.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.010))
	var ink := StandardMaterial3D.new()
	ink.albedo_color = CabinMaterials.lettering_colour()
	ink.roughness = 0.9
	for pointer: Node3D in [_needle, _needle2]:
		if pointer == null:
			continue
		var pointer_mesh: MeshInstance3D = pointer.get_node("Mesh")
		var triangle := SurfaceTool.new()
		triangle.begin(Mesh.PRIMITIVE_TRIANGLES)
		triangle.set_normal(Vector3.BACK)
		triangle.add_vertex(Vector3(-0.018, -0.0025, 0))
		triangle.add_vertex(Vector3(-0.018, 0.0025, 0))
		triangle.add_vertex(Vector3(0.001, 0, 0))
		pointer_mesh.mesh = triangle.commit()
		pointer_mesh.material_override = ink
		pointer_mesh.transform = Transform3D.IDENTITY
		pointer_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pointer.position = Vector3(0, 0, 0.0135 if pointer == _needle2 else 0.013)
	var mark := BoxMesh.new()
	mark.size = Vector3.ONE
	mark.material = ink
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = mark
	instances.instance_count = 21
	var ticks := MultiMeshInstance3D.new()
	ticks.name = "ScaleMarks"
	ticks.multimesh = instances
	ticks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ticks)
	var numerals := Node3D.new()
	numerals.name = "Numerals"
	add_child(numerals)
	for i in range(21):
		var display := lerpf(min_value, max_value, i / 20.0)
		var y := scale_position_for(display)
		var major := i % 4 == 0
		var length := 0.005 if major else 0.0027
		instances.set_instance_transform(i, Transform3D(
			Basis.from_scale(Vector3(length, 0.0007, 0.0002)),
			Vector3(0.003 + length / 2.0, y, 0.012)))
		if major:
			_face_label(numerals, "N%d" % i, _format_tick(display), Vector3(0.017, y, 0.0122), 0.00011)
	if face_caption != "":
		_face_label(self, "FaceCaption", face_caption, Vector3(0, -0.063, 0.0122), 0.00009)


func _face_label(parent: Node3D, node_name: String, text: String, at: Vector3, pixel_size: float) -> void:
	var label := Label3D.new()
	label.name = node_name
	label.text = text
	label.font_size = 64
	label.pixel_size = minf(pixel_size, 0.0015 / maxf(text.length(), 1)) * 48.0 / 64.0
	label.outline_size = 0
	label.modulate = CabinMaterials.lettering_colour()
	label.shaded = true
	label.double_sided = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.position = at
	parent.add_child(label)


func _vertical_bezel_mesh() -> ArrayMesh:
	var rings: Array[PackedVector3Array] = [
		_bezel_ring(0.035, 0.0775, 0.004, 0.000),
		_bezel_ring(0.035, 0.0775, 0.004, 0.006),
		_bezel_ring(0.031, 0.0735, 0.003, 0.014),
		_bezel_ring(0.027, 0.0695, 0.0015, 0.014),
		_bezel_ring(0.026, 0.0685, 0.0015, 0.0105),
	]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(rings.size() - 1):
		for i in range(8):
			var next := (i + 1) % 8
			var a := rings[row][i]
			var b := rings[row][next]
			var c := rings[row + 1][next]
			var d := rings[row + 1][i]
			surface.set_normal((b - a).cross(c - a).normalized())
			# Clockwise triangles face the crew with these outward normals.
			for point: Vector3 in [a, c, b, a, d, c]:
				surface.add_vertex(point)
	return surface.commit()


func _bezel_ring(w: float, h: float, corner: float, z: float) -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-w + corner, -h, z), Vector3(w - corner, -h, z),
		Vector3(w, -h + corner, z), Vector3(w, h - corner, z),
		Vector3(w - corner, h, z), Vector3(-w + corner, h, z),
		Vector3(-w, h - corner, z), Vector3(-w, -h + corner, z),
	])


func _format_tick(display: float) -> String:
	if is_equal_approx(display, roundf(display)):
		return str(int(roundf(display)))
	return "%.1f" % display




func _on_value(v: Variant) -> void:
	value = Units.convert(float(v), converter)
	_update()


func _on_value2(v: Variant) -> void:
	value2 = Units.convert(float(v), converter)
	_update()


func _on_power(v: Variant) -> void:
	var powered := float(v) >= power_min_volts
	if powered == _powered:
		return
	_powered = powered
	_update()


## Needle angle for a display-unit value, degrees clockwise from straight up.
func angle_for(display_value: float) -> float:
	if not _powered:
		return min_angle_deg
	return scale_angle_for(display_value)


## Fixed face markings use the calibration even when the powered needle parks.
func scale_angle_for(display_value: float) -> float:
	var points := _points()
	if not points.is_empty():
		if display_value <= points[0].x:
			return points[0].y
		for i in range(1, points.size()):
			if display_value <= points[i].x:
				var a: Vector2 = points[i - 1]
				var b: Vector2 = points[i]
				return lerpf(a.y, b.y, inverse_lerp(a.x, b.x, display_value))
		return points[-1].y
	return lerpf(min_angle_deg, max_angle_deg, _scale_fraction_for(display_value))


## Linear pointer position in metres; loss of power parks at the lower stop.
func position_for(display_value: float) -> float:
	if not _powered:
		return VERTICAL_MIN_Y
	return scale_position_for(display_value)


func scale_position_for(display_value: float) -> float:
	return lerpf(VERTICAL_MIN_Y, VERTICAL_MAX_Y, _scale_fraction_for(display_value))


## Prefer the transcribed scale, then a configured print interval.
## Standalone gauges keep their original eleven evenly spaced marks.
func _mark_values() -> Array:
	var out := []
	var points := _points()
	if not points.is_empty():
		for p in points:
			out.append(p.x)
		return out
	var steps := roundi((max_value - min_value) / scale_step) if scale_step > 0.0 else 10
	steps = maxi(steps, 1)
	for i in range(steps + 1):
		out.append(lerpf(min_value, max_value, float(i) / steps))
	return out


func _points() -> Array:
	var out := []
	for pair in scale_points:
		var parts := pair.split(":")
		if parts.size() == 2:
			out.append(Vector2(float(parts[0]), float(parts[1])))
	return out


func _scale_fraction_for(display_value: float) -> float:
	var t := clampf(inverse_lerp(min_value, max_value, display_value), 0.0, 1.0)
	if calibration:
		t = clampf(calibration.sample(t), 0.0, 1.0)
	return t


## Installed instruments opt into a small estimated movement lag. Keep the
## calibrated display values instantaneous for inspection and flight logic.
## Reset explicitly when loading a different flight, even at the same GET.
func set_needle_response(seconds: float) -> void:
	_response_s = maxf(0, seconds)
	_last_get = -INF
	_update()


func _update() -> void:
	if face_style == "vertical":
		_target = Vector2(position_for(value), position_for(value2))
	else:
		# Interpolate calibrated angles along the sweep. Shortest-path
		# quaternion interpolation would take a 270° dial through its stop.
		_target = Vector2(-deg_to_rad(angle_for(value)), -deg_to_rad(angle_for(value2)))
	if _response_s == 0 or not _powered or not is_finite(_last_get):
		_last_get = SimClock.get_seconds
		_drawn = _target
		_render_needles()
		set_process(false)
	elif _drawn != _target and not is_processing():
		_last_get = SimClock.get_seconds
		set_process(true)


func _process(_delta: float) -> void:
	var now := SimClock.get_seconds
	var dt := now - _last_get
	if dt == 0.0:
		return
	_last_get = now
	var part := 1.0 if dt < 0 or _response_s == 0 else 1.0 - exp(-dt / _response_s)
	_drawn = _drawn.lerp(_target, part)
	if _drawn.is_equal_approx(_target):
		_drawn = _target
		set_process(false)
	_render_needles()


func _render_needles() -> void:
	if face_style == "vertical":
		if _needle:
			_needle.rotation.z = 0
			_needle.position.y = _drawn.x
		if _needle2 and channel2 != "":
			_needle2.rotation.z = 0
			_needle2.position.y = _drawn.y
		return
	if _needle:
		_needle.rotation.z = _drawn.x
	if _needle2 and channel2 != "":
		_needle2.rotation.z = _drawn.y
