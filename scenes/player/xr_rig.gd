## OpenXR seated rig. The rig's parent (PlayerAnchor) sits at the design eye
## point of the command pilot seat; recenter() moves the tracked head there.
## Recentering happens on session start, when the runtime reports a recenter
## (the user's own headset recenter gesture) and on the B/Y button of either
## controller (VR_INTERACTION.md 4: snap recenter bound to a controller
## button). The cabin never moves; only this origin does.
##
## Each side also carries a TrackedHand (optical hand tracking). While a
## hand is tracked, that side's controller fingertip and box mesh stand
## down so a finger can never actuate twice; they return when tracking
## drops.
extends XROrigin3D

## Controller action that triggers a snap recenter.
const RECENTER_ACTION := "by_button"

@onready var _camera: XRCamera3D = $XRCamera3D
var recenter_count := 0
## Seated-height calibration: raise (+) or lower (-) the eye relative to the
## design eye point, metres. Set from the wrist menu, applied on recenter.
var height_offset := 0.0


var tracked_hands: Dictionary = {}


func _ready() -> void:
	for hand in [$LeftHand, $RightHand]:
		hand.button_pressed.connect(_on_button.bind(hand.name))
	for pair in [["LeftHand", TrackedHand.Hand.LEFT], ["RightHand", TrackedHand.Hand.RIGHT]]:
		var th := TrackedHand.new()
		th.name = "Tracked" + pair[0]
		th.hand = pair[1]
		add_child(th)
		tracked_hands[pair[0]] = th
	var xr := XRServer.find_interface("OpenXR")
	if xr != null:
		if not xr.pose_recentered.is_connected(recenter):
			xr.pose_recentered.connect(recenter)
		if not xr.session_begun.is_connected(recenter):
			xr.session_begun.connect(recenter)
	call_deferred("recenter")


func _process(_delta: float) -> void:
	for side in tracked_hands:
		var on: bool = tracked_hands[side].tracked
		var controller: Node3D = get_node(side)
		(controller.get_node("Fingertip") as Area3D).monitorable = not on
		(controller.get_node("Mesh") as Node3D).visible = not on


func _on_button(action: String, _hand: String) -> void:
	if action == RECENTER_ACTION:
		recenter()


## Move the origin so that the current head position lands on the anchor
## (the design eye point), and yaw so the user faces -Z. Cabin geometry
## never moves.
func recenter() -> void:
	var head := _camera.transform
	# Heading of the head's forward (-Z) axis about +Y: a user turned left
	# by 30 degrees gives +30, and the origin is yawed by -30 so the cabin's
	# -Z is straight ahead again. (The earlier atan2(-z.x, -z.z) was the
	# heading of +Z, 180 degrees out: the user would face the aft bulkhead.)
	var yaw := atan2(head.basis.z.x, head.basis.z.z)
	var offset := Basis(Vector3.UP, -yaw) * head.origin
	transform = Transform3D(Basis(Vector3.UP, -yaw), -offset + Vector3(0, height_offset, 0))
	recenter_count += 1
	Bus.set_value("player.recenter_count", recenter_count)
