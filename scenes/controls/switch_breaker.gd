## Lever-type switch/circuit breaker, as drawn on the S/C 4 side
## switch/circuit breaker panels (SEDR 300 Vol. I Fig. 3-5 sheet 4). Lever up
## = closed (bool true on the channel); down = open. An automatic trip (the
## electrical protection writing false) drops the lever, and the crew resets
## it by pushing it back up. Same channel contract as the push-pull
## CircuitBreaker, so loads, feeds, protection and checkpoints treat both
## alike. The trip-free mechanism and trip indication are not modelled.
##
## face_style "overhead" gives the smaller head of the overhead
## switch/circuit breaker panel, sharing CabinOverheadEquipment's lever and
## nut geometry. Up relative to the head's own legend is closed there too
## (inverted overhead rows are placed at rot_deg 180).
extends ControlBase

@export var rated_amps: float = 5.0
@export var initial_closed: bool = true
@export var throw_deg: float = 25.0
@export var face_style: String = "standard"

var closed: bool = true:
	set = set_closed

@onready var _lever: Node3D = $Lever


func _ready() -> void:
	super()
	if face_style == "overhead":
		_build_overhead_face()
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


## Swap the side-panel head for the overhead bank's low-poly nut, dark field
## and lever, and fit the touch volume to its 18.6 mm head pitch.
func _build_overhead_face() -> void:
	var bushing: MeshInstance3D = $Bushing
	bushing.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0035))
	bushing.mesh = CabinOverheadEquipment.cylinder_mesh(0.0090, 0.005, 6, "hatch")
	bushing.material_override = null
	var field := MeshInstance3D.new()
	field.name = "Field"
	field.position.z = 0.0075
	field.mesh = CabinOverheadEquipment.cylinder_mesh(0.0065, 0.005, 12, "bezel")
	add_child(field)
	_lever.position.z = CabinOverheadEquipment.LEVER_PIVOT_Z
	var mesh: MeshInstance3D = $Lever/Mesh
	mesh.transform = Transform3D.IDENTITY
	mesh.mesh = CabinOverheadEquipment.lever_mesh()
	mesh.material_override = null
	throw_deg = CabinOverheadEquipment.LEVER_THROW_DEG
	# Covers the tip in both throws without reaching the next head.
	var touch: Area3D = $Touch
	touch.position.z = 0.013
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.018, 0.020, 0.022)
	($Touch/CollisionShape3D as CollisionShape3D).shape = shape


## Up closes, down opens, a click toggles.
func actuate(dir: int) -> void:
	match dir:
		1: set_closed(true)
		-1: set_closed(false)
		_: set_closed(not closed)
