## Desktop fallback: mouse look, WASD moves the head inside a small volume
## around the design eye point (the rig's parent). Left click actuates the
## control under the cursor (cycle); scroll pushes it up or down. Provides
## the same recenter() as the XR rig. Used without a headset and by CI.
extends Node3D

@export var look_sensitivity: float = 0.002
@export var move_speed: float = 0.5
## Half-extent of the box the head may move within, metres.
@export var head_travel: Vector3 = Vector3(0.3, 0.2, 0.3)
@export var click_range: float = 1.5

@onready var _camera: Camera3D = $Camera3D

## Seated-height calibration, metres above the design eye (same as the XR rig).
var height_offset := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _captured := false


func _ready() -> void:
	recenter()


func recenter() -> void:
	_yaw = 0.0
	_pitch = 0.0
	_camera.position = Vector3(0, height_offset, 0)
	_camera.rotation = Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_RIGHT:
				_captured = not _captured
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _captured else Input.MOUSE_MODE_VISIBLE
			MOUSE_BUTTON_LEFT:
				_click(event.position, 0)
			MOUSE_BUTTON_WHEEL_UP:
				_click(event.position, 1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_click(event.position, -1)
	elif event is InputEventMouseMotion and _captured:
		_yaw -= event.relative.x * look_sensitivity
		_pitch = clampf(_pitch - event.relative.y * look_sensitivity, -PI / 2.0, PI / 2.0)
		_camera.rotation = Vector3(_pitch, _yaw, 0.0)
	elif event.is_action_pressed("ui_cancel") and _captured:
		_captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Far-field actuation: ray from the camera through the cursor (or the screen
## centre when the mouse is captured) to the nearest control touch volume.
func _click(screen_pos: Vector2, dir: int) -> void:
	if _captured:
		screen_pos = get_viewport().get_visible_rect().size / 2.0
	var from := _camera.project_ray_origin(screen_pos)
	var to := from + _camera.project_ray_normal(screen_pos) * click_range
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var control := (hit.collider as Node).get_parent()
	if control is ControlBase:
		control.actuate_far(dir)


func _process(delta: float) -> void:
	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W): dir.z -= 1.0
	if Input.is_key_pressed(KEY_S): dir.z += 1.0
	if Input.is_key_pressed(KEY_A): dir.x -= 1.0
	if Input.is_key_pressed(KEY_D): dir.x += 1.0
	if Input.is_key_pressed(KEY_Q): dir.y -= 1.0
	if Input.is_key_pressed(KEY_E): dir.y += 1.0
	if dir == Vector3.ZERO:
		return
	var move := Basis(Vector3.UP, _yaw) * dir.normalized() * move_speed * delta
	_camera.position = (_camera.position + move).clamp(-head_travel, head_travel)
