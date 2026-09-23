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
##
## Each controller side has a Grabber on its own XRController3D tracking the
## grip pose (the controllers themselves track the aim pose, whose origin
## can sit away from the hand, so a pure twist would otherwise move the grab
## point). Squeezing the grip past GRIP_CLOSE closes it and releasing below
## GRIP_OPEN opens it (hysteresis).
## While that side's hand is tracked, the controller's grabber stands down
## and the tracked hand's fist grabs instead.
##
## Each controller also has a pinch Grabber at its fingertip, closed by the
## trigger (the controller's pinch): it takes pinch grabbables such as a
## breaker cap, which the hand then pulls out or pushes in.
extends XROrigin3D

## Controller action that triggers a snap recenter.
const RECENTER_ACTION := "by_button"
## Controller grip action and its close/open thresholds.
const GRIP_ACTION := "grip"
## Pose action (openxr_action_map.tres) the grabbers follow.
const GRIP_POSE := &"grip_pose"
const GRIP_CLOSE := 0.7
const GRIP_OPEN := 0.3
## Controller trigger action that closes the fingertip pinch grabber.
const TRIGGER_ACTION := "trigger"

@onready var _camera: XRCamera3D = $XRCamera3D
var recenter_count := 0
## Seated-height calibration: raise (+) or lower (-) the eye relative to the
## design eye point, metres. Set from the wrist menu, applied on recenter.
var height_offset := 0.0


var tracked_hands: Dictionary = {}
var grabbers: Dictionary = {}   ## "LeftHand"/"RightHand" -> the controller's Grabber
var pinch_grabbers: Dictionary = {}   ## "LeftHand"/"RightHand" -> the fingertip pinch Grabber


func _ready() -> void:
	for hand in [$LeftHand, $RightHand]:
		hand.button_pressed.connect(_on_button.bind(hand.name))
	for pair in [["LeftHand", TrackedHand.Hand.LEFT], ["RightHand", TrackedHand.Hand.RIGHT]]:
		var th := TrackedHand.new()
		th.name = "Tracked" + pair[0]
		th.hand = pair[1]
		add_child(th)
		tracked_hands[pair[0]] = th
		var grip := XRController3D.new()
		grip.name = pair[0].trim_suffix("Hand") + "Grip"
		grip.tracker = (get_node(pair[0]) as XRController3D).tracker
		grip.pose = GRIP_POSE
		add_child(grip)
		var g := Grabber.new()
		g.name = "Grabber"
		g.side = th.side()
		grip.add_child(g)
		grabbers[pair[0]] = g
		var tip: Node3D = get_node(pair[0] + "/Fingertip")
		var pg := Grabber.new()
		pg.name = "PinchGrabber"
		pg.side = th.side()
		pg.kind = "pinch"
		pg.transform = tip.transform
		(get_node(pair[0]) as Node3D).add_child(pg)
		pinch_grabbers[pair[0]] = pg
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
		var controller: XRController3D = get_node(side)
		(controller.get_node("Fingertip") as Area3D).monitorable = not on
		(controller.get_node("Mesh") as Node3D).visible = not on
		var g: Grabber = grabbers[side]
		g.update(grip_closed(controller, g.closed) and not on)
		var pg: Grabber = pinch_grabbers[side]
		pg.update(axis_closed(controller, TRIGGER_ACTION, pg.closed) and not on)


## Grip closure with hysteresis; an inactive controller is open.
static func grip_closed(controller: XRController3D, was_closed: bool) -> bool:
	return axis_closed(controller, GRIP_ACTION, was_closed)


## An analog action (grip, trigger) past GRIP_CLOSE closes and below
## GRIP_OPEN opens (hysteresis); an inactive controller is open.
static func axis_closed(controller: XRController3D, action: String, was_closed: bool) -> bool:
	if controller == null or not controller.get_is_active():
		return false
	var v := controller.get_float(action)
	return v > GRIP_OPEN if was_closed else v > GRIP_CLOSE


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
