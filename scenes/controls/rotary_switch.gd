## Rotary selector with detents. Publishes the integer position. Position 0
## is the counter-clockwise stop; each detent turns the knob clockwise by
## [member detent_deg]. A fingertip crossing left-to-right steps clockwise.
extends ControlBase

@export var positions: int = 3
@export var labels: PackedStringArray = ["A", "B", "C"]
@export var detent_deg: float = 30.0
@export var initial_position: int = 0
## Angle of position 0 relative to straight up, degrees (negative = CCW).
@export var start_angle_deg: float = -30.0

var position_index: int = 0:
	set = set_position_index

@onready var _knob: Node3D = $Knob


func _ready() -> void:
	super()
	_add_detent_lettering()
	set_position_index(initial_position)


func _add_detent_lettering() -> void:
	if has_node("Detents"):
		return
	var det := Node3D.new()
	det.name = "Detents"
	det.position = Vector3(0.0, 0.0, 0.004)
	add_child(det)
	var n := maxi(positions, labels.size())
	for i in range(n):
		if i >= labels.size() or str(labels[i]).strip_edges() == "":
			continue
		var ang := deg_to_rad(start_angle_deg + detent_deg * i)
		var l := Label3D.new()
		l.name = "Detent%d" % i
		l.text = str(labels[i])
		l.font_size = 22
		l.pixel_size = 0.00016
		l.outline_size = 8
		l.outline_modulate = Color(0.02, 0.02, 0.02)
		l.modulate = CabinMaterials.lettering_colour()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.double_sided = true
		l.shaded = false
		l.render_priority = 1
		var r := 0.022
		l.position = Vector3(sin(ang) * r, cos(ang) * r, 0.0)
		det.add_child(l)


func set_position_index(i: int) -> void:
	position_index = clampi(i, 0, positions - 1)
	if _knob:
		_knob.rotation.z = -deg_to_rad(start_angle_deg + detent_deg * position_index)
	if channel != "":
		Bus.set_value(channel, position_index)


func _touch_direction(v_local: Vector3) -> int:
	return 1 if v_local.x > 0.0 else -1


func actuate(dir: int) -> void:
	if dir == 0:
		set_position_index((position_index + 1) % positions)
	else:
		set_position_index(position_index + dir)


func knob_angle_deg() -> float:
	return -rad_to_deg(_knob.rotation.z)
