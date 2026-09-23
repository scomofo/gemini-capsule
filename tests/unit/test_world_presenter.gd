## The frame chain from ECI state to what the crew sees: Earth position in
## the cabin frame, sun direction, and the FDAI ball orientation.
extends GutTest

const WORLD := preload("res://scenes/world/world.tscn")
const FDAI := preload("res://scenes/instruments/fdai.tscn")

var _dyn: Dynamics
var _world: Node3D


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_dyn = Dynamics.new()
	_dyn.name = "Dynamics"
	add_child_autofree(_dyn)
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(_dyn)
	_world = WORLD.instantiate()
	add_child_autofree(_world)
	_world.dynamics_path = _dyn.get_path()
	_world._dyn = _dyn


func test_earth_is_below_the_crew_in_lvlh_attitude() -> void:
	_world._process(0.0)
	var c: Vector3 = _world.earth_centre_cabin
	# Distance in world units (km): orbit radius.
	assert_almost_eq(c.length() * 1000.0, _dyn.orbit.r.length(), 5000.0)
	# Crew-down (body +Z) is Godot -Y: the Earth centre sits at -Y.
	assert_gt(-c.normalized().y, 0.99)


func test_earth_moves_up_when_rolled_heads_down() -> void:
	_dyn.attitude.q = (_dyn.attitude.q * Quaternion(Vector3(1, 0, 0), PI)).normalized()
	_world._process(0.0)
	assert_gt(_world.earth_centre_cabin.normalized().y, 0.99)


func test_nose_forward_is_along_track() -> void:
	# Velocity direction in the cabin frame must be -Z (forward).
	_world._process(0.0)
	var cabin_from_eci: Basis = Frames.BODY_TO_GODOT * _dyn.attitude.body_from_eci()
	var v_cabin := cabin_from_eci * _dyn.orbit.v.to_v3().normalized()
	assert_gt(-v_cabin.z, 0.99)


func test_fdai_ball_counter_rotates_pitch() -> void:
	var fdai := FDAI.instantiate()
	add_child_autofree(fdai)
	Bus.set_value("guid.indicator.attitude", Quaternion.IDENTITY)
	var ball: MeshInstance3D = fdai.get_node("Ball")
	assert_almost_eq((ball.global_transform.basis.get_euler()).length(), 0.0, 1e-6)
	# Nose up 25 deg about body +Y: ball rotates -25 deg about Godot +X.
	Bus.set_value("guid.indicator.attitude", Quaternion(Vector3(0, 1, 0), deg_to_rad(25.0)))
	var e := ball.global_transform.basis.get_euler()
	assert_almost_eq(rad_to_deg(e.x), -25.0, 1e-3)
	assert_almost_eq(e.y, 0.0, 1e-6)
	assert_almost_eq(e.z, 0.0, 1e-6)


func test_dynamics_publishes_attitude_after_pitch() -> void:
	_dyn.attitude.q = (_dyn.attitude.q * Quaternion(Vector3(0, 1, 0), deg_to_rad(25.0))).normalized()
	SimClock.advance(0.02)
	var q: Quaternion = Bus.get_value("guid.att.lvlh")
	assert_almost_eq(rad_to_deg(q.get_angle()), 25.0, 0.1)
	assert_almost_eq(q.get_axis().dot(Vector3(0, 1, 0)), 1.0, 1e-3)


func test_geographic_and_celestial_maps_use_their_correct_handedness() -> void:
	assert_almost_eq(_world.earth_uv(Vector3.RIGHT), Vector2(0.5, 0.5), Vector2.ONE * 1e-6)
	assert_almost_eq(_world.earth_uv(Vector3.UP), Vector2(0.75, 0.5), Vector2.ONE * 1e-6)
	assert_almost_eq(_world.earth_uv(Vector3.BACK), Vector2(0.5, 0.0), Vector2.ONE * 1e-6)
	assert_almost_eq(_world.star_uv(Vector3.RIGHT), Vector2(0.5, 0.5), Vector2.ONE * 1e-6)
	assert_almost_eq(_world.star_uv(Vector3.UP), Vector2(0.25, 0.5), Vector2.ONE * 1e-6)


func test_sky_uses_delivered_images_and_actual_ephemeris_and_attitude() -> void:
	_world._process(0.0)
	var mat: ShaderMaterial = _world.sky_material
	assert_eq(mat.get_shader_parameter("earth_map").get_size(), Vector2(8192, 4096))
	assert_eq(mat.get_shader_parameter("star_map").get_size(), Vector2(4096, 2048))
	assert_eq(mat.get_shader_parameter("cloud_map").get_size(), Vector2(2048, 1024))
	assert_almost_eq(float(mat.get_shader_parameter("earth_radius_km")), Orbit.RE / 1000.0, 0.001)
	assert_almost_eq(mat.get_shader_parameter("observer_eci_km"), _dyn.orbit.r.to_v3() / 1000.0, Vector3.ONE * 0.001)
	var epoch := Bus.command_epoch
	_dyn.attitude.q = (_dyn.attitude.q * Quaternion(Vector3.RIGHT, 1.0)).normalized()
	SimClock.get_seconds += 123.0
	_world._process(0.0)
	var inverse: Basis = mat.get_shader_parameter("eci_from_cabin")
	var forward: Basis = Frames.BODY_TO_GODOT * _dyn.attitude.body_from_eci()
	assert_almost_eq(inverse * (forward * Vector3.RIGHT), Vector3.RIGHT, Vector3.ONE * 1e-5)
	var fixed: Basis = mat.get_shader_parameter("ecef_from_eci")
	assert_almost_eq(fixed * Vector3.RIGHT, Frames.eci_to_ecef(Vector3.RIGHT, SimClock.julian_date()), Vector3.ONE * 1e-5)
	assert_almost_eq(mat.get_shader_parameter("sun_eci"), Ephemeris.sun_direction(SimClock.julian_date()), Vector3.ONE * 1e-5)
	assert_eq(Bus.command_epoch, epoch, "view updates never issue flight commands")
