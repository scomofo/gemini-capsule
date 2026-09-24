## Optical hand tracking (VR_INTERACTION.md §2, input 2): one hand driven by
## the OpenXR XR_EXT_hand_tracking joints that Godot publishes as an
## XRHandTracker ("/user/hand_tracker/left" or "/right").
##
## - Hand mesh: built procedurally from the 26 joints (a sphere per joint,
##   a capsule per bone) and drawn semi-transparent, so it needs no skinned
##   art asset and never hides the panel behind it (VR_INTERACTION.md §3).
## - Near touch: an Interactor rides on the index fingertip, so panel
##   controls see a tracked finger exactly like a controller fingertip and
##   keep the crossing rule (nothing changes on hover).
## - Pinch: thumb tip to index tip closes below PINCH_ON_M and opens above
##   PINCH_OFF_M (hysteresis against tracking jitter). A pinch acts on the
##   control whose touch volume holds the pinch point, else on the control
##   the hand points at within FAR_RANGE_M (point-and-pinch). The control is
##   held until the pinch opens, so spring-loaded controls return on release.
##   A pinch that closes on a pinch grabbable (a breaker cap) takes it with
##   pinch_grabber instead, and the hand's motion then pulls or pushes it.
## - Grab: a fist (middle, ring and little fingertips curled to the palm,
##   closing below GRAB_CLOSE_M and opening above GRAB_OPEN_M) closes a
##   Grabber riding on the palm, which takes hold of a grabbable such as the
##   attitude hand controller. A fist never pinches: closing one ends any
##   pinch, since a fist also brings the thumb to the index finger.
## - Palm: palm_pose() gives the palm joint for the left wrist menu's palm
##   gesture (wrist_menu.gd). Per XR_EXT_hand_tracking the joint's +Y is
##   out of the back of the hand and -Z runs toward the fingertips, so the
##   palm faces along -Y.
##
## The node must be a child of the XROrigin3D: joint transforms are
## reported relative to the origin. Without tracking data the hand hides and
## its fingertip stops touching anything; the rig then falls back to the
## controller fingertip.
##
## Publishes: player.hand_tracking.<left|right> (bool),
##            player.pinch.<left|right> (bool), player.pinch_actuations,
##            player.last_pinch_channel; the Grabber publishes
##            player.grab.<left|right>, player.grab_actuations
class_name TrackedHand
extends Node3D

signal pinch_started(control: ControlBase)
signal pinch_ended

enum Hand { LEFT, RIGHT }

## Pinch closes below this thumb-tip to index-tip distance, metres.
const PINCH_ON_M := 0.015
## ...and opens above this one.
const PINCH_OFF_M := 0.03
## Radius of the near-pinch search around the pinch point, metres.
const NEAR_RADIUS_M := 0.015
## Point-and-pinch reach, metres (the cabin is small; far means the other
## side of the panel, not across a room).
const FAR_RANGE_M := 1.5
const DEFAULT_JOINT_RADIUS := 0.008
## Fist closes below this mean fingertip-to-palm distance (middle, ring,
## little), metres, and opens above GRAB_OPEN_M.
const GRAB_CLOSE_M := 0.045
const GRAB_OPEN_M := 0.07

@export var hand: Hand = Hand.LEFT

var tracked: bool = false
var pinching: bool = false
var held: ControlBase = null
var fingertip: Interactor
var grabber: Grabber
## Rides the pinch point; takes pinch grabbables (breakers) on a pinch.
var pinch_grabber: Grabber
var fist: bool = false

var _joints: Array[MeshInstance3D] = []
var _bones: Array[MeshInstance3D] = []
var _material: StandardMaterial3D


## Parent joint of each joint in the XR_EXT_hand_tracking layout (-1 = root).
static func parent_joint(j: int) -> int:
	match j:
		XRHandTracker.HAND_JOINT_PALM, XRHandTracker.HAND_JOINT_WRIST:
			return -1
		XRHandTracker.HAND_JOINT_THUMB_METACARPAL, XRHandTracker.HAND_JOINT_INDEX_FINGER_METACARPAL, \
		XRHandTracker.HAND_JOINT_MIDDLE_FINGER_METACARPAL, XRHandTracker.HAND_JOINT_RING_FINGER_METACARPAL, \
		XRHandTracker.HAND_JOINT_PINKY_FINGER_METACARPAL:
			return XRHandTracker.HAND_JOINT_WRIST
	return j - 1


