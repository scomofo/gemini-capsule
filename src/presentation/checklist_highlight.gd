## Checklist highlight (VR_INTERACTION.md §5): a subtle translucent frame
## around the next control of the procedure the checklist assist is
## following. Off in authentic mode and when the wrist menu turns it off.
## Presentation only.
##
## Reads:  present.checklist.next_control, present.comfort.authentic,
##         present.checklist.highlight_enabled
## Writes: present.checklist.highlight
class_name ChecklistHighlight
extends Node3D

var controls: Dictionary = {}   # id -> ControlBase, from Main
var _frame: MeshInstance3D
var _target: String = ""
var _t := 0.0


func _ready() -> void:
	_frame = MeshInstance3D.new()
	_frame.name = "Frame"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.028
	tm.outer_radius = 0.034
	_frame.mesh = tm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.4, 0.9, 0.5, 0.7)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = Color(0.4, 0.9, 0.5)
	_frame.material_override = m
	_frame.visible = false
	add_child(_frame)
	Bus.subscribe("present.checklist.next_control", func(v): _target = str(v); update())
	Bus.subscribe("present.comfort.authentic", func(_v): update())
	Bus.subscribe("present.checklist.highlight_enabled", func(_v): update())


func update() -> void:
	var enabled := bool(Bus.get_value("present.checklist.highlight_enabled", true)) \
		and not bool(Bus.get_value("present.comfort.authentic", false))
	var c: Node3D = controls.get(_target, null)
	var show := enabled and c != null
	if show:
		# Sit just in front of the control, facing the same way it does.
		_frame.global_transform = c.global_transform * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, 0.012))
	_frame.visible = show
	Bus.set_value("present.checklist.highlight", show)


func _process(delta: float) -> void:
	if _frame.visible:
		_t += delta
		(_frame.material_override as StandardMaterial3D).emission_energy_multiplier = 1.0 + 0.8 * sin(_t * 4.0)
