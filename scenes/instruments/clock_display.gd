## Elapsed-time readout (L_GET hhh:mm:ss, L_EVT_TIMER mm:ss) bound to a bus
## channel carrying seconds. Blank when unpowered.
extends Node3D

@export var channel: String = ""
## "hhh:mm:ss" or "mm:ss"
@export var style: String = "hhh:mm:ss"
@export var power_channel: String = ""
@export var power_min_volts: float = 20.0
@export var blank_text: String = "---:--:--"

var seconds: float = 0.0
var _powered: bool = true

@onready var _label: Label3D = $Label


func _ready() -> void:
	_apply_face()
	if channel != "":
		Bus.subscribe(channel, _on_value)
	if power_channel != "":
		Bus.subscribe(power_channel, _on_power)
	_update()


## Estimated fits to the free panel space. The short timer sits between
## STOP and UP/DOWN. The longer clock clears the descent gauge at left.
## Keep every layer inside its case and leave the neighbouring controls fixed.
func _apply_face() -> void:
	if has_node("Bezel"):
		return
	var short := style == "mm:ss"
	var width := 0.037 if short else 0.054
	_face_box("Case", Vector3(width, 0.026 if short else 0.034, 0.010), -0.004, "bezel")
	_face_box("Bezel", Vector3(width - 0.002, 0.022, 0.003), 0.0025, "bezel")
	var window := BoxMesh.new()
	window.size = Vector3(width - 0.006, 0.016, 0.001)
	$Window.mesh = window
	$Window.position.z = 0.0045
	_face_box("Glass", Vector3(width - 0.005, 0.017, 0.001), 0.006, "instrument_glass")
	_label.position.z = 0.00525
	_label.double_sided = true
	_label.shaded = false
	_label.outline_size = 0
	_label.modulate = Color(0.95, 0.93, 0.82)
	_label.render_priority = 1
	if not short:
		_add_knob("KnobL", Vector3(-0.017, -0.013, 0.0035))
		_add_knob("KnobR", Vector3(0.017, -0.013, 0.0035))


func _face_box(part: String, size: Vector3, z: float, role: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = part
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = CabinMaterials.get_material(role)
	mi.position.z = z
	add_child(mi)


func _add_knob(name_: String, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name_
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.003
	cyl.bottom_radius = 0.0035
	cyl.height = 0.005
	cyl.radial_segments = 10
	mi.mesh = cyl
	mi.material_override = CabinMaterials.get_material("buckle")
	mi.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), pos)
	add_child(mi)


func _on_value(v: Variant) -> void:
	seconds = float(v)
	_update()


func _on_power(v: Variant) -> void:
	_powered = float(v) >= power_min_volts
	_update()


static func format_seconds(s: float, style_: String) -> String:
	var t := int(floor(maxf(s, 0.0)))
	if style_ == "mm:ss":
		return "%02d:%02d" % [(t / 60) % 100, t % 60]
	return "%03d:%02d:%02d" % [t / 3600, (t / 60) % 60, t % 60]


func text() -> String:
	return format_seconds(seconds, style) if _powered else blank_text


func _update() -> void:
	if _label:
		_label.text = text()
