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


func _apply_face() -> void:
	if _label:
		_label.double_sided = true
		_label.shaded = false
		_label.outline_size = 10
		_label.outline_modulate = Color(0.02, 0.02, 0.02)
		_label.modulate = Color(0.95, 0.93, 0.82)
		_label.render_priority = 1
	if has_node("Bezel"):
		return
	var bezel := MeshInstance3D.new()
	bezel.name = "Bezel"
	var box := BoxMesh.new()
	box.size = Vector3(0.078, 0.024, 0.003)
	bezel.mesh = box
	bezel.material_override = CabinMaterials.get_material("bezel")
	bezel.position = Vector3(0.0, 0.0, 0.0005)
	add_child(bezel)
	var case := MeshInstance3D.new()
	case.name = "Case"
	var case_box := BoxMesh.new()
	case_box.size = Vector3(0.088, 0.034, 0.010)
	case.mesh = case_box
	case.material_override = CabinMaterials.get_material("bezel")
	case.position = Vector3(0.0, 0.0, -0.004)
	add_child(case)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var glass_box := BoxMesh.new()
	glass_box.size = Vector3(0.072, 0.018, 0.002)
	glass.mesh = glass_box
	glass.material_override = CabinMaterials.get_material("instrument_glass")
	glass.position = Vector3(0.0, 0.0, 0.005)
	add_child(glass)
	_add_knob("KnobL", Vector3(-0.048, 0.0, 0.004))
	_add_knob("KnobR", Vector3(0.048, 0.0, 0.004))


func _add_knob(name_: String, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name_
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.005
	cyl.bottom_radius = 0.006
	cyl.height = 0.010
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
