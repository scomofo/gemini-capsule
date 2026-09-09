## OpenXR seated rig. The rig's parent (PlayerAnchor) sits at the design eye
## point of the command pilot seat; recenter() moves the tracked head there.
extends XROrigin3D

@onready var _camera: XRCamera3D = $XRCamera3D


func _ready() -> void:
	call_deferred("recenter")


## Move the origin so that the current head position lands on the anchor
## (the design eye point), and yaw so the user faces -Z. Cabin geometry
## never moves.
func recenter() -> void:
	var head := _camera.transform
	var yaw := atan2(-head.basis.z.x, -head.basis.z.z)
	var offset := Basis(Vector3.UP, -yaw) * head.origin
	transform = Transform3D(Basis(Vector3.UP, -yaw), -offset)
