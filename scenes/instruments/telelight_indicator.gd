## Two-colour Gemini sequence telelight without an integral push switch.
## Channel values: 0 dark, 1 amber cue, 2 green confirmation.
extends Node3D

@export var channel: String = ""
@export var label: String = ""
@export var amber_colour: Color = Color(1.0, 0.55, 0.08)
@export var green_colour: Color = Color(0.15, 1.0, 0.25)
@export var test_channel: String = "ctl.seq.lights_test"

var state: int = 0
var _lamp_mat: StandardMaterial3D


func _ready() -> void:
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.emission_enabled = true
	$Mesh.material_override = _lamp_mat
	_add_face_legend()
	if channel != "":
		Bus.subscribe(channel, _on_state)
	if test_channel != "":
		Bus.subscribe(test_channel, func(_v): _render_state())
	_render_state()


func _add_face_legend() -> void:
	if label.strip_edges() == "":
		return
	if has_node("FaceLegend"):
		return
	var l := Label3D.new()
	l.name = "FaceLegend"
	l.text = label
	l.font_size = 28
	l.pixel_size = 0.00020
	l.outline_size = 8
	l.outline_modulate = Color(0.02, 0.02, 0.02)
	l.modulate = CabinMaterials.lettering_colour()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.double_sided = true
	l.shaded = false
	l.render_priority = 1
	l.position = Vector3(0.0, 0.0, 0.012)
	add_child(l)


func _on_state(v: Variant) -> void:
	state = clampi(int(v), 0, 2)
	_render_state()


func _render_state() -> void:
	if _lamp_mat == null:
		return
	var shown := state
	var test := int(Bus.get_value(test_channel, 1)) if test_channel != "" else 1
	if test == 0:
		shown = 1
	elif test == 2:
		shown = 2
	var colour := amber_colour if shown == 1 else green_colour
	_lamp_mat.emission = colour
	_lamp_mat.emission_energy_multiplier = 3.0 if shown != 0 else 0.0
	_lamp_mat.albedo_color = colour if shown != 0 else Color(0.08, 0.08, 0.08)
