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
## Unpowered gauges park at min; set to a bus voltage channel to model it.
@export var power_channel: String = ""
@export var power_min_volts: float = 20.0

var value: float = 0.0
var value2: float = 0.0
var _powered: bool = true

@onready var _needle: Node3D = $Needle
@onready var _needle2: Node3D = get_node_or_null("Needle2")


func _ready() -> void:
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
## instrument-face drawing. One MultiMesh batches all eleven scale marks.
func _build_scale() -> void:
	var bezel: MeshInstance3D = $Bezel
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
	instances.instance_count = 11
	var ticks := MultiMeshInstance3D.new()
	ticks.name = "ScaleMarks"
	ticks.multimesh = instances
	ticks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ticks)
	var numerals := Node3D.new()
	numerals.name = "Numerals"
	add_child(numerals)
	for i in range(11):
		var display := lerpf(min_value, max_value, i / 10.0)
		var angle := deg_to_rad(scale_angle_for(display))
		var major := i % 5 == 0
		var length := 0.0036 if major else 0.0020
		var radius := 0.025 - length / 2.0
		var basis := Basis(Vector3.BACK, -angle) * Basis.from_scale(Vector3(0.0009, length, 0.0002))
		instances.set_instance_transform(i, Transform3D(basis,
			Vector3(sin(angle) * radius, cos(angle) * radius, 0.0078)))
		if major:
			var label := Label3D.new()
			label.name = "N%d" % i
			label.text = _format_tick(display)
			label.font_size = 48
			# Limit long ranges (e.g. 100000 ft) to the same face footprint.
			label.pixel_size = minf(0.000085, 0.00038 / maxf(label.text.length(), 1))
			label.outline_size = 4
			label.outline_modulate = Color(0.02, 0.02, 0.02)
			label.modulate = CabinMaterials.lettering_colour()
			label.shaded = true
			label.double_sided = false
			label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			label.position = Vector3(sin(angle) * 0.0165, cos(angle) * 0.0165, 0.0079)
			numerals.add_child(label)
	var hub := MeshInstance3D.new()
	hub.name = "Hub"
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.0025
	hub_mesh.bottom_radius = 0.0025
	hub_mesh.height = 0.0015
	hub_mesh.radial_segments = 16
	hub.mesh = hub_mesh
	hub.material_override = CabinMaterials.get_material("bezel")
	hub.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.0105))
	hub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hub)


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
	_powered = float(v) >= power_min_volts
	_update()


## Needle angle for a display-unit value, degrees clockwise from straight up.
func angle_for(display_value: float) -> float:
	if not _powered:
		return min_angle_deg
	return scale_angle_for(display_value)


## Fixed face markings use the calibration even when the powered needle parks.
func scale_angle_for(display_value: float) -> float:
	var t := clampf(inverse_lerp(min_value, max_value, display_value), 0.0, 1.0)
	if calibration:
		t = clampf(calibration.sample(t), 0.0, 1.0)
	return lerpf(min_angle_deg, max_angle_deg, t)


func _update() -> void:
	if _needle:
		_needle.rotation.z = -deg_to_rad(angle_for(value))
	if _needle2 and channel2 != "":
		_needle2.rotation.z = -deg_to_rad(angle_for(value2))
