## Panel indicator lamp. Lit when the bus channel is truthy (bool, or a
## number above [member threshold]).
extends Node3D

@export var channel: String = ""
@export var label: String = ""
@export var colour: Color = Color(1.0, 0.6, 0.1)
@export var threshold: float = 0.5

var lit: bool = false:
	set = set_lit

@onready var _lens: MeshInstance3D = $Lens
var _mat: StandardMaterial3D


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = colour.darkened(0.7)
	_mat.emission_enabled = true
	_mat.emission = colour
	_lens.material_override = _mat
	set_lit(false)
	if channel != "":
		Bus.subscribe(channel, _on_value)


func _on_value(v: Variant) -> void:
	if v is bool:
		set_lit(v)
	else:
		set_lit(float(v) > threshold)


func set_lit(value: bool) -> void:
	lit = value
	if _mat:
		_mat.emission_energy_multiplier = 3.0 if lit else 0.0
		_mat.albedo_color = colour if lit else colour.darkened(0.7)
