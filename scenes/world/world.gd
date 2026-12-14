## Read-only outside view in the cabin frame. The background ray renderer
## preserves Earth's angular size without far-plane clipping or false stereo
## parallax from drawing a kilometres-scale planet beside a metres-scale cabin.
extends Node3D

const WORLD_SCALE: float = 1000.0
const RADIUS_KM := Orbit.RE / WORLD_SCALE
const SUN_RADIUS_RAD := 0.00465  # Mean apparent solar semidiameter.
const MOON_RADIUS_M := 1737400.0
## Estimated deep-water swells. Wave vectors in Earth-fixed radians/metre.
const WAVE_VECTORS := Basis(Vector3(0.12, -0.15, 0.07), Vector3(0.38, 0.22, -0.34), Vector3(-0.47, 1.42, -0.39))
const SKY_SHADER := preload("res://src/presentation/shaders/orbital_sky.gdshader")
const EARTH_MAP := preload("res://assets/textures/world/earth_june.jpg")
const CLOUD_MAP := preload("res://assets/textures/world/clouds_2k.jpg")
const STAR_MAP := preload("res://assets/textures/world/stars_4k.jpg")

@export var dynamics_path: NodePath
@export var environment_path: NodePath
@onready var _sun: DirectionalLight3D = $Sun
@onready var _full_sun_energy := _sun.light_energy
@onready var _cast_sun_shadows := _sun.shadow_enabled

var _dyn: Dynamics
var earth_centre_cabin: Vector3 = Vector3.ZERO
var sky_material: ShaderMaterial
var solar_visibility := 0.0
var _last_jd := -1.0
var _last_position := Vector3.ZERO
var _last_attitude := Quaternion.IDENTITY


func _ready() -> void:
	_dyn = get_node_or_null(dynamics_path)
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("earth_map", EARTH_MAP)
	sky_material.set_shader_parameter("cloud_map", CLOUD_MAP)
	sky_material.set_shader_parameter("star_map", STAR_MAP)
	sky_material.set_shader_parameter("earth_radius_km", RADIUS_KM)
	sky_material.set_shader_parameter("sun_angular_radius", SUN_RADIUS_RAD)
	sky_material.set_shader_parameter("wave_vectors", WAVE_VECTORS)
	var environment_node := get_node_or_null(environment_path) as WorldEnvironment
	if environment_node != null:
		# Each fresh flight owns its sky; never mutate a shared scene resource.
		var environment := environment_node.environment.duplicate() as Environment
		var sky := Sky.new()
		sky.sky_material = sky_material
		sky.radiance_size = Sky.RADIANCE_SIZE_256  # Required by Godot's real-time filter.
		sky.process_mode = Sky.PROCESS_MODE_REALTIME
		environment.sky = sky
		environment.background_mode = Environment.BG_SKY
		environment_node.environment = environment
	_process(0.0)


