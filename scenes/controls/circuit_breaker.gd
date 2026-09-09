## Push-pull circuit breaker. Pushed in = closed (bool true on the channel);
## pulled out = open, exposing the white band. Push (finger into the panel
## or wheel-down) closes, pull (wheel-up) opens, click toggles.
extends ControlBase

@export var rated_amps: float = 5.0
@export var initial_closed: bool = true

var closed: bool = true:
	set = set_closed

@onready var _stem: Node3D = $Stem


func _ready() -> void:
	super()
	set_closed(initial_closed)


func set_closed(value: bool) -> void:
	closed = value
	if _stem:
		_stem.position.z = 0.004 if closed else 0.010
	if channel != "":
		Bus.set_value(channel, closed)


func _touch_direction(v_local: Vector3) -> int:
	return -1 if v_local.z < 0.0 else 1


func actuate(dir: int) -> void:
	match dir:
		-1: set_closed(true)
		1: set_closed(false)
		_: set_closed(not closed)
