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
	_build_ticks()
	if _needle2:
		_needle2.visible = channel2 != ""
	if channel != "":
		Bus.subscribe(channel, _on_value)
	if channel2 != "":
		Bus.subscribe(channel2, _on_value2)
	if power_channel != "":
		Bus.subscribe(power_channel, _on_power)
	_update()


func _build_ticks() -> void:
	if has_node("Ticks"):
		return
	var ticks := Node3D.new()
	ticks.name = "Ticks"
	ticks.position = Vector3(0.0, 0.0, 0.0072)
	add_child(ticks)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.92, 0.90)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sweep := max_angle_deg - min_angle_deg
	for i in range(11):
		var t := i / 10.0
		var ang := deg_to_rad(min_angle_deg + sweep * t)
		var major := i % 5 == 0
		var tick := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.0012, 0.004 if major else 0.0024, 0.0006)
		tick.mesh = box
		tick.material_override = mat
		# Straight up is +Y; clockwise is negative Z rotation, matching the needle.
		var r := 0.023
		tick.position = Vector3(sin(ang) * r, cos(ang) * r, 0.0)
		tick.rotation.z = -ang
		ticks.add_child(tick)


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
	var t := clampf(inverse_lerp(min_value, max_value, display_value), 0.0, 1.0)
	if calibration:
		t = clampf(calibration.sample(t), 0.0, 1.0)
	return lerpf(min_angle_deg, max_angle_deg, t)


func _update() -> void:
	if _needle:
		_needle.rotation.z = -deg_to_rad(angle_for(value))
	if _needle2 and channel2 != "":
		_needle2.rotation.z = -deg_to_rad(angle_for(value2))
