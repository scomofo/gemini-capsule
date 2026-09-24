## Cable-operated O2 HI RATE RECOCK grip, SC-4 Fig. 3-5 sheet 4.
## Loop shape/placement retain the existing source fit. Six millimetres of
## outward travel and spring return are presentation estimates, not measured
## historical travel. The mechanical command itself has no electrical gate.
extends ControlBase

signal activated

@export var pull_travel: float = 0.006
## Fixed upper cable bend in this control's local frame, metres.
@export var cable_anchor: Vector3 = Vector3(-0.021538, -0.045033, 0.004)

const REST_Z := 0.009
const LOOP_RADIUS_X := 0.0026
const LOOP_RADIUS_Y := 0.009
const LOOP_TUBE_RADIUS := 0.00075
const CABLE_RADIUS := 0.00085

var pressed: bool = false
var value: bool = false:
	set = set_value

@onready var _grip: Node3D = $Grip
@onready var _shaft: MeshInstance3D = $Shaft


func _ready() -> void:
	super()
	# Contact spans the complete grip sweep and stays fixed. Moving this area
	# with the ring would eject a slowly pulling fingertip on the next frame,
	# causing ControlBase to mistake our animation for the crew withdrawing.
	var contact := BoxShape3D.new()
	contact.size = Vector3(0.012, 0.022, 0.006 + absf(pull_travel))
	$Touch/CollisionShape3D.shape = contact
	_touch.position.z = REST_Z + pull_travel * 0.5
	var loop := PackedVector3Array()
	for step in 13:
		var angle := TAU * float(step) / 12.0
		loop.append(Vector3(cos(angle) * LOOP_RADIUS_X, sin(angle) * LOOP_RADIUS_Y, 0))
	$Grip/Mesh.mesh = _tube_mesh(loop, LOOP_TUBE_RADIUS, CabinMaterials.get_material("hatch"))
	set_value(value)


func _touch_direction(v_local: Vector3) -> int:
	return 1 if v_local.z > 0.0 else 0


func actuate(dir: int) -> void:
	if dir < 0:
		release()
	else:
		pull()


func pull() -> void:
	if pressed:
		return
	value = true
	activated.emit()


func release() -> void:
	value = false


## Checkpoint assignment restores the contact, grip and cable together.
## It is state synchronization, not a new activation by the crew.
func set_value(next: bool) -> void:
	value = next
	pressed = next
	if _grip:
		_grip.position.z = REST_Z + (pull_travel if pressed else 0.0)
		_shaft.mesh = _tube_mesh(PackedVector3Array([
			Vector3(0, -0.008, _grip.position.z - 0.002), cable_anchor]),
			CABLE_RADIUS, CabinMaterials.get_material("bezel"))
	if channel != "":
		Bus.set_value(channel, value)


static func _tube_mesh(points: PackedVector3Array, radius: float, material: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	# Exact six-sided tube and polygon phase used by the passive source fit.
	CabinOverheadEquipment._tube(surface, points, radius)
	surface.index()
	return surface.commit()
