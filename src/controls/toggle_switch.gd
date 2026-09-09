## Reusable two-position cockpit toggle for the M1 vertical slice.
## Physical interaction calls interact(); the control only publishes state to Bus.
extends StaticBody3D
class_name ToggleSwitch

@export var bus_channel := "demo.switch.on"
@export var initial_on := false
@export var lever_angle_deg := 24.0

var is_on := false

@onready var _lever: Node3D = get_node_or_null("Lever")


func _ready() -> void:
	set_on(initial_on, true)


func interact() -> void:
	set_on(not is_on)


func set_on(value: bool, force_publish := false) -> void:
	if is_on == value and not force_publish:
		return
	is_on = value
	_update_visual()
	Bus.set_value(bus_channel, is_on)


func _update_visual() -> void:
	if _lever != null:
		_lever.rotation.x = deg_to_rad(-lever_angle_deg if is_on else lever_angle_deg)
