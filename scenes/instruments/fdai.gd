## Flight Director Attitude Indicator. The ball is fixed to the reference
## frame (the platform, in orbit-rate mode = LVLH) while the case is fixed
## to the vehicle, so the ball's orientation in the instrument is the
## inverse of the vehicle's attitude relative to that reference.
## Reads guid.indicator.attitude (Quaternion, body relative to LVLH-aligned body).
extends Node3D

@export var channel: String = "guid.indicator.attitude"

@onready var _ball: MeshInstance3D = $Ball


func _ready() -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;
varying vec3 p;
void vertex() { p = normalize(VERTEX); }
void fragment() {
	// Ball +Y = "up" (away from nadir), +Z = nose direction in the reference frame.
	float pitch = degrees(asin(clamp(p.y, -1.0, 1.0)));
	float yaw = degrees(atan(p.x, p.z));
	vec3 col = p.y > 0.0 ? vec3(0.55, 0.55, 0.58) : vec3(0.05, 0.05, 0.05);
	float pl = abs(fract(pitch / 30.0 + 0.5) - 0.5) * 30.0;
	float yl = abs(fract(yaw / 30.0 + 0.5) - 0.5) * 30.0 * cos(radians(pitch));
	float line = 1.0 - min(smoothstep(0.0, 1.2, pl), smoothstep(0.0, 1.2, yl));
	float horizon = 1.0 - smoothstep(0.0, 1.0, abs(pitch));
	col = mix(col, vec3(0.95), max(line * 0.7, horizon));
	ALBEDO = col;
	ROUGHNESS = 0.4;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_ball.material_override = mat
	Bus.subscribe(channel, _on_attitude)


func _on_attitude(q: Variant) -> void:
	if not (q is Quaternion):
		return
	# q maps LVLH-aligned body vectors to actual body vectors (in the LVLH
	# frame). In Godot axes: R_godot = B * R_body * B^-1.
	var b := Frames.BODY_TO_GODOT
	var r_godot := b * Basis(q as Quaternion) * b.inverse()
	# The ball shows the reference frame as seen from the case.
	_ball.global_transform.basis = r_godot.inverse()
