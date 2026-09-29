## Flight Director Attitude Indicator. The ball is fixed to the reference
## frame (the platform, in orbit-rate mode = LVLH) while the case is fixed
## to the vehicle, so the ball's orientation in the instrument is the
## inverse of the vehicle's attitude relative to that reference.
## Reads guid.indicator.attitude (Quaternion, body relative to LVLH-aligned body).
##
## With [member needle_prefix] set, three flight director needles sit in
## front of the ball (see FlightDirector): a roll index at the top that moves
## sideways, a horizontal pitch bar and a vertical yaw bar. Reads
## <needle_prefix>.roll/.pitch/.yaw, each -1..1.
extends Node3D

@export var channel: String = "guid.indicator.attitude"
@export var needle_prefix: String = ""

## Needle travel at full scale, m, and their plane in front of the ball.
const NEEDLE_TRAVEL := 0.030
const NEEDLE_Z := 0.068

var _needles := {}

@onready var _ball: MeshInstance3D = $Ball


func _ready() -> void:
	_apply_case()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;
varying vec3 p;
void vertex() { p = normalize(VERTEX); }
void fragment() {
	// Ball +Y = \"up\" (away from nadir), +Z = nose direction in the reference frame.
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
	if needle_prefix != "":
		_build_needles()


func _build_needles() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.93, 0.9, 0.78)
	mat.roughness = 0.5
	for spec in [["roll", Vector3(0.003, 0.012, 0.002), Vector3(0, 0.040, NEEDLE_Z)],
			["pitch", Vector3(0.070, 0.002, 0.0015), Vector3(0, 0, NEEDLE_Z)],
			["yaw", Vector3(0.002, 0.070, 0.0015), Vector3(0, 0, NEEDLE_Z + 0.002)]]:
		var box := BoxMesh.new()
		box.size = spec[1]
		var needle := MeshInstance3D.new()
		needle.name = "Needle" + String(spec[0]).capitalize()
		needle.mesh = box
		needle.material_override = mat
		needle.position = spec[2]
		add_child(needle)
		_needles[spec[0]] = [needle, spec[2]]
		Bus.subscribe("%s.%s" % [needle_prefix, spec[0]], _on_needle.bind(spec[0]))


## Deflection of needle [param axis] in the instrument face, -1..1.
func _on_needle(v: Variant, axis: String) -> void:
	var entry: Array = _needles[axis]
	var needle: MeshInstance3D = entry[0]
	var rest: Vector3 = entry[1]
	var d := clampf(float(v) if v != null else 0.0, -1.0, 1.0) * NEEDLE_TRAVEL
	# Roll and yaw needles move sideways, the pitch bar up and down.
	needle.position = rest + (Vector3(0, d, 0) if axis == "pitch" else Vector3(d, 0, 0))


func needle_offset(axis: String) -> Vector3:
	var entry: Array = _needles[axis]
	return (entry[0] as Node3D).position - (entry[1] as Vector3)


## Case furniture so the ball reads as an instrument, not a floating globe.
## Ring radii and the aircraft symbol are estimated presentation values.
func _apply_case() -> void:
	var bezel := get_node_or_null("Bezel") as MeshInstance3D
	if bezel:
		bezel.material_override = CabinMaterials.get_material("bezel")
	if has_node("MaskRing"):
		return
	var ring := MeshInstance3D.new()
	ring.name = "MaskRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.044
	torus.outer_radius = 0.056
	torus.rings = 24
	torus.ring_segments = 16
	ring.mesh = torus
	ring.material_override = CabinMaterials.get_material("bezel")
	ring.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.0, 0.048))
	add_child(ring)
	var ac := Node3D.new()
	ac.name = "Aircraft"
	ac.position = Vector3(0.0, 0.0, 0.066)
	add_child(ac)
	var wing := MeshInstance3D.new()
	wing.name = "Wings"
	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(0.028, 0.0016, 0.001)
	wing.mesh = wing_mesh
	var ac_mat := StandardMaterial3D.new()
	ac_mat.albedo_color = Color(0.92, 0.78, 0.18)
	ac_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wing.material_override = ac_mat
	ac.add_child(wing)
	var fuse := MeshInstance3D.new()
	fuse.name = "Fuselage"
	var fuse_mesh := BoxMesh.new()
	fuse_mesh.size = Vector3(0.0016, 0.012, 0.001)
	fuse.mesh = fuse_mesh
	fuse.material_override = ac_mat
	fuse.position = Vector3(0.0, -0.003, 0.0)
	ac.add_child(fuse)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	var glass_mesh := CylinderMesh.new()
	glass_mesh.top_radius = 0.046
	glass_mesh.bottom_radius = 0.046
	glass_mesh.height = 0.0015
	glass.mesh = glass_mesh
	glass.material_override = CabinMaterials.get_material("instrument_glass")
	glass.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.0, 0.068))
	add_child(glass)


func _on_attitude(q: Variant) -> void:
	if not (q is Quaternion):
		return
	# q maps LVLH-aligned body vectors to actual body vectors (in the LVLH
	# frame). In Godot axes: R_godot = B * R_body * B^-1.
	var b := Frames.BODY_TO_GODOT
	var r_godot := b * Basis(q as Quaternion) * b.inverse()
	# The ball shows the reference frame as seen from the case.
	_ball.global_transform.basis = r_godot.inverse()
