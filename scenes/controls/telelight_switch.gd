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
@export var amber_test_enabled: bool = true
@export var brightness_channel: String = "ctl.seq.lights_bright"
@export var power_channel: String = ""
@export var test_power_channel: String = ""

var pressed: bool = false
var value: bool = false:
	set = set_value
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
	if brightness_channel != "":
		Bus.subscribe(brightness_channel, _on_brightness)
	if power_channel != "":
		Bus.subscribe(power_channel, _on_power)
	if test_power_channel != "" and test_power_channel != power_channel:
		Bus.subscribe(test_power_channel, _on_power)
	set_value(value)
	_render_state()


func _touch_direction(v_local: Vector3) -> int:
	return -1 if v_local.z < 0.0 else 0


func actuate(_dir: int) -> void:
	press()


func press() -> void:
	if pressed:
		return
	value = true
	activated.emit()


func release() -> void:
	if not pressed:
		return
	value = false


## Checkpoints restore `value` directly. Keep mechanical state and the command
## in sync without emitting a new crew activation or changing the lamp cue.
func set_value(next: bool) -> void:
	value = next
	pressed = next
	if _cap:
		_cap.position.z = _cap_rest_z - (0.003 if pressed else 0.0)
	_publish()


func _publish() -> void:
	if channel != "":
		Bus.set_value(channel, value)


func _on_state(v: Variant) -> void:
	state = clampi(int(v), 0, 2)
	_render_state()


func _on_brightness(_v: Variant) -> void:
	_render_state()


func _on_power(_v: Variant) -> void:
	_render_state()


func _render_state() -> void:
	if _lamp_mat == null:
		return
	var shown := state if TELELIGHT_FACE.feed_powered(power_channel) else 0
	# FAM IV p. 4-46: SEQ LIGHTS TEST applies amber in the AMBER
	# position and red/green in the other test position. These telelights use
	# green for the latter; dedicated red warning lights remain normal lamps.
	var test := int(Bus.get_value(test_channel, 1)) if test_channel != "" else 1
	var testing := (test == 2 or (test == 0 and amber_test_enabled)) and TELELIGHT_FACE.feed_powered(test_power_channel)
	if testing and test == 0:
		shown = 1
	elif testing and test == 2:
		shown = 2
	var colour := amber_colour if shown == 1 else green_colour
	_lamp_mat.emission = colour
	_lamp_mat.emission_energy_multiplier = TELELIGHT_FACE.BRIGHT_EMISSION if testing else TELELIGHT_FACE.emission_for(shown, brightness_channel)
	_lamp_mat.albedo_color = colour if shown != 0 else Color(0.08, 0.08, 0.08)
	if _legend:
		_legend.modulate = TELELIGHT_FACE.legend_colour(shown)
