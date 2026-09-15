## Gemini sequence-panel telelight/switch.
##
## The push cap is a momentary crew command on `channel`; the integral light
## is driven independently by `state_channel`: 0 = dark, 1 = amber cue,
## 2 = green confirmation. This separation is important historically: the
## sequence system illuminates a cue, the crew presses the illuminated face,
## and relays/sensors determine whether the indication changes state.
extends ControlBase

signal activated

const TELELIGHT_FACE := preload("res://scenes/instruments/telelight_indicator.gd")

@export var state_channel: String = ""
@export var amber_colour: Color = Color(1.0, 0.55, 0.08)
@export var green_colour: Color = Color(0.15, 1.0, 0.25)
@export var test_channel: String = "ctl.seq.lights_test"

var pressed: bool = false
var value: bool = false
var state: int = 0

@onready var _cap: Node3D = $Cap
var _cap_rest_z: float = 0.0
var _lamp_mat: StandardMaterial3D
var _legend: Label3D


func _ready() -> void:
	super()
	_cap_rest_z = _cap.position.z
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.emission_enabled = true
	$Cap/Mesh.material_override = _lamp_mat
	_legend = TELELIGHT_FACE.add_face_legend(_cap, $Cap/Mesh, label)
	if state_channel != "":
		Bus.subscribe(state_channel, _on_state)
	if test_channel != "":
		Bus.subscribe(test_channel, func(_v): _render_state())
	if channel != "":
		Bus.set_value(channel, false)
	_render_state()


func _touch_direction(v_local: Vector3) -> int:
	return -1 if v_local.z < 0.0 else 0


func actuate(_dir: int) -> void:
	press()


func press() -> void:
	if pressed:
		return
	pressed = true
	_cap.position.z = _cap_rest_z - 0.003
	value = true
	_publish()
	activated.emit()


func release() -> void:
	if not pressed:
		return
	pressed = false
	_cap.position.z = _cap_rest_z
	value = false
	_publish()


func _publish() -> void:
	if channel != "":
		Bus.set_value(channel, value)


func _on_state(v: Variant) -> void:
	state = clampi(int(v), 0, 2)
	_render_state()


func _render_state() -> void:
	if _lamp_mat == null:
		return
	var shown := state
	# FAM IV p. 4-46: SEQ LIGHTS TEST applies amber in the AMBER
	# position and red/green in the other test position. These telelights use
	# green for the latter; dedicated red warning lights remain normal lamps.
	var test := int(Bus.get_value(test_channel, 1)) if test_channel != "" else 1
	if test == 0:
		shown = 1
	elif test == 2:
		shown = 2
	var colour := amber_colour if shown == 1 else green_colour
	_lamp_mat.emission = colour
	_lamp_mat.emission_energy_multiplier = 3.0 if shown != 0 else 0.0
	_lamp_mat.albedo_color = colour if shown != 0 else Color(0.08, 0.08, 0.08)
	if _legend:
		_legend.modulate = TELELIGHT_FACE.legend_colour(shown)
