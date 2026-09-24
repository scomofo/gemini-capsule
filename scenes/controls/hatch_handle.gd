## Command pilot's hatch actuator handle (VR_INTERACTION.md §3: "Hatch
## handle, D-ring: two-stage grab with confirmation ... not available
## far-field"), on the inner face of the left hatch.
##
## Unlatching takes two deliberate stages under one grip (a squeezed
## controller grip or a tracked fist):
##   1. pull the handle PULL_M down out of its stowage, toward the crew;
##   2. hold it there HOLD_S (the confirmation).
## The handle then latches UNLATCHED with a detent pulse. Letting go or
## pushing back before HOLD_S cancels and the handle springs home. Pushing
## an unlatched handle PULL_M back up relatches it at once. A fingertip, a
## pinch or a far-field click never moves it, and there is no desktop key.
##
## This is the handle only: nothing yet opens the hatch leaf. Opening needs
## cabin depressurisation and the EVA work of v2.0 (ROADMAP). Its position
## and travel are [estimated]; no SC-4 source dimensions it.
##
## Writes: ctl.hatch.handle (0 latched / 1 unlatched), hatch.handle_armed
extends ControlBase

## Handle travel out of stowage that arms the unlatch, metres.
const PULL_M := 0.03
## Hold time at full pull that confirms the unlatch, seconds (real time).
const HOLD_S := 1.0
const GRIP_Z := 0.03
const BAR_LENGTH := 0.12
const BAR_RADIUS := 0.011

## A grip or fist only (grabber.gd grab_kinds).
var grab_kinds := ["grip"]
var grab_radius := 0.06
## Checkpointed like a two-detent selector: 0 latched, 1 unlatched.
var positions := 2
var position_index: int = 0:
	set = set_position_index
var armed := false
var grabbed_by: Node = null

var _grab_z := 0.0
var _armed_at_ms := 0
var _acted := false
var _bar: Node3D


func _ready() -> void:
	super()
	add_to_group(Grabber.GROUP)
	var metal := CabinMaterials.get_material("hatch")
	var grip_mat := CabinMaterials.get_material("seat")
	_bar = Node3D.new()
	_bar.name = "Handle"
	add_child(_bar)
	var boss := CylinderMesh.new()
	boss.top_radius = 0.012
	boss.bottom_radius = 0.016
	boss.height = GRIP_Z
	_add_mesh(self, "Boss", boss, metal, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, GRIP_Z * 0.5)))
	var bar := CapsuleMesh.new()
	bar.radius = BAR_RADIUS
	bar.height = BAR_LENGTH
	# The bar lies across the handle, along its local Y (toward the nose).
	_add_mesh(_bar, "Bar", bar, grip_mat, Transform3D(Basis.IDENTITY, Vector3(0, 0, GRIP_Z)))
	_touch.position = Vector3(0, 0, GRIP_Z)
	set_position_index(position_index)


static func _add_mesh(parent: Node3D, n: String, mesh: Mesh, mat: Material, xf: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = n
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	parent.add_child(mi)


func set_position_index(i: int) -> void:
	position_index = clampi(i, 0, positions - 1)
	_pose()
	if channel != "":
		Bus.set_value(channel, position_index)


func _pose() -> void:
	if _bar != null:
		# Unlatched (or armed) shows the handle drawn out of its stowage.
		_bar.position.z = PULL_M if (position_index == 1 or armed) else 0.0


## ControlBase: fingertips and far-field clicks never move it.
func _touch_direction(_v_local: Vector3) -> int:
	return 0


func actuate(_dir: int) -> void:
	pass


# --- grabbable contract (grabber.gd), grip only ---

func grab_point() -> Vector3:
	return global_transform * Vector3(0, 0, GRIP_Z)


func can_grab() -> bool:
	return is_inside_tree() and _interaction_allowed()


func grab_begin(grabber: Node) -> bool:
	if grabbed_by != null or not can_grab():
		return false
	grabbed_by = grabber
	_grab_z = to_local(grabber.global_position).z
	_acted = false
	_set_armed(false)
	return true


func grab_update(hand: Transform3D) -> void:
	if grabbed_by == null or _acted:
		return
	var dz := to_local(hand.origin).z - _grab_z
	if position_index == 1:
		if dz <= -PULL_M:
			_acted = true
			set_position_index(0)
			Haptics.pulse(grabbed_by, &"detent")
		return
	if not armed and dz >= PULL_M:
		# Stage 1: drawn out of stowage. The hold confirms.
		_set_armed(true)
		_armed_at_ms = Time.get_ticks_msec()
		Haptics.pulse(grabbed_by, &"detent")
	elif armed and dz < PULL_M * 0.5:
		_set_armed(false)
	elif armed and Time.get_ticks_msec() - _armed_at_ms >= int(HOLD_S * 1000.0):
		# Stage 2: held long enough.
		_acted = true
		_set_armed(false)
		set_position_index(1)
		Haptics.pulse(grabbed_by, &"detent")


func grab_end() -> void:
	grabbed_by = null
	_set_armed(false)


func _set_armed(on: bool) -> void:
	armed = on
	_pose()
	Bus.set_value("hatch.handle_armed", on)
