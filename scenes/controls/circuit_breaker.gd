## Push-pull circuit breaker. Pushed in = closed (bool true on the channel);
## pulled out = open, exposing the white band. Push (finger into the panel
## or wheel-down) closes, pull (wheel-up) opens, click toggles.
##
## In VR opening is a deliberate pull (VR_INTERACTION.md §3: pinch-and-pull,
## this library breaker's own behaviour; VR_ACCEPTANCE A5 is now a lever
## throw on the overhead SUIT FANS 1 switch/breaker), never a brush: a
## fingertip crossing only pushes in. No installed cockpit control uses this
## scene since the switch/breaker conversion. To
## pull, pinch the cap (tracked thumb and index, or a controller trigger at
## the fingertip) and draw the hand PULL_M out of the panel. Pinching and
## pushing PULL_M in closes it. One action per pinch.
##
## Writes (pull): the channel, player.breaker_pulls, player.last_pull_channel
extends ControlBase

## Hand travel out of (or into) the panel that pulls (or pushes) the
## pinched breaker, metres.
const PULL_M := 0.01
## Only a pinch takes a breaker (grabber.gd grab_kinds).
var grab_kinds := ["pinch"]
## Reach around the cap within which a pinch takes hold, metres.
var grab_radius := 0.025
var grabbed_by: Node = null
var _grab_z := 0.0
var _acted := false

@export var rated_amps: float = 5.0
@export var initial_closed: bool = true

var closed: bool = true:
	set = set_closed

@onready var _stem: Node3D = $Stem


func _ready() -> void:
	super()
	add_to_group(Grabber.GROUP)
	set_closed(bool(Bus.get_value(channel, initial_closed)))
	if channel != "":
		Bus.subscribe(channel, _on_circuit_changed)


func _on_circuit_changed(value: Variant) -> void:
	# Automatic trips and sparse checkpoint restores move the physical handle.
	# Bus suppresses equal writes, so set_closed does not recurse indefinitely.
	set_closed(bool(value))


func set_closed(value: bool) -> void:
	closed = value
	if _stem:
		_stem.position.z = 0.004 if closed else 0.010
	if channel != "":
		Bus.set_value(channel, closed)


## A fingertip only pushes in; drawing it back out never opens (a brush).
func _touch_direction(v_local: Vector3) -> int:
	return -1 if v_local.z < 0.0 else 0


# --- grabbable contract (grabber.gd), pinch only ---

func grab_point() -> Vector3:
	return _touch.global_position if _touch else global_position


func can_grab() -> bool:
	return is_inside_tree() and _interaction_allowed()


func grab_begin(grabber: Node) -> bool:
	if grabbed_by != null or not can_grab():
		return false
	grabbed_by = grabber
	_grab_z = to_local(grabber.global_position).z
	_acted = false
	return true


func grab_update(hand: Transform3D) -> void:
	if grabbed_by == null or _acted:
		return
	var dz := to_local(hand.origin).z - _grab_z
	if dz >= PULL_M and closed:
		_acted = true
		set_closed(false)
		Bus.set_value("player.breaker_pulls", int(Bus.get_value("player.breaker_pulls", 0)) + 1)
		Bus.set_value("player.last_pull_channel", channel)
		Haptics.pulse(grabbed_by, &"detent")
	elif dz <= -PULL_M and not closed:
		_acted = true
		set_closed(true)
		Haptics.pulse(grabbed_by, &"detent")


func grab_end() -> void:
	grabbed_by = null


func _exit_tree() -> void:
	grabbed_by = null


func actuate(dir: int) -> void:
	match dir:
		-1: set_closed(true)
		1: set_closed(false)
		_: set_closed(not closed)
