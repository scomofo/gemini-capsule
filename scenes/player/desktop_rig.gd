## Desktop fallback: mouse look, WASD moves the head inside a small volume
## around the design eye point. Provides the same recenter() as the XR rig.
## Used for development without a headset and by CI.
extends Node3D

@export var design_eye_height: float = 1.05
@export var look_sensitivity: float = 0.002
@export var move_speed: float = 0.5
@export var interact_distance: float = 2.0
## Half-extent of the box the head may move within, metres.
@export var head_travel: Vector3 = Vector3(0.3, 0.2, 0.3)

@onready var _camera: Camera3D = $Camera3D

var _yaw := 0.0
var _pitch := 0.0
var _captured := false


func _ready() -> void:
	recenter()


func recenter() -> void:
	_yaw = 0.0
	_pitch = 0.0
	_camera.position = Vector3(0.0, design_eye_height, 0.0)
	_camera.rotation = Vector3.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_captured = not _captured
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _captured else Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_interact_at_view_centre()
	elif event is InputEventMouseMotion and _captured:
		_yaw -= event.relative.x * look_sensitivity
		_pitch = clampf(_pitch - event.relative.y * look_sensitivity, -PI / 2.0, PI / 2.0)
		_camera.rotation = Vector3(_pitch, _yaw, 0.0)
	elif event.is_action_pressed("ui_cancel") and _captured:
		_captured = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _interact_at_view_centre() -> void:
	var origin := _camera.global_position
	var direction := -_camera.global_transform.basis.z.normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * interact_distance)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider: Object = hit.get("collider")
	if collider != null and collider.has_method("interact"):
		collider.call("interact")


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
	var centre := Vector3(0.0, design_eye_height, 0.0)
	_camera.position = (_camera.position + move).clamp(centre - head_travel, centre + head_travel)
