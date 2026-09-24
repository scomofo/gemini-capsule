## Gated lever: a ball knob that moves along a slot through its positions in
## order. Built for the S/C 3/4 ABORT CONTROL handle (SEDR 300 Vol. I
## Fig. 4-1): a yellow-and-black striped plate with a V-shaped gate, NORMAL at
## the top of the left arm, SHUTDOWN at the bottom of the V and ABORT at the
## top of the right arm, so the handle has to pass SHUTDOWN to reach ABORT.
## Plate and gate dimensions are [estimated] from the figure's proportions.
##
## Publishes the integer position on [member channel]. A fingertip moving
## along a gate arm steps the knob toward that arm's other end.
extends ControlBase

@export var positions: int = 3
@export var labels: PackedStringArray = ["NORMAL", "SHUTDOWN", "ABORT"]
@export var initial_position: int = 0
## Knob centre at each position, in the plate plane (m, +Y up).
@export var gate_points: PackedVector2Array = [Vector2(-0.022, 0.012), Vector2(0.0, -0.014), Vector2(0.024, 0.016)]
@export var plate_size: Vector2 = Vector2(0.085, 0.055)

const STRIPES := 7
const KNOB_RADIUS := 0.008
const YELLOW := Color(0.78, 0.62, 0.08)
const BLACK := Color(0.03, 0.03, 0.03)

var position_index: int = 0:
	set = set_position_index

var _knob: Node3D


func _ready() -> void:
	_build()
	super()
	set_position_index(initial_position)


func set_position_index(i: int) -> void:
	position_index = clampi(i, 0, positions - 1)
	if _knob:
		var p := gate_points[position_index]
		_knob.position = Vector3(p.x, p.y, 0.0)
	if channel != "":
		Bus.set_value(channel, position_index)


func actuate(dir: int) -> void:
	if dir == 0:
		set_position_index((position_index + 1) % positions)
	else:
		set_position_index(position_index + dir)


## +1 when the finger moves along the gate toward the next position, -1
## toward the previous one, 0 across the gate.
func _touch_direction(v_local: Vector3) -> int:
	var v := Vector2(v_local.x, v_local.y)
	var here := gate_points[position_index]
	var best := 0
	var best_along := 0.0
	for dir in [1, -1]:
		var j: int = position_index + dir
		if j < 0 or j >= positions:
			continue
		var along := v.dot((gate_points[j] - here).normalized())
		if along > best_along:
			best_along = along
			best = dir
	return best


func knob_position() -> Vector2:
	return Vector2(_knob.position.x, _knob.position.y)


func _build() -> void:
	var stripe_w := plate_size.x / STRIPES
	for i in STRIPES:
		var box := BoxMesh.new()
		box.size = Vector3(stripe_w, plate_size.y, 0.003)
		_mesh("Stripe%d" % i, box, Vector3(-plate_size.x / 2.0 + stripe_w * (i + 0.5), 0.0, 0.0015),
			YELLOW if i % 2 == 0 else BLACK, Basis(Vector3.BACK, deg_to_rad(-30.0)))
	for i in gate_points.size() - 1:
		var a := gate_points[i]
		var b := gate_points[i + 1]
		var slot := BoxMesh.new()
		slot.size = Vector3(0.006, a.distance_to(b) + 0.006, 0.001)
		var mid := (a + b) / 2.0
		_mesh("Gate%d" % i, slot, Vector3(mid.x, mid.y, 0.0032), BLACK,
			Basis(Vector3.BACK, (b - a).angle() - PI / 2.0))
	_knob = Node3D.new()
	_knob.name = "Knob"
	add_child(_knob)
	var stem := CylinderMesh.new()
	stem.top_radius = 0.0025
	stem.bottom_radius = 0.0025
	stem.height = 0.014
	_mesh("Stem", stem, Vector3(0, 0, 0.010), Color(0.5, 0.5, 0.5), Basis(Vector3.RIGHT, PI / 2.0), _knob)
	var ball := SphereMesh.new()
	ball.radius = KNOB_RADIUS
	ball.height = KNOB_RADIUS * 2.0
	_mesh("Ball", ball, Vector3(0, 0, 0.018), BLACK, Basis.IDENTITY, _knob)
	for i in labels.size():
		var label := Label3D.new()
		label.name = "Legend%d" % i
		label.text = labels[i]
		label.pixel_size = 0.00011
		label.font_size = 32
		label.outline_size = 0
		label.modulate = Color(0.95, 0.95, 0.9)
		var p := gate_points[i]
		label.position = Vector3(p.x, p.y + (0.013 if i != 1 else -0.013), 0.0035)
		add_child(label)
	var touch := Area3D.new()
	touch.name = "Touch"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(plate_size.x, plate_size.y, 0.04)
	shape.shape = box
	touch.add_child(shape)
	touch.position = Vector3(0, 0, 0.02)
	add_child(touch)


func _mesh(mesh_name: String, mesh: Mesh, at: Vector3, colour: Color, basis := Basis.IDENTITY,
		parent: Node = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	mi.transform = Transform3D(basis, at)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 0.6
	mi.material_override = mat
	parent.add_child(mi)
	return mi
