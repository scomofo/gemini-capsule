## Publishes attitude hand-controller deflection (-1..1 per axis) from
## whatever input is available: the right XR controller thumbstick (pitch/
## yaw) and left thumbstick X (roll), or keyboard on the desktop rig
## (I/K pitch, J/L yaw, U/O roll; Shift for 10% deflection). While the
## console stick is grabbed (scenes/controls/hand_controller.gd publishes
## player.hand_controller_grabbed) the stick owns these channels and this
## node writes nothing to them.
##
## Holding Alt turns the same keys into the maneuver T-handle's on/off
## translation commands: Alt+I forward, Alt+K aft, Alt+J left, Alt+L
## right, Alt+U up (toward the hatches), Alt+O down. The attitude keys are
## ignored while Alt is held. While the T-handle is grabbed
## (player.maneuver_grabbed) it owns ctl.maneuver.* and this node writes
## nothing to them.
## Writes: ctl.hand_controller.pitch|yaw|roll, ctl.maneuver.x|y|z
extends Node

@export var left_hand_path: NodePath
@export var right_hand_path: NodePath

var _left: XRController3D
var _right: XRController3D


func _ready() -> void:
	_left = get_node_or_null(left_hand_path)
	_right = get_node_or_null(right_hand_path)


func _process(_delta: float) -> void:
	var modal := get_tree().get_first_node_in_group("operations_modal") != null
	var keys := not modal and get_viewport().gui_get_focus_owner() == null
	var alt := Input.is_key_pressed(KEY_ALT)
	if not bool(Bus.get_value("player.hand_controller_grabbed", false)):
		_attitude(keys and not alt, not modal)
	if not bool(Bus.get_value("player.maneuver_grabbed", false)):
		_maneuver(keys and alt)


func _attitude(keys: bool, sticks := true) -> void:
	var pitch := 0.0
	var yaw := 0.0
	var roll := 0.0
	if sticks and _right and _right.get_is_active():
		var s: Vector2 = _right.get_vector2("primary")
		pitch = -s.y   # stick forward = nose down
		yaw = s.x
	if sticks and _left and _left.get_is_active():
		roll = _left.get_vector2("primary").x
	# Fine keyboard input makes the 10% orbit rate-command practice doable
	# with the same crew input channel used by an analog XR thumbstick.
	var amount := 0.1 if Input.is_key_pressed(KEY_SHIFT) else 1.0
	if keys:
		if Input.is_key_pressed(KEY_I): pitch -= amount
		if Input.is_key_pressed(KEY_K): pitch += amount
		if Input.is_key_pressed(KEY_J): yaw -= amount
		if Input.is_key_pressed(KEY_L): yaw += amount
		if Input.is_key_pressed(KEY_U): roll -= amount
		if Input.is_key_pressed(KEY_O): roll += amount
	Bus.set_value("ctl.hand_controller.pitch", clampf(pitch, -1.0, 1.0))
	Bus.set_value("ctl.hand_controller.yaw", clampf(yaw, -1.0, 1.0))
	Bus.set_value("ctl.hand_controller.roll", clampf(roll, -1.0, 1.0))


## On/off translation commands in the body frame (+x forward, +y right,
## +z down); zero when the keys are up.
func _maneuver(keys: bool) -> void:
	var cmd := Vector3.ZERO
	if keys:
		cmd.x = float(Input.is_key_pressed(KEY_I)) - float(Input.is_key_pressed(KEY_K))
		cmd.y = float(Input.is_key_pressed(KEY_L)) - float(Input.is_key_pressed(KEY_J))
		cmd.z = float(Input.is_key_pressed(KEY_O)) - float(Input.is_key_pressed(KEY_U))
	Bus.set_value("ctl.maneuver.x", cmd.x)
	Bus.set_value("ctl.maneuver.y", cmd.y)
	Bus.set_value("ctl.maneuver.z", cmd.z)
