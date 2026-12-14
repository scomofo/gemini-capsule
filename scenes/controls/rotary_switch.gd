## Rotary selector with detents. Publishes the integer position, or its
## entry in [member values] when set. Position 0
## is the counter-clockwise stop; each detent turns the knob clockwise by
## [member detent_deg]. A fingertip crossing left-to-right steps clockwise.
##
## Grab and twist (VR_INTERACTION.md §3, VR_ACCEPTANCE A6): a pinch or grip
## on the knob takes it, and the hand's twist about the knob axis since the
## grab steps the detents. A step needs half a detent plus TWIST_HYST of
## twist past the last one, in either direction, so tracking noise never
## chatters between two positions. The knob stops at its end positions;
## regrip to turn further. Each step pulses the controller.
##
## Writes (twist): the channel, player.rotary_twist_steps
extends ControlBase

## Extra twist, as a fraction of a detent, beyond the half-way point before
## a step (and back past it before the reverse step).
const TWIST_HYST := 0.15
## Knob face, local +Z, where a hand closes on it.
const GRAB_Z := 0.012
## A pinch or a grip takes the knob (grabber.gd grab_kinds).
var grab_kinds := ["pinch", "grip"]
## Reach around the knob face within which a hand takes hold, metres.
var grab_radius := 0.03
var grabbed_by: Node = null
var _grab_basis := Basis.IDENTITY
var _grab_index := 0

@export var positions: int = 3
@export var labels: PackedStringArray = ["A", "B", "C"]
@export var detent_deg: float = 30.0
@export var initial_position: int = 0
## Angle of position 0 relative to straight up, degrees (negative = CCW).
@export var start_angle_deg: float = -30.0
## Value published for each position, in detent order. Empty publishes the
## position index. Lets a selector keep its drawn detent order while its
## channel keeps the values its consumers and checkpoints already use.
@export var values: PackedInt32Array = []
## "round" keeps the scene's round knob and pointer. "bar" builds a black bar
## knob with side lugs, its long axis the pointer (the overhead DC-DC CONV,
## SEDR 300 Fig. 3-5 sheet 4); a white index marks the pointing end.
@export var knob_style: String = "round"

## Installed selectors inherit the panel's ink. The overhead selector
## already has its inverted legends printed on the equipment bank.
var detent_ink := CabinMaterials.lettering_colour()
var bank_detents := false
## Radius of the round knob's print, metres. Estimated to suit the pitch.
@export var detent_radius := 0.022

## Bar knob body, lug span and index, metres. The drawn bar at 600 dpi is
## ~72 x 122 px and the lugs span ~95 px (0.163 mm per px); the height
## off the panel is a fit.
const BAR_SIZE := Vector3(0.0118, 0.020, 0.012)
const BAR_LUGS := Vector3(0.0155, 0.004, 0.006)
const BAR_INDEX := Vector3(0.003, 0.005, 0.001)

var position_index: int = 0:
	set = set_position_index

@onready var _knob: Node3D = $Knob


func _ready() -> void:
	super()
	add_to_group(Grabber.GROUP)
	if knob_style == "bar":
		_build_bar_knob()
	else:
		# Leave 4.5 mm beyond the index for the digits on close-pitch
		# selectors. Only the mesh assembly changes, never grab position.
		var fit := clampf((detent_radius - 0.0045) / 0.015, 0.5, 1.0)
		_knob.scale = Vector3(fit, fit, 1.0)
	_add_detent_lettering()
	set_position_index(initial_position)


func _build_bar_knob() -> void:
	var knob_mat: Material = (_knob.get_node("Mesh") as MeshInstance3D).material_override
	var index_mat: Material = (_knob.get_node("Pointer") as MeshInstance3D).material_override
	for old in ["Mesh", "Pointer"]:
		var node := _knob.get_node(old)
		_knob.remove_child(node)
		node.free()
	for part in [["Bar", BAR_SIZE, Vector3(0, 0, BAR_SIZE.z * 0.5), knob_mat],
			["Lugs", BAR_LUGS, Vector3(0, 0, BAR_LUGS.z * 0.5), knob_mat],
			["Pointer", BAR_INDEX, Vector3(0, BAR_SIZE.y * 0.5 - BAR_INDEX.y, BAR_SIZE.z + BAR_INDEX.z * 0.5), index_mat]]:
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		var box := BoxMesh.new()
		box.size = part[1]
		mi.mesh = box
		mi.position = part[2]
		mi.material_override = part[3]
		_knob.add_child(mi)


