## Publishes attitude hand-controller deflection (-1..1 per axis) from
## whatever input is available: the right XR controller thumbstick (pitch/
## yaw) and left thumbstick X (roll), or keyboard on the desktop rig
## (I/K pitch, J/L yaw, U/O roll; Shift for 10% deflection). While the
## console stick is grabbed (scenes/controls/hand_controller.gd publishes
## player.hand_controller_grabbed) the stick owns these channels and this
## node writes nothing.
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
	if bool(Bus.get_value("player.hand_controller_grabbed", false)):
		return
	var pitch := 0.0
	var yaw := 0.0
	var roll := 0.0
	if _right and _right.get_is_active():
		var s: Vector2 = _right.get_vector2("primary")
		pitch = -s.y   # stick forward = nose down
		yaw = s.x
	if _left and _left.get_is_active():
		roll = _left.get_vector2("primary").x
	# Fine keyboard input makes the 10% orbit rate-command practice doable
	# with the same crew input channel used by an analog XR thumbstick.
	var amount := 0.1 if Input.is_key_pressed(KEY_SHIFT) else 1.0
	if get_viewport().gui_get_focus_owner() == null:
		if Input.is_key_pressed(KEY_I): pitch -= amount
		if Input.is_key_pressed(KEY_K): pitch += amount
		if Input.is_key_pressed(KEY_J): yaw -= amount
		if Input.is_key_pressed(KEY_L): yaw += amount
		if Input.is_key_pressed(KEY_U): roll -= amount
		if Input.is_key_pressed(KEY_O): roll += amount
	Bus.set_value("ctl.hand_controller.pitch", clampf(pitch, -1.0, 1.0))
	Bus.set_value("ctl.hand_controller.yaw", clampf(yaw, -1.0, 1.0))
	Bus.set_value("ctl.hand_controller.roll", clampf(roll, -1.0, 1.0))
