## The outside world, rendered around a cabin that never moves
## (ARCHITECTURE.md §2, §6). Each frame the vehicle's ECI position and
## attitude are read from Dynamics and the Earth, Sun, Moon and stars are
## placed in the cabin frame at 1 unit = WORLD_SCALE metres. Angular sizes
## are scale-invariant, so the view through the window is correct.
extends Node3D

## Metres per world unit for far objects. The cabin stays at 1 m per unit.
const WORLD_SCALE: float = 1000.0
const STAR_RADIUS: float = 60000.0     ## world units
const MOON_DISTANCE_UNITS: float = 40000.0  ## rendered closer, scaled to the true angular size

@export var dynamics_path: NodePath

@onready var _earth: Node3D = $Earth
@onready var _atmo: MeshInstance3D = $Earth/Atmosphere
@onready var _sun: DirectionalLight3D = $Sun
@onready var _moon: MeshInstance3D = $Moon
@onready var _stars: MeshInstance3D = $Stars

var _dyn: Dynamics
## Earth centre in the cabin frame (world units), for tests and the presenter.
var earth_centre_cabin: Vector3 = Vector3.ZERO


func _ready() -> void:
	_dyn = get_node_or_null(dynamics_path)
	_build_stars()
	_build_earth_material()


func _process(_delta: float) -> void:
	if _dyn == null:
		return
	var jd := SimClock.julian_date()
	# Cabin-from-ECI rotation: body_from_eci then Gemini body -> Godot axes.
	var cabin_from_eci: Basis = Frames.BODY_TO_GODOT * _dyn.attitude.body_from_eci()
	# Earth centre in the cabin frame.
	var r_eci := _dyn.orbit.r.to_v3()
	var earth_pos := cabin_from_eci * (-r_eci / WORLD_SCALE)
	earth_centre_cabin = earth_pos
	var earth_spin := Basis(Vector3.BACK, Frames.gmst_rad(jd))     # ECEF from ECI
	# Earth mesh: Godot sphere's +Y is the pole; ECI +Z is the pole.
	var pole_fix := Basis(Vector3.RIGHT, PI / 2.0)
	_earth.transform = Transform3D(cabin_from_eci * earth_spin * pole_fix, earth_pos)
	# Sun: directional light pointing from the Sun toward the cabin.
	var sun_dir_cabin := cabin_from_eci * Ephemeris.sun_direction(jd)
	_sun.transform = Transform3D(Basis.looking_at(-sun_dir_cabin, _up_for(-sun_dir_cabin)), Vector3.ZERO)
	var mat := _earth.get_node("Sphere").material_override as ShaderMaterial
	if mat:
		mat.set_shader_parameter("sun_dir", sun_dir_cabin)
	var amat := _atmo.material_override as ShaderMaterial
	if amat:
		amat.set_shader_parameter("sun_dir", sun_dir_cabin)
	# Moon.
	var m := Ephemeris.moon(jd)
	var moon_dir_cabin: Vector3 = cabin_from_eci * m["dir"]
	var angular_radius := 1737.4e3 / float(m["distance"])
	_moon.position = moon_dir_cabin * MOON_DISTANCE_UNITS
	_moon.scale = Vector3.ONE * (MOON_DISTANCE_UNITS * angular_radius)
	# Stars rotate with the inertial frame.
	_stars.transform = Transform3D(cabin_from_eci, Vector3.ZERO)


static func _up_for(dir: Vector3) -> Vector3:
	return Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT


## Placeholder star field: a seeded random sky with a magnitude-like size
## distribution. Replaced by the Yale catalogue (REFERENCE_SOURCES.md) later.
func _build_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1965
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for _i in range(4000):
		var z := rng.randf_range(-1.0, 1.0)
		var t := rng.randf_range(0.0, TAU)
		var s := sqrt(1.0 - z * z)
		verts.append(Vector3(s * cos(t), s * sin(t), z) * STAR_RADIUS)
		var m := pow(rng.randf(), 3.0)  # few bright stars
		var b := lerpf(0.25, 1.0, m)
		colors.append(Color(b, b, b * rng.randf_range(0.9, 1.1), m))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS, arrays)
	_stars.mesh = mesh
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, skip_vertex_transform;
void vertex() {
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POINT_SIZE = 1.5 + 3.0 * COLOR.a;
}
void fragment() {
	ALBEDO = COLOR.rgb;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_stars.material_override = mat


## Procedural Earth: noise continents, ice caps, specular ocean, a
## day/night terminator with city-light glow, plus a fresnel atmosphere.
## Placeholder for Blue Marble textures (REFERENCE_SOURCES.md BLUEMARBLE).
func _build_earth_material() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.9
	noise.fractal_octaves = 5
	var tex := NoiseTexture3D.new()
	tex.noise = noise
	tex.width = 64
	tex.height = 64
	tex.depth = 64
	tex.seamless = true
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;
uniform sampler3D land_noise;
uniform vec3 sun_dir = vec3(1.0, 0.0, 0.0);
varying vec3 obj_pos;
varying vec3 obj_normal;
void vertex() {
	obj_pos = VERTEX;
	obj_normal = NORMAL;
}
void fragment() {
	vec3 p = normalize(obj_pos);
	float n = texture(land_noise, p * 0.5 + 0.5).r;
	float lat = abs(p.y);
	float land = smoothstep(0.52, 0.56, n);
	vec3 ocean = vec3(0.02, 0.09, 0.25);
	vec3 veg = mix(vec3(0.10, 0.22, 0.06), vec3(0.45, 0.38, 0.22), smoothstep(0.56, 0.68, n));
	vec3 col = mix(ocean, veg, land);
	float ice = smoothstep(0.80, 0.90, lat + 0.15 * n);
	col = mix(col, vec3(0.9, 0.92, 0.95), ice);
	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float day = dot(n_world, normalize(sun_dir));
	ALBEDO = col;
	ROUGHNESS = mix(0.15, 0.9, land + ice);
	METALLIC = 0.0;
	float night = smoothstep(0.05, -0.15, day);
	EMISSION = vec3(1.0, 0.85, 0.5) * 0.25 * land * night * step(0.6, n);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("land_noise", tex)
	_earth.get_node("Sphere").material_override = mat
	var ash := Shader.new()
	ash.code = """
shader_type spatial;
render_mode blend_add, unshaded, cull_front, depth_draw_never;
uniform vec3 sun_dir = vec3(1.0, 0.0, 0.0);
uniform vec3 color : source_color = vec3(0.35, 0.6, 1.0);
void fragment() {
	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v_world = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float rim = pow(1.0 - abs(dot(n_world, v_world)), 3.0);
	float lit = clamp(dot(n_world, normalize(sun_dir)) + 0.3, 0.0, 1.0);
	ALBEDO = color * rim * lit * 1.4;
	ALPHA = rim * lit;
}
"""
	var amat := ShaderMaterial.new()
	amat.shader = ash
	_atmo.material_override = amat
