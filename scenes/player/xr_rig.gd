## OpenXR seated rig. The XROrigin3D sits at the design eye point of the
## command pilot seat; recenter() moves the tracked head to that point.
extends XROrigin3D

## Height of the design eye point above the anchor, metres. Replaced by the
## datum-sheet value in M1.
@export var design_eye_height: float = 1.05

@onready var _camera: XRCamera3D = $XRCamera3D


func _ready() -> void:
	call_deferred("recenter")


## Move the origin so that the current head position lands on the design eye
## point, and yaw so the user faces -Z. Cabin geometry never moves.
func recenter() -> void:
	var head := _camera.transform
	var yaw := atan2(-head.basis.z.x, -head.basis.z.z)
	var target := Vector3(0.0, design_eye_height, 0.0)
	var offset := Basis(Vector3.UP, -yaw) * head.origin
	transform = Transform3D(Basis(Vector3.UP, -yaw), target - offset)
