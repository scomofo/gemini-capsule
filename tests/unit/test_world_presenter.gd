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


func test_launch_roll_keeps_the_pad_azimuth_through_vertical_flight() -> void:
	var seq := MissionSequencer.new()
	seq.dynamics = _dyn
	add_child_autofree(seq)
	seq.start("prelaunch", 0.0)
	seq.inject_event("liftoff")
	_world._process(0.0)
	var sun := _world.get_node("Sun") as DirectionalLight3D
	var body := _dyn.attitude.eci_from_body()
	var radial := _dyn.orbit.r.to_v3().normalized()
	var east := Vector3.BACK.cross(radial).normalized()
	var north := radial.cross(east)
	var az := deg_to_rad(float(seq.mission.ascent.launch_azimuth_deg))
	assert_lt(rad_to_deg(body.x.angle_to(radial)), 0.001, "vertical nose on the pad")
	assert_lt(rad_to_deg(body.z.angle_to(east * sin(az) + north * cos(az))), 0.001, "roll follows launch heading")
	var worst_axis := 0.0
	var worst_sun := 0.0
	for step in 50:
		var previous_sun := sun.basis.z
		SimClock.advance(0.02)
		_world._process(0.0)
		var next := _dyn.attitude.eci_from_body()
		for axis in 3:
			worst_axis = maxf(worst_axis, rad_to_deg(next[axis].angle_to(body[axis])))
		worst_sun = maxf(worst_sun, rad_to_deg(previous_sun.angle_to(sun.basis.z)))
		body = next
	assert_almost_eq(SimClock.get_seconds, 1.0, 1e-6)
	assert_lt(worst_axis, 0.01, "no roll snap across the first 1 m/s")
	assert_lt(worst_sun, 0.01, "no flash of the Sun across the cockpit")


func test_direct_start_eclipse_and_observed_solar_disc_agree() -> void:
	var sun := _world.get_node("Sun") as DirectionalLight3D
	var full := sun.light_energy
	assert_gt(full, 0.0)
	_world._process(0.0)
	assert_false(sun.shadow_enabled, "no direct shadow pass in eclipse")
	assert_eq(sun.light_energy, 0.0)
	sun.visible = false  # An inspection tool can hide the light independently.
	var previous := 0.0
	for t in range(642, 655):
		_dyn.orbit.propagate(t - SimClock.get_seconds, 1.0)
		SimClock.get_seconds = t
		_world._process(0.0)
		var visible: float = _world.solar_visibility
		assert_gte(visible, previous, "sunrise must be monotone")
		assert_lt(visible - previous, 0.15, "fraction changes continuously")
		assert_almost_eq(sun.light_energy, full * visible, 1e-5)
		assert_eq(sun.shadow_enabled, visible > 0.0)
		assert_false(sun.visible, "preserve the inspection setting")
		var shader: ShaderMaterial = _world.sky_material
		assert_almost_eq(float(shader.get_shader_parameter("solar_visibility")), visible, 1e-5)
		var expected := Frames.BODY_TO_GODOT * _dyn.attitude.body_from_eci() * Ephemeris.sun_direction(SimClock.julian_date())
		assert_lt(rad_to_deg(sun.basis.z.angle_to(expected)), 0.001)
		if t == 642:
			assert_eq(visible, 0.0)
		elif t == 648:
			assert_almost_eq(visible, 0.516, 0.01)
		elif t == 654:
			assert_eq(visible, 1.0)
		previous = visible


func test_moon_is_relative_to_the_spacecraft() -> void:
	_dyn.orbit.propagate(1455.0 - SimClock.get_seconds, 1.0)
	SimClock.get_seconds = 1455.0
	_world._process(0.0)
	var moon := Ephemeris.moon(SimClock.julian_date())
	var relative: Vector3 = moon.dir * moon.distance - _dyn.orbit.r.to_v3()
	var shader: ShaderMaterial = _world.sky_material
	var direction: Vector3 = shader.get_shader_parameter("moon_eci")
	assert_almost_eq(rad_to_deg(direction.angle_to(moon.dir)), 0.998, 0.001)
	assert_lt(rad_to_deg(direction.angle_to(relative)), 0.001)
	assert_almost_eq(float(shader.get_shader_parameter("moon_angular_radius")), asin(1737400.0 / relative.length()), 1e-8)


func test_sea_replays_at_the_same_earth_fixed_location_and_get() -> void:
	var mission := Mission.load_default()
	mission.start_on_pad(_dyn, 0.0)
	_world._process(0.0)
	var shader: ShaderMaterial = _world.sky_material
	var start: Vector3 = shader.get_shader_parameter("wave_phase")
	assert_almost_eq(float(shader.get_shader_parameter("altitude_km")), 0.002, 1e-6)
	SimClock.get_seconds = 0.25
	_world._process(0.0)
	assert_ne(shader.get_shader_parameter("wave_phase"), start)
	var restored: Vector3 = shader.get_shader_parameter("wave_phase")
	_world._process(1.0)
	assert_eq(shader.get_shader_parameter("wave_phase"), restored, "render frames cannot move the water")
	SimClock.get_seconds = 0.0
	_world._process(0.0)
	assert_eq(shader.get_shader_parameter("wave_phase"), start)
