## Grab interaction for one hand (VR_INTERACTION.md §3: hand controllers are
## grabbed, not touched). The node rides on the hand: an XRController3D's
## grip point, or a tracked hand's palm. Each frame the owner calls
## update(closed): a closing hand takes the nearest grabbable whose grab
## point lies within its grab radius; while closed, the grabbable follows
## this node's global transform; opening the hand lets it go.
##
## A grabbable is any node in the "grabbable" group that provides:
##   grab_point() -> Vector3         global point the hand closes on
##   grab_radius: float              reach around that point, metres
##   can_grab() -> bool              false while interaction is locked
##   grab_begin(grabber) -> bool     false refuses (e.g. already held)
##   grab_update(hand: Transform3D)  the hand's current global pose
##   grab_end()                      spring back / let go
## and optionally:
##   accepts(grabber) -> bool        false for a hand that may not hold it
##                                   (the T-handle takes only the left hand)
##   grab_kinds: Array               which grabbers may take it: "grip" (a
##                                   squeezed grip or tracked fist, the
##                                   default) and/or "pinch" (a controller
##                                   trigger at the fingertip or a tracked
##                                   thumb-index pinch; breakers are pinched)
## A held control that stops accepting interaction (time acceleration) is
## released at once.
##
## Publishes: player.grab.<side> (bool; player.grab.<side>_pinch for a
##            pinch grabber), player.grab_actuations (grip grabs),
##            player.last_grab_channel
class_name Grabber
extends Node3D

const GROUP := "grabbable"

## "left" or "right"; names the Bus channel.
@export var side := "right"
## "grip" or "pinch": which grabbables (grab_kinds) this hand can take.
@export var kind := "grip"

var closed := false
var held: Node = null


## Feed the hand's closure; returns the held grabbable (or null).
func update(is_closed: bool) -> Node:
	if held != null and (not is_instance_valid(held) or not held.can_grab()):
		_release()
	if is_closed and not closed:
		closed = true
		var target := nearest()
		if target != null and target.grab_begin(self):
			held = target
			Bus.set_value(_channel(), true)
			if kind == "grip":
				Bus.set_value("player.grab_actuations", int(Bus.get_value("player.grab_actuations", 0)) + 1)
			Bus.set_value("player.last_grab_channel", str(target.get("channel")))
			Haptics.pulse(self, &"grab")
	elif not is_closed and closed:
		closed = false
		_release()
	if held != null:
		held.grab_update(global_transform)
	return held


## The grabbable whose grab point is closest to this hand and within its
## own grab radius, or null.
func nearest() -> Node:
	if not is_inside_tree():
		return null
	var best: Node = null
	var best_d := INF
	var here := global_position
	for g in get_tree().get_nodes_in_group(GROUP):
		if not g.can_grab() or (g.has_method("accepts") and not g.accepts(self)):
			continue
		var kinds = g.get("grab_kinds")
		if not (kinds if kinds is Array else ["grip"]).has(kind):
			continue
		var d := here.distance_to(g.grab_point())
		if d <= float(g.grab_radius) and d < best_d:
			best = g
			best_d = d
	return best


func _release() -> void:
	if held != null and is_instance_valid(held):
		held.grab_end()
	held = null
	Bus.set_value(_channel(), false)


func _channel() -> String:
	return "player.grab." + side + ("" if kind == "grip" else "_" + kind)


func _exit_tree() -> void:
	_release()
