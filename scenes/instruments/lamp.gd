## Panel indicator lamp. Lit when the bus channel is truthy (bool, or a
## number above [member threshold]).
extends Node3D

@export var channel: String = ""
@export var label: String = ""
@export var colour: Color = Color(1.0, 0.6, 0.1)
@export var threshold: float = 0.5
## Bus channel (bool) that lights every lamp for a press-to-test.
@export var test_channel: String = "sys.lamp_test"

var lit: bool = false:
	set = set_lit
var _source_lit: bool = false
var _test: bool = false

@onready var _lens: MeshInstance3D = $Lens
var _mat: StandardMaterial3D


func _ready() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = colour.darkened(0.7)
	_mat.emission_enabled = true
	_mat.emission = colour
	_lens.material_override = _mat
	var bezel := get_node_or_null("Bezel") as MeshInstance3D
	if bezel:
		bezel.material_override = CabinMaterials.get_material("bezel")
	_add_face_legend()
	set_lit(false)
	if channel != "":
		Bus.subscribe(channel, _on_value)
	if test_channel != "":
		Bus.subscribe(test_channel, _on_test)


func _add_face_legend() -> void:
	if label.strip_edges() == "":
		return
	var l := Label3D.new()
	l.name = "FaceLegend"
	l.text = label
	l.font_size = 32
	l.pixel_size = 0.00022
	l.outline_size = 8
	l.outline_modulate = Color(0.02, 0.02, 0.02)
	l.modulate = CabinMaterials.lettering_colour()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.double_sided = true
	l.shaded = false
	l.position = Vector3(0.0, 0.0, 0.01)
	add_child(l)


func _on_value(v: Variant) -> void:
	_source_lit = v if v is bool else float(v) > threshold
	set_lit(_source_lit or _test)


func _on_test(v: Variant) -> void:
	_test = bool(v)
	set_lit(_source_lit or _test)


func set_lit(value: bool) -> void:
	lit = value
	if _mat:
		_mat.emission_energy_multiplier = 3.0 if lit else 0.0
		_mat.albedo_color = colour if lit else colour.darkened(0.7)
