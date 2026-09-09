## Base for every panel control. Subclasses implement actuate(); this class
## owns the touch volume, the bus binding, and the far-field click contract.
##
##   actuate(dir)  dir = +1 push up / -1 push down / 0 cycle (far-field click)
class_name ControlBase
extends Node3D

## Bus channel this control publishes to (see assets/data/cockpit/channels.csv).
@export var channel: String = ""
@export var label: String = ""
## Ignore repeated touches within this many seconds.
@export var retrigger_s: float = 0.25

var _touch: Area3D
var _last_touch_time: float = -1.0


func _ready() -> void:
	_touch = get_node_or_null("Touch")
	if _touch == null:
		_touch = Area3D.new()
		_touch.name = "Touch"
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.03, 0.05, 0.05)
		shape.shape = box
		_touch.add_child(shape)
		add_child(_touch)
	_touch.monitorable = true
	_touch.monitoring = true
	_touch.area_entered.connect(_on_area_entered)


func _on_area_entered(area: Area3D) -> void:
	if not area.is_in_group("interactor"):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_touch_time < retrigger_s:
		return
	_last_touch_time = now
	var v_local: Vector3 = global_transform.basis.inverse() * (area as Interactor).velocity
	# Crossing the lever: the finger's local Y motion decides the direction.
	actuate(1 if v_local.y > 0.0 else -1)


## Implemented by subclasses.
func actuate(_dir: int) -> void:
	pass