func _add_detent_lettering() -> void:
	if bank_detents or has_node("Detents"):
		return
	var det := Node3D.new()
	det.name = "Detents"
	det.position.z = 0.006
	add_child(det)
	var n := maxi(positions, labels.size())
	for i in range(n):
		if i >= labels.size() or str(labels[i]).strip_edges() == "":
			continue
		var ang := deg_to_rad(start_angle_deg + detent_deg * i)
		var l := Label3D.new()
		l.name = "Detent%d" % i
		l.text = str(labels[i])
		l.font = ThemeDB.fallback_font
		l.font_size = 64
		l.pixel_size = 0.0036 / l.font_size
		l.outline_size = 0
		l.modulate = detent_ink
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.double_sided = true
		l.shaded = true
		l.render_priority = 1
		var direction := Vector3(sin(ang), cos(ang), 0.0)
		l.position = direction * detent_radius
		if knob_style == "bar":
			# SEDR 300 Fig. 3-5 sheet 3. Start the side legends outside
			# the bar's swept envelope. Long words extend away from the
			# index, leaving the top centre free for the upright detent.
			l.position = direction * 0.016
			if absf(direction.x) > 0.01:
				if l.text.length() > 9:
					l.text = l.text.replace(" ", "\n")
				var width := l.font.get_multiline_string_size(l.text,
					HORIZONTAL_ALIGNMENT_CENTER, -1, l.font_size).x * l.pixel_size
				l.position.x += signf(direction.x) * (width * 0.5 + 0.001)
		det.add_child(l)


func set_position_index(i: int) -> void:
	position_index = clampi(i, 0, positions - 1)
	if _knob:
		_knob.rotation.z = -deg_to_rad(start_angle_deg + detent_deg * position_index)
	if channel != "":
		Bus.set_value(channel, value_at(position_index))


## Channel value of detent [param i].
func value_at(i: int) -> int:
	return values[i] if i < values.size() else i


## Detent that publishes [param value], or -1.
func position_of_value(value: int) -> int:
	if values.is_empty():
		return value if value >= 0 and value < positions else -1
	return values.find(value)


func _touch_direction(v_local: Vector3) -> int:
	return 1 if v_local.x > 0.0 else -1


func actuate(dir: int) -> void:
	if dir == 0:
		set_position_index((position_index + 1) % positions)
	else:
		set_position_index(position_index + dir)


func knob_angle_deg() -> float:
	return -rad_to_deg(_knob.rotation.z)


# --- grabbable contract (grabber.gd) ---

func grab_point() -> Vector3:
	return global_transform * Vector3(0, 0, GRAB_Z)


func can_grab() -> bool:
	return is_inside_tree() and _interaction_allowed()


func grab_begin(grabber: Node) -> bool:
	if grabbed_by != null or not can_grab():
		return false
	grabbed_by = grabber
	_grab_basis = grabber.global_transform.basis.orthonormalized()
	_grab_index = position_index
	return true


func grab_update(hand: Transform3D) -> void:
	if grabbed_by == null:
		return
	var want := clampi(_grab_index + _steps_for(twist_deg(hand)), 0, positions - 1)
	while position_index != want:
		set_position_index(position_index + signi(want - position_index))
		Bus.set_value("player.rotary_twist_steps", int(Bus.get_value("player.rotary_twist_steps", 0)) + 1)
		Haptics.pulse(grabbed_by, &"detent")


func grab_end() -> void:
	grabbed_by = null


## Clockwise twist of the hand about the knob axis since the grab, degrees
## (as seen facing the panel; swing-twist, so tilting the hand adds none).
func twist_deg(hand: Transform3D) -> float:
	var frame := global_transform.basis.orthonormalized()
	var turned := frame.inverse() * (hand.basis.orthonormalized() * _grab_basis.inverse()) * frame
	var q := turned.get_rotation_quaternion()
	# Clockwise facing the panel is a negative turn about the knob's +Z.
	return -rad_to_deg(wrapf(2.0 * atan2(q.z, q.w), -PI, PI))


## Detent steps from the grab position for [param deg] of twist, with the
## hysteresis band measured from the position the knob is at now.
func _steps_for(deg: float) -> int:
	var f := deg / detent_deg
	var s := position_index - _grab_index
	while f >= s + 0.5 + TWIST_HYST:
		s += 1
	while f <= s - 0.5 - TWIST_HYST:
		s -= 1
	return s