func tracker_name() -> StringName:
	return &"/user/hand_tracker/left" if hand == Hand.LEFT else &"/user/hand_tracker/right"


func side() -> String:
	return "left" if hand == Hand.LEFT else "right"


func _ready() -> void:
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(0.85, 0.88, 0.92, 0.55)
	_material.roughness = 0.8
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	var capsule := CylinderMesh.new()
	capsule.top_radius = 1.0
	capsule.bottom_radius = 1.0
	capsule.height = 1.0
	capsule.radial_segments = 10
	for j in XRHandTracker.HAND_JOINT_MAX:
		var mj := MeshInstance3D.new()
		mj.name = "Joint%d" % j
		mj.mesh = sphere
		mj.material_override = _material
		mj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mj)
		_joints.append(mj)
		var mb := MeshInstance3D.new()
		mb.name = "Bone%d" % j
		mb.mesh = capsule
		mb.material_override = _material
		mb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mb.visible = false
		add_child(mb)
		_bones.append(mb)
	fingertip = Interactor.new()
	fingertip.name = "Fingertip"
	add_child(fingertip)
	grabber = Grabber.new()
	grabber.name = "Grabber"
	grabber.side = side()
	add_child(grabber)
	pinch_grabber = Grabber.new()
	pinch_grabber.name = "PinchGrabber"
	pinch_grabber.side = side()
	pinch_grabber.kind = "pinch"
	add_child(pinch_grabber)
	_set_tracked(false)


func _process(_delta: float) -> void:
	update_pose()


func _physics_process(_delta: float) -> void:
	update_grab()
	update_pinch()


func _tracker() -> XRHandTracker:
	return XRServer.get_tracker(tracker_name()) as XRHandTracker


static func _joint_valid(t: XRHandTracker, j: int) -> bool:
	return (t.get_hand_joint_flags(j) & XRHandTracker.HAND_JOINT_FLAG_POSITION_VALID) != 0


## Move the joint and bone meshes and the fingertip to the tracker's pose.
func update_pose() -> void:
	var t := _tracker()
	var ok := t != null and t.has_tracking_data \
		and _joint_valid(t, XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP) \
		and _joint_valid(t, XRHandTracker.HAND_JOINT_THUMB_TIP)
	_set_tracked(ok)
	if not ok:
		return
	for j in XRHandTracker.HAND_JOINT_MAX:
		var valid := _joint_valid(t, j)
		var r := t.get_hand_joint_radius(j)
		if r <= 0.0:
			r = DEFAULT_JOINT_RADIUS
		var mj := _joints[j]
		mj.visible = valid and j != XRHandTracker.HAND_JOINT_PALM
		mj.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * r), t.get_hand_joint_transform(j).origin)
		var p := parent_joint(j)
		var mb := _bones[j]
		mb.visible = valid and p >= 0 and _joint_valid(t, p)
		if mb.visible:
			var a := t.get_hand_joint_transform(p).origin
			var b := t.get_hand_joint_transform(j).origin
			var len := a.distance_to(b)
			if len < 1e-5:
				mb.visible = false
			else:
				var y := (b - a) / len
				var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
				var z := x.cross(y)
				var rb := r * 0.8
				mb.transform = Transform3D(Basis(x * rb, y * len, z * rb), (a + b) / 2.0)
	fingertip.position = t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP).origin
	var palm := t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM)
	grabber.transform = Transform3D(palm.basis.orthonormalized(), palm.origin)
	pinch_grabber.position = pinch_point()


func _set_tracked(on: bool) -> void:
	if on == tracked and fingertip != null and fingertip.monitorable == on:
		return
	tracked = on
	visible = on
	if fingertip:
		fingertip.monitorable = on
	Bus.set_value("player.hand_tracking." + side(), on)
	if not on and pinching:
		_end_pinch()
	if not on and grabber != null:
		fist = false
		grabber.update(false)
	if not on and pinch_grabber != null:
		pinch_grabber.update(false)


## Thumb-tip to index-tip distance in metres, INF without tracking.
func pinch_distance() -> float:
	var t := _tracker()
	if not tracked or t == null:
		return INF
	return t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_THUMB_TIP).origin.distance_to(
		t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP).origin)


## Pinch point (midway between thumb and index tips), origin space.
func pinch_point() -> Vector3:
	var t := _tracker()
	return (t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_THUMB_TIP).origin
		+ t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_TIP).origin) / 2.0