func _process(_delta: float) -> void:
	if _dyn == null or sky_material == null:
		return
	var jd := SimClock.julian_date()
	var r_eci := _dyn.orbit.r.to_v3()
	# Avoid rebuilding sky radiance on every render frame when paused or
	# between simulation ticks. A frozen-time pose change still matters.
	if r_eci.is_zero_approx() or (jd == _last_jd and r_eci == _last_position and _dyn.attitude.q == _last_attitude):
		return
	_last_jd = jd
	_last_position = r_eci
	_last_attitude = _dyn.attitude.q
	var cabin_from_eci: Basis = Frames.BODY_TO_GODOT * _dyn.attitude.body_from_eci()
	earth_centre_cabin = cabin_from_eci * (-r_eci / WORLD_SCALE)
	var sun_eci := Ephemeris.sun_direction(jd)
	var sun_cabin := cabin_from_eci * sun_eci
	_sun.basis = Basis.looking_at(-sun_cabin, _up_for(-sun_cabin))
	# Match the propagator's spherical radius. Tiny presentation-only eye
	# clearance avoids intersecting the ground at exactly zero pad altitude.
	var altitude := maxf(0.002, _dyn.orbit.altitude() / WORLD_SCALE)
	var observer := r_eci.normalized() * (RADIUS_KM + altitude)
	solar_visibility = visible_sun_fraction(observer, sun_eci)
	# Leave node visibility to inspection tools. A zero-energy light alone
	# can still incur shadow passes in total eclipse.
	var energy := _full_sun_energy * solar_visibility
	if _sun.light_energy != energy:
		_sun.light_energy = energy
	var shadows := _cast_sun_shadows and solar_visibility > 0.0
	if _sun.shadow_enabled != shadows:
		_sun.shadow_enabled = shadows
	sky_material.set_shader_parameter("solar_visibility", solar_visibility)
	sky_material.set_shader_parameter("altitude_km", altitude)
	sky_material.set_shader_parameter("observer_eci_km", observer)
	sky_material.set_shader_parameter("eci_from_cabin", cabin_from_eci.inverse())
	sky_material.set_shader_parameter("ecef_from_eci", Frames.eci_to_ecef_basis(jd))
	sky_material.set_shader_parameter("sun_eci", sun_eci)
	var moon := Ephemeris.moon(jd)
	var to_moon: Vector3 = moon["dir"] * float(moon["distance"]) - r_eci
	sky_material.set_shader_parameter("moon_eci", to_moon.normalized())
	sky_material.set_shader_parameter("moon_angular_radius", asin(MOON_RADIUS_M / to_moon.length()))
	if altitude < 3.0:
		sky_material.set_shader_parameter("wave_phase", wave_phase(_dyn.orbit.r, jd, SimClock.get_seconds))


## Visible area of a uniformly bright disc cut by the local tangent to the
## spherical limb. At Gemini altitudes Earth subtends over 140 degrees.
static func visible_sun_fraction(observer_km: Vector3, to_sun: Vector3) -> float:
	var depression := acos(RADIUS_KM / maxf(RADIUS_KM, observer_km.length()))
	var elevation := asin(clampf(observer_km.normalized().dot(to_sun), -1.0, 1.0))
	var x := clampf((elevation + depression) / SUN_RADIUS_RAD, -1.0, 1.0)
	return (acos(-x) + x * sqrt(1.0 - x * x)) / PI


## Reduce the large Earth-fixed phase in double precision. Only metre-scale
## camera-relative offsets and a wrapped phase go to the shader. GET keeps
## the motion deterministic across pauses, time acceleration and restores.
static func wave_phase(r_eci: Vec3d, jd: float, get_s: float) -> Vector3:
	var g := Frames.gmst_rad(jd)
	var r_ecef := Vec3d.new(cos(g) * r_eci.x + sin(g) * r_eci.y, cos(g) * r_eci.y - sin(g) * r_eci.x, r_eci.z)
	var phase := Vector3.ZERO
	for i in 3:
		var k := WAVE_VECTORS[i]
		phase[i] = fposmod(r_ecef.dot(Vec3d.from_v3(k)) - sqrt(9.80665 * k.length()) * get_s, TAU)
	return phase


static func _up_for(dir: Vector3) -> Vector3:
	return Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT


## The same equirectangular convention used by the Earth shader: Greenwich
## in the centre, east to the right, north at the top. Useful for QA locators.
static func earth_uv(ecef_direction: Vector3) -> Vector2:
	var n := ecef_direction.normalized()
	return Vector2(0.5 + atan2(n.y, n.x) / TAU, 0.5 - asin(clampf(n.z, -1.0, 1.0)) / PI)


## NASA's celestial map has RA 0 at the centre and RA increasing to the left.
static func star_uv(eci_direction: Vector3) -> Vector2:
	var uv := earth_uv(eci_direction)
	return Vector2(1.0 - uv.x, uv.y)
