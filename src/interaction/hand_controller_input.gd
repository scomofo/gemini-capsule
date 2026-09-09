## Publishes attitude hand-controller deflection (-1..1 per axis) from
## whatever input is available: the right XR controller thumbstick (pitch/
## yaw) and left thumbstick X (roll), or keyboard on the desktop rig
## (I/K pitch, J/L yaw, U/O roll). The physical pedestal-mounted controller
## with grab interaction arrives in M3.
## Writes: ctl.hand_controller.pitch|yaw|roll
extends Node

@export var left_hand_path: NodePath
@export var right_hand_path: NodePath

var _left: XRController3D
var _right: XRController3D


func _ready() -> void:
	_left = get_node_or_null(left_hand_path)
	_right = get_node_or_null(right_hand_path)


func _process(_delta: float) -> void:
	var pitch := 0.0
	var yaw := 0.0
	var roll := 0.0
	if _right and _right.get_is_active():
		var s: Vector2 = _right.get_vector2("primary")
		pitch = -s.y   # stick forward = nose down
		yaw = s.x
	if _left and _left.get_is_active():
		roll = _left.get_vector2("primary").x
	if Input.is_key_pressed(KEY_I): pitch -= 1.0
	if Input.is_key_pressed(KEY_K): pitch += 1.0
	if Input.is_key_pressed(KEY_J): yaw -= 1.0
	if Input.is_key_pressed(KEY_L): yaw += 1.0
	if Input.is_key_pressed(KEY_U): roll -= 1.0
	if Input.is_key_pressed(KEY_O): roll += 1.0
	Bus.set_value("ctl.hand_controller.pitch", clampf(pitch, -1.0, 1.0))
	Bus.set_value("ctl.hand_controller.yaw", clampf(yaw, -1.0, 1.0))
	Bus.set_value("ctl.hand_controller.roll", clampf(roll, -1.0, 1.0))
