## Pushbutton, momentary (true while held) or latching (toggles on each
## press). Publishes bool. Optional integral lamp lit from lamp_channel.
##
## Variant (COCKPIT_SPEC / VR_INTERACTION §3), modelled on ToggleSwitch's:
##  - guarded: a hinged flip cover over the cap. The first actuation lifts
##    the cover and presses nothing; a press registers only with the cover
##    open. With it open, wheel-up (+1) or a fingertip drawn across the face
##    (not into the panel) closes it again. Scripts open it by setting
##    [member guard_open] (the procedure runner does, before pressing).
extends ControlBase

## Emitted on every press (after the value and bus update).
signal activated

const TELELIGHT_FACE := preload("res://scenes/instruments/telelight_indicator.gd")
## Cover lift when open, degrees about its hinge.
const GUARD_OPEN_DEG := 105.0
const GUARD_COLOUR := Color(0.6, 0.61, 0.6)

@export var latching: bool = false
@export var lamp_channel: String = ""
@export var lamp_colour: Color = Color(1.0, 0.85, 0.3)
## Print the label on the cap, as the source draws it, instead of the
## layout's panel caption below the bezel.
@export var face_legend: bool = false
## A low-profile button above a selector must leave its top detent visible.
## Estimated art dimensions only, independent of the touch point and travel.
@export var bezel_height := 0.020
@export var guarded: bool = false
## Side of the bezel the cover is hinged on, as drawn: bottom, top or left.
@export var guard_hinge: String = "bottom"

var pressed: bool = false
var value: bool = false
var guard_open: bool = false:
	set = set_guard_open

@onready var _cap: Node3D = $Cap
var _cap_rest_z: float = 0.0
var _lamp_mat: StandardMaterial3D
var _legend: Label3D
var _guard_hinge: Node3D


func _ready() -> void:
	super()
	_cap_rest_z = _cap.position.z
	if not is_equal_approx(bezel_height, 0.020):
		for part: MeshInstance3D in [$Bezel, $Cap/Mesh]:
			var box := part.mesh.duplicate() as BoxMesh
			box.size.y = bezel_height if part == $Bezel else bezel_height - 0.004
			part.mesh = box
	_lamp_mat = StandardMaterial3D.new()
	_lamp_mat.albedo_color = lamp_colour.darkened(0.7)
	_lamp_mat.emission_enabled = true
	_lamp_mat.emission = lamp_colour
	_lamp_mat.emission_energy_multiplier = 0.0
	$Cap/Mesh.material_override = _lamp_mat
	if face_legend:
		_legend = TELELIGHT_FACE.add_face_legend(_cap, $Cap/Mesh, label)
		if _legend:
			_legend.modulate = TELELIGHT_FACE.legend_colour(0)
	if guarded:
		_build_guard()
	set_guard_open(guard_open)
	if lamp_channel != "":
		Bus.subscribe(lamp_channel, _on_lamp)
	if channel != "":
		Bus.set_value(channel, value)


## The cover: a Guard frame turned so its hinge lies on [member guard_hinge]
## and a Hinge that lifts the lid about it. Sized from the bezel.
func _build_guard() -> void:
	var bezel: Vector3 = ($Bezel.mesh as BoxMesh).size
	var side := {"bottom": 0.0, "left": -90.0, "top": 180.0}.get(guard_hinge, 0.0) as float
	var along := bezel.x if side == 0.0 or side == 180.0 else bezel.y
	var across := bezel.y if side == 0.0 or side == 180.0 else bezel.x
	var guard := Node3D.new()
	guard.name = "Guard"
	guard.rotation.z = deg_to_rad(side)
	add_child(guard)
	_guard_hinge = Node3D.new()
	_guard_hinge.name = "Hinge"
	_guard_hinge.position = Vector3(0.0, -across / 2.0 - 0.002, 0.002)
	guard.add_child(_guard_hinge)
	var lid := MeshInstance3D.new()
	lid.name = "Mesh"
	var box := BoxMesh.new()
	box.size = Vector3(along + 0.004, across + 0.004, 0.016)
	lid.mesh = box
	lid.position = Vector3(0.0, across / 2.0 + 0.002, 0.008)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = GUARD_COLOUR
	mat.metallic = 0.4
	mat.roughness = 0.5
	lid.material_override = mat
	_guard_hinge.add_child(lid)


func set_guard_open(open: bool) -> void:
	guard_open = open
	if _guard_hinge:
		_guard_hinge.rotation.x = deg_to_rad(GUARD_OPEN_DEG) if open else 0.0


func _touch_direction(v_local: Vector3) -> int:
	if v_local.z < 0.0:
		return -1   # pushing into the panel presses (or lifts a closed cover)
	if guarded and Vector2(v_local.x, v_local.y).length() > 0.0:
		return 1    # a crossing along the face flips the cover
	return 0


func actuate(dir: int) -> void:
	if guarded:
		if not guard_open:
			guard_open = true
			return
		if dir > 0:
			if not pressed:
				guard_open = false
			return
	press()


func press() -> void:
	if pressed or (guarded and not guard_open):
		return
	pressed = true
	_cap.position.z = _cap_rest_z - 0.003
	value = (not value) if latching else true
	_publish()
	activated.emit()


func release() -> void:
	if not pressed:
		return
	pressed = false
	_cap.position.z = _cap_rest_z
	if not latching:
		value = false
		_publish()


func _publish() -> void:
	if channel != "":
		Bus.set_value(channel, value)


func _on_lamp(v: Variant) -> void:
	var lit := bool(v)
	if _legend:
		_legend.modulate = TELELIGHT_FACE.legend_colour(int(lit))
	_lamp_mat.emission_energy_multiplier = 3.0 if lit else 0.0
	_lamp_mat.albedo_color = lamp_colour if lit else lamp_colour.darkened(0.7)
