## Two-state flag (e.g. the OFF or barber-pole flag in an instrument).
## Shows the flag when the channel is truthy, or falsy if [member inverted].
extends Node3D

@export var channel: String = ""
@export var inverted: bool = false
@export var threshold: float = 0.5

var shown: bool = false

@onready var _flag: Node3D = $Flag


func _ready() -> void:
	_apply_window()
	if channel != "":
		Bus.subscribe(channel, _on_value)
	_update()


func _apply_window() -> void:
	if has_node("Window"):
		return
	var win := MeshInstance3D.new()
	win.name = "Window"
	var box := BoxMesh.new()
	box.size = Vector3(0.016, 0.012, 0.002)
	win.mesh = box
	win.material_override = CabinMaterials.get_material("bezel")
	win.position = Vector3(0.0, 0.0, 0.0004)
	add_child(win)


func _on_value(v: Variant) -> void:
	var truthy := bool(v) if v is bool else float(v) > threshold
	shown = truthy != inverted
	_update()


func _update() -> void:
	if _flag:
		_flag.visible = shown
