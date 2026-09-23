## Read-only outside view in the cabin frame. The background ray renderer
## preserves Earth's angular size without far-plane clipping or false stereo
## parallax from drawing a kilometres-scale planet beside a metres-scale cabin.
extends Node3D

const WORLD_SCALE: float = 1000.0
const SKY_SHADER := preload("res://src/presentation/shaders/orbital_sky.gdshader")
const EARTH_MAP := preload("res://assets/textures/world/earth_june.jpg")
const CLOUD_MAP := preload("res://assets/textures/world/clouds_2k.jpg")
const STAR_MAP := preload("res://assets/textures/world/stars_4k.jpg")

@export var dynamics_path: NodePath
@export var environment_path: NodePath
@onready var _sun: DirectionalLight3D = $Sun

var _dyn: Dynamics
var earth_centre_cabin: Vector3 = Vector3.ZERO
var sky_material: ShaderMaterial


func _ready() -> void:
	_dyn = get_node_or_null(dynamics_path)
	sky_material = ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	sky_material.set_shader_parameter("earth_map", EARTH_MAP)
	sky_material.set_shader_parameter("cloud_map", CLOUD_MAP)
	sky_material.set_shader_parameter("star_map", STAR_MAP)
	sky_material.set_shader_parameter("earth_radius_km", Orbit.RE / WORLD_SCALE)
	var environment_node := get_node_or_null(environment_path) as WorldEnvironment
	if environment_node != null:
		# Each fresh flight owns its sky; never mutate a shared scene resource.
		var environment := environment_node.environment.duplicate() as Environment
		var sky := Sky.new()
		sky.sky_material = sky_material
		sky.radiance_size = Sky.RADIANCE_SIZE_32
		sky.process_mode = Sky.PROCESS_MODE_REALTIME
		environment.sky = sky
		environment.background_mode = Environment.BG_SKY
		environment_node.environment = environment
	_process(0.0)


func _process(_delta: float) -> void:
	if _dyn == null or sky_material == null:
		return
	var jd := SimClock.julian_date()
	var cabin_from_eci: Basis = Frames.BODY_TO_GODOT * _dyn.attitude.body_from_eci()
	var r_eci := _dyn.orbit.r.to_v3()
	earth_centre_cabin = cabin_from_eci * (-r_eci / WORLD_SCALE)
	var sun_eci := Ephemeris.sun_direction(jd)
	var sun_cabin := cabin_from_eci * sun_eci
	_sun.basis = Basis.looking_at(-sun_cabin, _up_for(-sun_cabin))
	# Match the propagator's spherical radius. Tiny presentation-only eye
	# clearance avoids intersecting the ground at exactly zero pad altitude.
	var observer := r_eci / WORLD_SCALE
	if observer.length() < Orbit.RE / WORLD_SCALE + 0.002:
		observer = observer.normalized() * (Orbit.RE / WORLD_SCALE + 0.002)
	sky_material.set_shader_parameter("observer_eci_km", observer)
	sky_material.set_shader_parameter("eci_from_cabin", cabin_from_eci.inverse())
	sky_material.set_shader_parameter("ecef_from_eci", Frames.eci_to_ecef_basis(jd))
	sky_material.set_shader_parameter("sun_eci", sun_eci)
	var moon := Ephemeris.moon(jd)
	sky_material.set_shader_parameter("moon_eci", moon["dir"])
	sky_material.set_shader_parameter("moon_angular_radius", 1737.4e3 / float(moon["distance"]))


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
