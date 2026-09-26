## Lever-type switch/circuit breaker, as drawn on the S/C 4 side
## switch/circuit breaker panels (SEDR 300 Vol. I Fig. 3-5 sheet 4). Lever up
## = closed (bool true on the channel); down = open. An automatic trip (the
## electrical protection writing false) drops the lever, and the crew resets
## it by pushing it back up. Same channel contract as the push-pull
## CircuitBreaker, so loads, feeds, protection and checkpoints treat both
## alike. The trip-free mechanism and trip indication are not modelled.
##
## Every face shares the drawn head's hex nut, dark field and lever
## (CabinOverheadEquipment.NUT_RADIUS, LEVER_LENGTH and so on): sheet 4 draws
## the side-panel and overhead levers with one glyph, at one scale. The
## standard (side-panel) face fits its touch volume and pinch reach inside
## the side panels' ~24 mm lever pitch; face_style "overhead" takes the
## overhead bank's finish and fits them to its tighter 18.6 mm head pitch.
## Up relative to the head's own legend is closed on both (inverted overhead
## rows are placed at rot_deg 180).
##
## In VR the lever can also be pinched and thrown (VR_ACCEPTANCE A5): pinch
## the lever (tracked thumb and index, or a controller trigger at the
## fingertip) and move the hand THROW_M along the throw, up to close or down
## to open. The lever latches in its new position and the pinch acts once.
##
## Writes (pinch throw): the channel, player.breaker_throws,
## player.last_throw_channel
extends ControlBase

## Hand travel along the throw (local y) that throws the pinched lever, metres.
const THROW_M := 0.01
## Only a pinch takes a lever (grabber.gd grab_kinds).
var grab_kinds := ["pinch"]
## Reach around the lever tip within which a pinch takes hold, metres: under
## half the side panels' ~24 mm pitch (their closest live levers are 23.4 mm
## apart), or half the overhead's 18.6 mm pitch.
var grab_radius := 0.011
var grabbed_by: Node = null
var _grab_y := 0.0
var _acted := false

@export var rated_amps: float = 5.0
@export var initial_closed: bool = true
@export var throw_deg: float = 25.0
@export var face_style: String = "standard"

var closed: bool = true:
	set = set_closed

@onready var _lever: Node3D = $Lever


func _ready() -> void:
	super()
	add_to_group(Grabber.GROUP)
	_build_face()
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


## Fit the shared low-poly nut, dark field and lever. The standard face
## keeps the scene's metal finish and a 21 x 26 x 28 mm touch volume: the
## overhead face's box scaled from its 18.6 mm pitch to the side panels'
## ~24 mm, narrow enough that neighbouring levers' volumes do not meet
## (closest live pitch 23.4 mm) and tall enough to cover the tip in both throws
## (CB rows are ~42 mm apart). The overhead face takes the bank's finish and
## a touch volume inside its 18.6 mm head pitch.
func _build_face() -> void:
	var bushing: MeshInstance3D = $Bushing
	bushing.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, CabinOverheadEquipment.NUT_Z))
	bushing.mesh = CabinOverheadEquipment.nut_mesh()
	var field := MeshInstance3D.new()
	field.name = "Field"
	field.position.z = CabinOverheadEquipment.FIELD_Z
	field.mesh = CabinOverheadEquipment.field_mesh()
	add_child(field)
	_lever.position.z = CabinOverheadEquipment.LEVER_PIVOT_Z
	var mesh: MeshInstance3D = $Lever/Mesh
	mesh.transform = Transform3D.IDENTITY
	mesh.mesh = CabinOverheadEquipment.lever_mesh()
	throw_deg = CabinOverheadEquipment.LEVER_THROW_DEG
	if face_style != "overhead":
		return
	bushing.material_override = null
	mesh.material_override = null
	grab_radius = 0.009
	# Covers the tip in both throws without reaching the next head.
	var touch: Area3D = $Touch
	touch.position.z = 0.013
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.018, 0.020, 0.022)
	($Touch/CollisionShape3D as CollisionShape3D).shape = shape


# --- grabbable contract (grabber.gd), pinch only ---

func grab_point() -> Vector3:
	return _lever.to_global(Vector3(0, 0, CabinOverheadEquipment.LEVER_LENGTH)) if _lever else global_position


func can_grab() -> bool:
	return is_inside_tree() and _interaction_allowed()


func grab_begin(grabber: Node) -> bool:
	if grabbed_by != null or not can_grab():
		return false
	grabbed_by = grabber
	_grab_y = to_local(grabber.global_position).y
	_acted = false
	return true


func grab_update(hand: Transform3D) -> void:
	if grabbed_by == null or _acted:
		return
	var dy := to_local(hand.origin).y - _grab_y
	if (dy >= THROW_M and not closed) or (dy <= -THROW_M and closed):
		_acted = true
		set_closed(not closed)
		Bus.set_value("player.breaker_throws", int(Bus.get_value("player.breaker_throws", 0)) + 1)
		Bus.set_value("player.last_throw_channel", channel)
		Haptics.pulse(grabbed_by, &"detent")


func grab_end() -> void:
	grabbed_by = null


func _exit_tree() -> void:
	grabbed_by = null


## Up closes, down opens, a click toggles.
func actuate(dir: int) -> void:
	match dir:
		1: set_closed(true)
		-1: set_closed(false)
		_: set_closed(not closed)
