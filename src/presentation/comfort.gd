## Comfort aids (ROADMAP M5B, VR_INTERACTION.md §4). All optional and off
## in authentic mode; none of them ever moves the camera. Presentation
## only: reads body rates and the entry state, writes present.comfort.*.
##
## Reads:  guid.rate.*, aero.q_dyn_pa, mission.phase, guid.att.lvlh
## Writes: present.comfort.vignette (0..1), present.comfort.horizon (bool),
##         present.comfort.authentic (bool)
extends Node3D

## Vignette starts at this body rate (deg/s) and is full at vignette_full.
@export var vignette_start_deg_s: float = 5.0
@export var vignette_full_deg_s: float = 20.0
@export var vignette_enabled: bool = true
## Stabilised horizon ring (inauthentic aid), off by default.
@export var horizon_aid: bool = false
## Authentic mode disables every aid regardless of the switches above.
@export var authentic: bool = false

var vignette: float = 0.0
var _quad: MeshInstance3D
var _mat: ShaderMaterial
var _ring: MeshInstance3D


func _ready() -> void:
	# Full-screen quad just in front of the camera with a radial fade.
	_quad = MeshInstance3D.new()
	_quad.name = "Vignette"
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	_quad.mesh = qm
	_quad.position = Vector3(0, 0, -0.3)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, cull_disabled, depth_draw_never;
uniform float amount = 0.0;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float a = smoothstep(1.2 - amount, 1.6 - amount, r) * amount;
	ALBEDO = vec3(0.0);
	ALPHA = clamp(a, 0.0, 1.0);
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	_quad.material_override = _mat
	_quad.visible = false
	add_child(_quad)
	_ring = MeshInstance3D.new()
	_ring.name = "HorizonRing"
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


func _process(_delta: float) -> void:
	update_from_bus()


## Pure update so tests can drive it without frames.
func update_from_bus() -> void:
	var rate := Vector3(float(Bus.get_value("guid.rate.roll", 0.0)), float(Bus.get_value("guid.rate.pitch", 0.0)),
		float(Bus.get_value("guid.rate.yaw", 0.0))).length()
	var v := clampf(inverse_lerp(vignette_start_deg_s, vignette_full_deg_s, rate), 0.0, 1.0)
	# Re-entry deceleration also narrows the view.
	var q := float(Bus.get_value("aero.q_dyn_pa", 0.0))
	v = maxf(v, clampf(q / 30000.0, 0.0, 0.6))
	if authentic or not vignette_enabled:
		v = 0.0
	vignette = v
	_mat.set_shader_parameter("amount", v)
	_quad.visible = v > 0.01
	var horizon := horizon_aid and not authentic
	_ring.visible = horizon
	if horizon:
		# Ring lies in the LVLH horizontal plane as seen from the cabin.
		var q_att = Bus.get_value("guid.att.lvlh", null)
		if q_att is Quaternion:
			var b := Frames.BODY_TO_GODOT
			var r_godot := b * Basis(q_att as Quaternion) * b.inverse()
			_ring.global_transform.basis = r_godot.inverse() * Basis(Vector3.RIGHT, PI / 2.0)
	Bus.set_value("present.comfort.vignette", v)
	Bus.set_value("present.comfort.horizon", horizon)
	Bus.set_value("present.comfort.authentic", authentic)
