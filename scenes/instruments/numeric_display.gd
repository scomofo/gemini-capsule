## Numeric readout (drum counter or digital) bound to a bus channel with a
## named unit conversion and printf format. Blank when unpowered.
extends Node3D

@export var channel: String = ""
@export var converter: String = "none"
@export var format: String = "%5.0f"
@export var power_channel: String = ""
@export var power_min_volts: float = 20.0
@export var valid_channel: String = ""
@export var blank_text: String = "-----"

var value: float = 0.0
var _powered: bool = true
var _valid: bool = true

@onready var _label: Label3D = $Label


func _ready() -> void:
	_apply_face()
	if channel != "":
		Bus.subscribe(channel, _on_value)
	if power_channel != "":
		Bus.subscribe(power_channel, _on_power)
	if valid_channel != "":
		_valid = false
		Bus.subscribe(valid_channel, _on_valid)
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
	box.size = Vector3(0.058, 0.024, 0.003)
	bezel.mesh = box
	bezel.material_override = CabinMaterials.get_material("bezel")
	bezel.position = Vector3(0.0, 0.0, 0.0005)
	add_child(bezel)


func _on_value(v: Variant) -> void:
	value = Units.convert(float(v), converter) if v != null else 0.0
	_update()


func _on_power(v: Variant) -> void:
	_powered = float(v) >= power_min_volts
	_update()


func text() -> String:
	return (format % value) if _powered and _valid else blank_text


func _on_valid(v: Variant) -> void:
	_valid = bool(v)
	_update()


func _update() -> void:
	if _label:
		_label.text = text()
