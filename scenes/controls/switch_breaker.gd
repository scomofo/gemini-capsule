## Lever-type switch/circuit breaker, as drawn on the S/C 4 side
## switch/circuit breaker panels (SEDR 300 Vol. I Fig. 3-5 sheet 4). Lever up
## = closed (bool true on the channel); down = open. An automatic trip (the
## electrical protection writing false) drops the lever, and the crew resets
## it by pushing it back up. Same channel contract as the push-pull
## CircuitBreaker, so loads, feeds, protection and checkpoints treat both
## alike. The trip-free mechanism and trip indication are not modelled.
extends ControlBase

@export var rated_amps: float = 5.0
@export var initial_closed: bool = true
@export var throw_deg: float = 25.0

var closed: bool = true:
	set = set_closed

@onready var _lever: Node3D = $Lever


func _ready() -> void:
	super()
	set_closed(bool(Bus.get_value(channel, initial_closed)))
	if channel != "":
		Bus.subscribe(channel, _on_circuit_changed)


func _on_circuit_changed(value: Variant) -> void:
	set_closed(bool(value))


func set_closed(value: bool) -> void:
	closed = value
	if _lever:
		_lever.rotation.x = deg_to_rad(-throw_deg if closed else throw_deg)
	if channel != "":
		Bus.set_value(channel, closed)


## Up closes, down opens, a click toggles.
func actuate(dir: int) -> void:
	match dir:
		1: set_closed(true)
		-1: set_closed(false)
		_: set_closed(not closed)
