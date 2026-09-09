## Two- or three-position toggle switch. Position 0 is lever down.
## Publishes the integer position on [member channel].
extends ControlBase

@export var positions: int = 2
@export var labels: PackedStringArray = ["OFF", "ON"]
@export var throw_deg: float = 25.0
@export var momentary: bool = false
@export var initial_position: int = 0

var position_index: int = 0:
	set = set_position_index

@onready var _lever: Node3D = $Lever


func _ready() -> void:
	super()
	set_position_index(initial_position)


func set_position_index(i: int) -> void:
	position_index = clampi(i, 0, positions - 1)
	if _lever:
		var t := 0.0 if positions == 1 else float(position_index) / float(positions - 1)
		_lever.rotation.x = deg_to_rad(lerpf(throw_deg, -throw_deg, t))
	if channel != "":
		Bus.set_value(channel, position_index)


func actuate(dir: int) -> void:
	if dir == 0:
		set_position_index((position_index + 1) % positions)
	else:
		set_position_index(position_index + dir)
