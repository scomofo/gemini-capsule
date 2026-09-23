## Attitude hand controller (COCKPIT_SPEC L_ATT_HAND_CTL), grabbed in VR
## (VR_INTERACTION.md §3). The stick stands out of its panel along +Z from a
## pivot at the panel face.
##
## While a Grabber holds it:
##   - moving the grip tilts the stick. Toward the panel's +Y (forward,
##     toward the instrument panel) is nose down, toward +X is roll right.
##   - twisting the hand about the stick axis is yaw (clockwise, as the
##     pilot looks down the stick, is yaw right).
## Full deflection is ±full_scale_deg of stick travel, the documented
## "±10°-ish". The ACE's own detent (ace.gd) is the breakout. On release
## the stick springs back to centre and publishes zero.
##
## The stick always shows the current ctl.hand_controller.* deflection, so
## thumbstick and keyboard input (hand_controller_input.gd) move it too.
## That input yields while the stick is held (player.hand_controller_grabbed).
## Touching the stick with a fingertip does nothing: it is grabbed, not
## pressed. Travel and geometry are presentation estimates (confidence D).
##
## Writes (while held): ctl.hand_controller.pitch|yaw|roll (-1..1),
##                      player.hand_controller_grabbed
extends ControlBase

## Stick travel at full deflection, degrees.
@export var full_scale_deg: float = 10.0
## Grip twist at full yaw deflection, degrees.
@export var twist_full_scale_deg: float = 10.0
## Reach around the grip centre within which a closing hand takes hold, metres.
@export var grab_radius: float = 0.07

## Deflection at which the stick passes its breakout (the ACE's default
## detent, ace.gd); crossing it outward pulses the holding controller.
const BREAKOUT := 0.10
const GRIP_Z := 0.13
const BASE_RADIUS := 0.024
const SHAFT_RADIUS := 0.008
const GRIP_RADIUS := 0.017
const GRIP_LENGTH := 0.09

var grabbed_by: Node = null
var deflection := Vector3.ZERO   ## pitch, yaw, roll as published

var _grab_offset := Vector3.ZERO
var _grab_basis := Basis.IDENTITY

@onready var _stick: Node3D = $Stick


func _ready() -> void:
	super()
	add_to_group(Grabber.GROUP)
	var metal := CabinMaterials.get_material("hatch")
	var grip_mat := CabinMaterials.get_material("seat")
	var boot := CylinderMesh.new()
	boot.top_radius = BASE_RADIUS * 0.7
	boot.bottom_radius = BASE_RADIUS
	boot.height = 0.02
	_add_mesh(self, "Boot", boot, metal, Vector3(0, 0, 0.01))
	var shaft := CylinderMesh.new()
	shaft.top_radius = SHAFT_RADIUS
	shaft.bottom_radius = SHAFT_RADIUS
	shaft.height = GRIP_Z - GRIP_LENGTH * 0.5
	_add_mesh(_stick, "Shaft", shaft, metal, Vector3(0, 0, shaft.height * 0.5))
	var grip := CapsuleMesh.new()
	grip.radius = GRIP_RADIUS
	grip.height = GRIP_LENGTH
	_add_mesh(_stick, "Grip", grip, grip_mat, Vector3(0, 0, GRIP_Z))
	# The touch volume sits on the grip so pointer and gaze helpers find it;
	# a fingertip crossing it actuates nothing (_touch_direction).
	_touch.position = Vector3(0, 0, GRIP_Z)


static func _add_mesh(parent: Node3D, n: String, mesh: Mesh, mat: Material, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	# Cylinder and capsule meshes run along +Y; the stick runs along +Z.
	mi.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), pos)
	parent.add_child(mi)


func _process(_delta: float) -> void:
	if grabbed_by == null:
		deflection = Vector3(
			float(Bus.get_value("ctl.hand_controller.pitch", 0.0)),
			float(Bus.get_value("ctl.hand_controller.yaw", 0.0)),
			float(Bus.get_value("ctl.hand_controller.roll", 0.0)))
	_pose_stick()


func _pose_stick() -> void:
	if _stick == null:
		return
	var s := deg_to_rad(full_scale_deg)
	var t := deg_to_rad(twist_full_scale_deg)
	# Twist about the stick axis, then tilt the axis (swing).
	_stick.basis = Basis(Vector3.RIGHT, deflection.x * s) * Basis(Vector3.UP, deflection.z * s) \
		* Basis(Vector3.BACK, -deflection.y * t)


## ControlBase: a fingertip or pointer never deflects the stick.
func _touch_direction(_v_local: Vector3) -> int:
	return 0


# --- grabbable contract (grabber.gd) ---

func grab_point() -> Vector3:
	return global_transform * Vector3(0, 0, GRIP_Z)


func can_grab() -> bool:
	return is_inside_tree() and _interaction_allowed()


func grab_begin(grabber: Node) -> bool:
	if grabbed_by != null or not can_grab():
		return false
	grabbed_by = grabber
	var hand: Transform3D = grabber.global_transform
	_grab_offset = to_local(hand.origin) - Vector3(0, 0, GRIP_Z)
	_grab_basis = hand.basis.orthonormalized()
	Bus.set_value("player.hand_controller_grabbed", true)
	grab_update(hand)
	return true


## Map the hand's pose to stick deflection and publish it.
func grab_update(hand: Transform3D) -> void:
	if grabbed_by == null:
		return
	# Reassert ownership on every update: a checkpoint load resets the bus
	# while a hand may still be holding the stick, and the input node must
	# not take the channels back until the hand lets go.
	Bus.set_value("player.hand_controller_grabbed", true)
	var before := deflection
	deflection = deflection_for(hand)
	for i in 3:
		if absf(before[i]) < BREAKOUT and absf(deflection[i]) >= BREAKOUT:
			Haptics.pulse(grabbed_by, &"detent")
			break
	_publish()


func grab_end() -> void:
	grabbed_by = null
	deflection = Vector3.ZERO
	_publish()
	Bus.set_value("player.hand_controller_grabbed", false)


## Deflection (pitch, yaw, roll in -1..1) for a hand pose, relative to the
## pose at grab_begin.
func deflection_for(hand: Transform3D) -> Vector3:
	var target := to_local(hand.origin) - _grab_offset
	var axis := target.normalized() if target.length() > 1e-6 else Vector3.BACK
	var s := deg_to_rad(full_scale_deg)
	var pitch := atan2(-axis.y, maxf(axis.z, 1e-6)) / s
	var roll := atan2(axis.x, maxf(axis.z, 1e-6)) / s
	# Twist: the hand's rotation since the grab, seen in the stick's frame,
	# reduced to its component about the stick axis (swing-twist).
	var frame := global_transform.basis.orthonormalized()
	var turned := frame.inverse() * (hand.basis.orthonormalized() * _grab_basis.inverse()) * frame
	var q := turned.get_rotation_quaternion()
	var twist := wrapf(2.0 * atan2(q.z, q.w), -PI, PI)
	var yaw := -twist / deg_to_rad(twist_full_scale_deg)
	return Vector3(clampf(pitch, -1.0, 1.0), clampf(yaw, -1.0, 1.0), clampf(roll, -1.0, 1.0))


func _publish() -> void:
	Bus.set_value("ctl.hand_controller.pitch", deflection.x)
	Bus.set_value("ctl.hand_controller.yaw", deflection.y)
	Bus.set_value("ctl.hand_controller.roll", deflection.z)


func _exit_tree() -> void:
	if grabbed_by != null:
		grab_end()
