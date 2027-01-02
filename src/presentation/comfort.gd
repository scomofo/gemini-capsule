## Comfort aids (ROADMAP M5B, VR_INTERACTION.md §4). All optional and off
## in authentic mode; none of them ever moves the camera. Presentation
## only: reads body rates and the entry state, writes present.comfort.*.
##
## Reads:  guid.rate.*, aero.q_dyn_pa, guid.att.lvlh
## Writes: present.comfort.vignette (0..1), present.comfort.horizon (bool),
##         present.comfort.authentic (bool), present.comfort.mode
extends Node3D

## Vignette starts at this body rate (deg/s) and is full at vignette_full.
@export var vignette_start_deg_s: float = 5.0
@export var vignette_full_deg_s: float = 20.0
@export var vignette_enabled: bool = true
## Stabilised horizon ring (inauthentic aid), off by default.
@export var horizon_aid: bool = false
@export_enum("guided", "assisted", "authentic") var mode := "assisted"
## Existing saves and callers use this flag. Turning off the override
## restores the normal assisted flight without switching out of Guided.
var authentic: bool:
	get:
		return mode == "authentic"
	set(value):
		if value:
			mode = "authentic"
		elif mode == "authentic":
			mode = "assisted"

## Presentation time constant in seconds, independent of the mission clock.
const FADE_SECONDS := 0.12

var cabin: Node3D
var vignette: float = 0.0
var _ring: MeshInstance3D


func _ready() -> void:
	_set_window_amount(0.0)
	_ring = MeshInstance3D.new()
	_ring.name = "HorizonRing"
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tm := TorusMesh.new()
	tm.inner_radius = 0.98
	tm.outer_radius = 1.0
	_ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.albedo_color = Color(0.4, 0.9, 0.5, 0.5)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = rm
	_ring.visible = false
	add_child(_ring)


## The window shader computes the fade in each eye's projection. Confining
## it to the installed panes leaves controls, text and nearby hands alone.
func _set_window_amount(amount: float) -> void:
	if not is_instance_valid(cabin):
		return
	for node in get_tree().get_nodes_in_group(&"window"):
		if node is MeshInstance3D and cabin.is_ancestor_of(node):
			var glass := node.material_override as ShaderMaterial
			if glass:
				glass.set_shader_parameter(&"comfort_amount", amount)


func _process(delta: float) -> void:
	update_from_bus(delta)


## Frame updates ease the fade. An explicit menu or checkpoint refresh
## applies the requested state immediately, including the authentic override.
func update_from_bus(delta: float = 0.0) -> void:
	var rate := Vector3(float(Bus.get_value("guid.rate.roll", 0.0)), float(Bus.get_value("guid.rate.pitch", 0.0)),
		float(Bus.get_value("guid.rate.yaw", 0.0))).length()
	var v := clampf(inverse_lerp(vignette_start_deg_s, vignette_full_deg_s, rate), 0.0, 1.0)
	# Re-entry deceleration also narrows the view.
	var q := float(Bus.get_value("aero.q_dyn_pa", 0.0))
	v = maxf(v, clampf(q / 30000.0, 0.0, 0.6))
	if authentic or not vignette_enabled:
		v = 0.0
	elif delta > 0.0 and absf(v - vignette) > 0.0001:
		v = lerpf(vignette, v, 1.0 - exp(-delta / FADE_SECONDS))
	if v != vignette or delta == 0.0:
		vignette = v
		_set_window_amount(vignette)
	var horizon := horizon_aid and not authentic
	_ring.visible = horizon
	if horizon:
		# A TorusMesh already lies in XZ. Its +Y normal is local up, so
		# rotate from LVLH to the cabin without inheriting head rotation.
		var q_att = Bus.get_value("guid.att.lvlh", Quaternion.IDENTITY)
		if q_att is Quaternion:
			var b := Frames.BODY_TO_GODOT
			_ring.global_basis = b * Basis(q_att as Quaternion).transposed() * b.transposed()
	Bus.set_value("present.comfort.vignette", v)
	Bus.set_value("present.comfort.horizon", horizon)
	Bus.set_value("present.comfort.authentic", authentic)
	Bus.set_value("present.comfort.mode", mode)
