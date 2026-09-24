## Push-pull circuit breaker. Pushed in = closed (bool true on the channel);
## pulled out = open, exposing the white band. Push (finger into the panel
## or wheel-down) closes, pull (wheel-up) opens, click toggles.
##
## In VR opening is a deliberate pull (VR_INTERACTION.md §3: pinch-and-pull,
## VR_ACCEPTANCE A5), never a brush: a fingertip crossing only pushes in. To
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
@export var face_style: String = "standard"
@export var face_number: int = 0

var closed: bool = true:
	set = set_closed

@onready var _stem: Node3D = $Stem
var _pull_band: MeshInstance3D


func _ready() -> void:
	super()
	add_to_group(Grabber.GROUP)
	if face_style == "overhead":
		_build_overhead_face()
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
	if _pull_band:
		_pull_band.visible = not closed
	if _touch and face_style == "overhead":
		_touch.position.z = 0.008 if closed else 0.014
	if channel != "":
		Bus.set_value(channel, closed)


## Match the four primitives formerly drawn by CabinOverheadEquipment.
## Only the cap moves on pull; the hexagonal retaining collar stays seated.
func _build_overhead_face() -> void:
	var metal := CabinMaterials.get_material("hatch")
	var dark := CabinMaterials.get_material("bezel")
	var collar: MeshInstance3D = $Collar
	collar.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0035))
	collar.mesh = _overhead_cylinder(0.0090, 0.005, 6, metal)
	collar.material_override = null
	var cap: MeshInstance3D = $Stem/Mesh
	cap.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0035))
	cap.mesh = _overhead_cylinder(0.0065, 0.005, 12, dark)
	cap.material_override = null
	for part in [["Insert", 0.0059, 0.0047, 0.0008, metal],
			["Centre", 0.0065, 0.0040, 0.0012, dark]]:
		var mesh := MeshInstance3D.new()
		mesh.name = str(part[0])
		mesh.position.z = float(part[1])
		mesh.mesh = _overhead_cylinder(float(part[2]), float(part[3]), 12, part[4])
		_stem.add_child(mesh)
	if face_number > 0:
		var number := Label3D.new()
		number.name = "FaceNumber"
		number.text = str(face_number)
		number.font = ThemeDB.fallback_font
		number.font_size = 64
		number.pixel_size = 0.0024 / 64.0
		number.outline_size = 0
		number.modulate = Color.WHITE
		number.no_depth_test = false
		number.fixed_size = false
		number.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.position.z = 0.0073
		_stem.add_child(number)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.95, 0.95)
	_pull_band = MeshInstance3D.new()
	_pull_band.name = "PullBand"
	_pull_band.position.z = -0.0015
	_pull_band.mesh = _overhead_cylinder(0.0047, 0.005, 12, white)
	_stem.add_child(_pull_band)
	var touch: Area3D = $Touch
	touch.position.z = 0.008
	var collision: CollisionShape3D = $Touch/CollisionShape3D
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.018, 0.018, 0.006)
	collision.shape = shape


## Reuse the passive bank's exact polygon phase, winding and dimensions.
static func _overhead_cylinder(radius: float, depth: float, sides: int, material: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	CabinOverheadEquipment._cylinder(surface, Vector3.ZERO, radius, depth, sides)
	surface.index()
	return surface.commit()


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