## Pointing ray, origin space: from the palm along wrist -> index knuckle.
func pointing_ray() -> Array:
	var t := _tracker()
	var wrist := t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_WRIST).origin
	var knuckle := t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_INDEX_FINGER_PHALANX_PROXIMAL).origin
	var palm := t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM).origin
	return [palm, (knuckle - wrist).normalized()]


## True while the palm joint is validly tracked.
func has_palm() -> bool:
	var t := _tracker()
	return tracked and t != null and _joint_valid(t, XRHandTracker.HAND_JOINT_PALM)


## The palm joint, origin space (see has_palm()). Its -Y axis points out
## of the palm.
func palm_pose() -> Transform3D:
	var t := _tracker()
	if t == null:
		return Transform3D.IDENTITY
	var palm := t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM)
	return Transform3D(palm.basis.orthonormalized(), palm.origin)


const FIST_TIPS := [XRHandTracker.HAND_JOINT_MIDDLE_FINGER_TIP,
	XRHandTracker.HAND_JOINT_RING_FINGER_TIP, XRHandTracker.HAND_JOINT_PINKY_FINGER_TIP]


## Mean distance from the middle, ring and little fingertips to the palm,
## metres. NAN while any of those joints (or the palm) is not validly
## tracked: a dropout must neither close nor open the fist.
func grip_distance() -> float:
	var t := _tracker()
	if not tracked or t == null:
		return NAN
	if not _joint_valid(t, XRHandTracker.HAND_JOINT_PALM):
		return NAN
	var palm := t.get_hand_joint_transform(XRHandTracker.HAND_JOINT_PALM).origin
	var sum := 0.0
	for j in FIST_TIPS:
		if not _joint_valid(t, j):
			return NAN
		sum += t.get_hand_joint_transform(j).origin.distance_to(palm)
	return sum / 3.0


## Detect fist edges and drive the palm Grabber. While the fist joints are
## invalid the fist state is held as it was.
func update_grab() -> void:
	var d := grip_distance()
	if is_nan(d):
		grabber.update(fist)
		return
	if not fist and d < GRAB_CLOSE_M:
		fist = true
		if pinching:
			_end_pinch()
	elif fist and d > GRAB_OPEN_M:
		fist = false
	grabber.update(fist)


## Detect pinch edges and act on the pinched control.
func update_pinch() -> void:
	if fist:
		return
	var d := pinch_distance()
	if pinching:
		# Feed a pinched breaker the hand's motion.
		pinch_grabber.update(true)
	if not pinching and d < PINCH_ON_M:
		pinching = true
		Bus.set_value("player.pinch." + side(), true)
		if pinch_grabber.update(true) != null:
			# The pinch took a breaker cap: the pull, not the pinch, acts.
			pinch_started.emit(null)
			return
		var control := near_control()
		if control == null:
			control = far_control()
		if control != null and control.actuate_hold(0):
			held = control
			Bus.set_value("player.pinch_actuations", int(Bus.get_value("player.pinch_actuations", 0)) + 1)
			Bus.set_value("player.last_pinch_channel", control.channel)
		pinch_started.emit(held)
	elif pinching and d > PINCH_OFF_M:
		_end_pinch()


func _end_pinch() -> void:
	pinching = false
	Bus.set_value("player.pinch." + side(), false)
	pinch_grabber.update(false)
	if held != null and is_instance_valid(held):
		held.release()
	held = null
	pinch_ended.emit()


## The control whose touch volume contains the pinch point, if any.
func near_control() -> ControlBase:
	if not is_inside_tree():
		return null
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = NEAR_RADIUS_M
	q.shape = s
	q.transform = Transform3D(Basis.IDENTITY, to_global(pinch_point()))
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.exclude = [fingertip.get_rid()]
	var best: ControlBase = null
	var best_d := INF
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 16):
		var c := _control_of(hit.collider)
		if c == null:
			continue
		var dd := c.global_position.distance_to(q.transform.origin)
		if dd < best_d:
			best_d = dd
			best = c
	return best


## The control the hand points at within FAR_RANGE_M, if any.
func far_control() -> ControlBase:
	if not is_inside_tree():
		return null
	var ray := pointing_ray()
	var from := to_global(ray[0])
	var to := to_global(ray[0] + ray[1] * FAR_RANGE_M)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = true
	q.collide_with_bodies = false
	q.exclude = [fingertip.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return null
	return _control_of(hit.collider)


static func _control_of(collider: Object) -> ControlBase:
	# Controls own their volume as a direct "Touch" child (ControlBase).
	var n := collider as Node
	if n == null:
		return null
	return n.get_parent() as ControlBase
