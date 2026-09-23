## Maneuver (translation) T-handle, COCKPIT_SPEC L_MANEUVER_CTL, grabbed with
## the left hand only (VR_INTERACTION.md §3). The handle stands up from its mount
## with the T-bar at GRIP_Y. Its local axes follow the cabin: +X to the
## right, +Y up toward the hatches, +Z aft.
##
## While a Grabber holds it, the hand's translation from the grab point
## commands each body axis on/off (maneuver_control.gd):
##   push forward -> +x (forward), pull aft -> -x
##   push right   -> +y, push left -> -y
##   push down    -> +z (crew-down), pull up -> -z
## An axis switches on past fire_on_m and off inside fire_off_m (hysteresis),
## so small hand wander neither fires nor chatters. Several axes may fire
## at once. Letting go springs the handle back and stops every jet.
##
## The handle shows the current ctl.maneuver.* command, so the desktop keys
## (hand_controller_input.gd) move it too. That input yields while it is
## held (player.maneuver_grabbed). Fingertips do not move it. Travel and
## thresholds are presentation estimates; the mount is [estimated].
##
## Writes (while held): ctl.maneuver.x|y|z (-1, 0 or 1), player.maneuver_grabbed
extends ControlBase

## Handle travel shown at a full command, metres.
@export var travel: float = 0.015
## Hand displacement that closes an axis, and the one that opens it again, metres.
@export var fire_on_m: float = 0.012
@export var fire_off_m: float = 0.008
## Reach around the T-bar within which a closing hand takes hold, metres.
@export var grab_radius: float = 0.07
## The only hand (Grabber.side) that may hold it: the command pilot's left.
@export var hand_side: String = "left"

const GRIP_Y := 0.10
const BAR_LENGTH := 0.09
const BAR_RADIUS := 0.012
const STEM_RADIUS := 0.007

var grabbed_by: Node = null
var command := Vector3.ZERO   ## body x, y, z in {-1, 0, 1}

var _grab_offset := Vector3.ZERO

@onready var _handle: Node3D = $Handle


func _ready() -> void:
	super()
	add_to_group(Grabber.GROUP)
	var metal := CabinMaterials.get_material("hatch")
	var grip_mat := CabinMaterials.get_material("seat")
	var base := CylinderMesh.new()
	base.top_radius = 0.018
	base.bottom_radius = 0.024
	base.height = 0.02
	_add_mesh(self, "Base", base, metal, Transform3D(Basis.IDENTITY, Vector3(0, 0.01, 0)))
	var stem := CylinderMesh.new()
	stem.top_radius = STEM_RADIUS
	stem.bottom_radius = STEM_RADIUS
	stem.height = GRIP_Y - 0.02
	_add_mesh(_handle, "Stem", stem, metal, Transform3D(Basis.IDENTITY, Vector3(0, 0.02 + stem.height * 0.5, 0)))
	var bar := CapsuleMesh.new()
	bar.radius = BAR_RADIUS
	bar.height = BAR_LENGTH
	# The T-bar lies across the handle, along the cabin's X.
	_add_mesh(_handle, "Bar", bar, grip_mat, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0, GRIP_Y, 0)))
	_touch.position = Vector3(0, GRIP_Y, 0)


static func _add_mesh(parent: Node3D, n: String, mesh: Mesh, mat: Material, xf: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	parent.add_child(mi)


func _process(_delta: float) -> void:
	if grabbed_by == null:
		command = Vector3(
			float(Bus.get_value("ctl.maneuver.x", 0.0)),
			float(Bus.get_value("ctl.maneuver.y", 0.0)),
			float(Bus.get_value("ctl.maneuver.z", 0.0)))
	_pose_handle()


func _pose_handle() -> void:
	if _handle != null:
		_handle.position = local_offset(command) * travel


## Handle offset (local, unit per axis) for a body-frame command.
static func local_offset(body: Vector3) -> Vector3:
	return Vector3(body.y, -body.z, -body.x)


## ControlBase: a fingertip or pointer never moves the handle.
func _touch_direction(_v_local: Vector3) -> int:
	return 0


# --- grabbable contract (grabber.gd) ---

func grab_point() -> Vector3:
	return global_transform * Vector3(0, GRIP_Y, 0)


func can_grab() -> bool:
	return is_inside_tree() and _interaction_allowed()


## Only the hand_side hand takes the T-handle; the other hand closing on it
## grabs nothing (and stays free to find another grabbable).
func accepts(grabber: Node) -> bool:
	return str(grabber.get("side")) == hand_side


func grab_begin(grabber: Node) -> bool:
	if grabbed_by != null or not can_grab() or not accepts(grabber):
		return false
	grabbed_by = grabber
	_grab_offset = to_local(grabber.global_transform.origin) - Vector3(0, GRIP_Y, 0)
	command = Vector3.ZERO
	Bus.set_value("player.maneuver_grabbed", true)
	grab_update(grabber.global_transform)
	return true


func grab_update(hand: Transform3D) -> void:
	if grabbed_by == null:
		return
	# Reassert ownership on every update, as the attitude stick does: a
	# checkpoint load resets the bus while a hand may still be holding.
	Bus.set_value("player.maneuver_grabbed", true)
	var d := to_local(hand.origin) - _grab_offset - Vector3(0, GRIP_Y, 0)
	var body := Vector3(-d.z, d.x, -d.y)
	var before := command
	for i in 3:
		var v: float = body[i]
		if absf(v) >= fire_on_m:
			command[i] = signf(v)
		elif absf(v) < fire_off_m:
			command[i] = 0.0
		elif signf(v) != command[i]:
			command[i] = 0.0
	if command != before:
		# An axis switch closing or opening is a detent under the hand.
		Haptics.pulse(grabbed_by, &"detent")
	_publish()


func grab_end() -> void:
	grabbed_by = null
	command = Vector3.ZERO
	_publish()
	Bus.set_value("player.maneuver_grabbed", false)


func _publish() -> void:
	Bus.set_value("ctl.maneuver.x", command.x)
	Bus.set_value("ctl.maneuver.y", command.y)
	Bus.set_value("ctl.maneuver.z", command.z)


func _exit_tree() -> void:
	if grabbed_by != null:
		grab_end()
