## Two- or three-position toggle switch. Position 0 is lever down.
## Publishes the integer position, or its entry in [member values], on
## [member channel].
##
## Variants (COCKPIT_SPEC / VR_INTERACTION §3):
##  - guarded: a hinged guard covers the lever; the first push lifts the
##    guard, pushing down at [member guard_close_position] (0 unless set)
##    with the guard open closes it.
##  - channel_guard: a fixed black slotted channel either side of the lever
##    (not hinged; passive geometry only).
##  - lever_lock: the lever must be pulled out first; the first actuation
##    unlocks for [member unlock_window_s], the second moves it.
##  - momentary positions spring back to [member rest_position] on release.
extends ControlBase

@export var positions: int = 2
@export var labels: PackedStringArray = ["OFF", "ON"]
@export var throw_deg: float = 25.0
@export var initial_position: int = 0
@export var guarded: bool = false
## Position the lever sits at under the closed guard. Pushing down there
## with the guard open closes it. A switch whose rest is the centre of a
## momentary position (SEC GUIDANCE) closes over the centre.
@export var guard_close_position: int = 0
@export var channel_guard: bool = false
@export var lever_lock: bool = false
@export var unlock_window_s: float = 1.5
## Value published for each position (see RotarySwitch.values). Empty
## publishes the position index.
@export var values: PackedInt32Array = []
## Positions that spring back to rest_position when released.
@export var momentary_positions: PackedInt32Array = []
@export var rest_position: int = 0
## Touch volume width and height in metres (0 keeps the scene's 30 x 60 mm
## box). Close-pitch banks set a smaller box so neighbours' volumes do not
## meet.
@export var touch_width: float = 0.0
@export var touch_height: float = 0.0

var position_index: int = 0:
	set = set_position_index
var guard_open: bool = false:
	set = set_guard_open
var _unlocked_until: float = -1.0

@onready var _lever: Node3D = $Lever
@onready var _guard: Node3D = get_node_or_null("Guard")


func _ready() -> void:
	if touch_width > 0.0 and touch_height > 0.0:
		var box := BoxShape3D.new()
		box.size = Vector3(touch_width, touch_height, 0.05)
		($Touch/CollisionShape3D as CollisionShape3D).shape = box
	super()
	if _guard:
		_guard.visible = guarded
	if channel_guard:
		_build_channel_guard()
	set_position_index(initial_position)


## Two black side walls and a top bridge around the lever's throw.
func _build_channel_guard() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.03, 0.03)
	mat.roughness = 0.6
	var root := Node3D.new()
	root.name = "ChannelGuard"
	add_child(root)
	for part in [["Left", Vector3(-0.0085, 0.001, 0.009), Vector3(0.003, 0.036, 0.018)],
			["Right", Vector3(0.0085, 0.001, 0.009), Vector3(0.003, 0.036, 0.018)],
			["Bridge", Vector3(0.0, 0.0205, 0.009), Vector3(0.020, 0.003, 0.018)]]:
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		var box := BoxMesh.new()
		box.size = part[2]
		mi.mesh = box
		mi.position = part[1]
		mi.material_override = mat
		root.add_child(mi)


func set_position_index(i: int) -> void:
	position_index = clampi(i, 0, positions - 1)
	if _lever:
		var t := 0.0 if positions == 1 else float(position_index) / float(positions - 1)
		_lever.rotation.x = deg_to_rad(lerpf(throw_deg, -throw_deg, t))
	if channel != "":
		Bus.set_value(channel, value_at(position_index))


## Channel value of position [param i].
func value_at(i: int) -> int:
	return values[i] if i < values.size() else i


func set_guard_open(open: bool) -> void:
	guard_open = open
	if _guard:
		_guard.rotation.x = deg_to_rad(-80.0) if open else 0.0


func is_unlocked() -> bool:
	return not lever_lock or Time.get_ticks_msec() / 1000.0 <= _unlocked_until


func actuate(dir: int) -> void:
	if guarded:
		if not guard_open:
			if dir >= 0:
				guard_open = true
			return
		if dir < 0 and position_index == guard_close_position:
			guard_open = false
			return
	if lever_lock and not is_unlocked():
		_unlocked_until = Time.get_ticks_msec() / 1000.0 + unlock_window_s
		return
	if dir == 0:
		set_position_index((position_index + 1) % positions)
	else:
		set_position_index(position_index + dir)
	if lever_lock:
		_unlocked_until = -1.0


func release() -> void:
	if momentary_positions.has(position_index):
		set_position_index(rest_position)
