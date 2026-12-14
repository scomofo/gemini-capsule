## Derived flight loads and splashdown attitude must depend on the saved
## state, regardless of the phase that was on screen before the load.
extends GutTest

const CHECKPOINTS := "res://assets/data/missions/gemini_4/checkpoints/"
const LOADS := [
	"aero.q_dyn_pa", "aero.heating_proxy", "aero.rho", "aero.alpha_deg",
	"aero.lift_to_drag", "aero.plasma", "dyn.accel_g",
]
var rt: SimRuntime


func before_each() -> void:
	_reset_runtime()


func _reset_runtime() -> void:
	Bus.reset()
	SimClock.reset()
	rt = SimRuntime.build(self, "", false)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	for node in rt.systems.values() + rt.displays.values():
		autofree(node)


func _assert_cold() -> void:
	for channel in LOADS:
		assert_eq(Bus.get_value(channel), 0.0, channel)
	assert_eq(Bus.get_value("aero.blackout"), false)
	assert_true(rt.dynamics.last_aero.is_empty())


func _hot_checkpoint() -> Dictionary:
	assert_true(rt.load_checkpoint(CHECKPOINTS + "entry_interface.json"), rt.last_checkpoint_error)
	# Move the entry fixture deeper into the atmosphere at entry speed.
	# One normal step produces heating without a long descent in every test.
	var orbit := rt.dynamics.orbit
	orbit.r = orbit.r.normalized().mul(Orbit.RE + 70000.0)
	SimClock.advance(SimClock.FIXED_DT)
	assert_true(Bus.get_value("aero.blackout"))
	assert_gt(Bus.get_value("dyn.accel_g"), 0.0)
	return SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))


func test_hot_to_coast_clears_subscribers_even_while_paused() -> void:
	_hot_checkpoint()
	var received := []
	Bus.subscribe("aero.plasma", func(value): received.append(value))
	received.clear()
	SimClock.paused = true
	assert_true(rt.load_checkpoint(CHECKPOINTS + "orbit_coast.json"), rt.last_checkpoint_error)
	assert_true(SimClock.paused)
	assert_eq(received, [0.0], "the existing window subscriber must receive an explicit reset")
	_assert_cold()
	SimClock.paused = false
	SimClock.advance(SimClock.FIXED_DT)
	_assert_cold()
	SimClock.advance(5.0)
	_assert_cold()


func test_fresh_paused_restore_samples_saved_entry_before_the_first_tick() -> void:
	var hot := _hot_checkpoint()
	_reset_runtime()
	SimClock.paused = true
	assert_true(rt.restore(hot), rt.last_checkpoint_error)
	assert_true(SimClock.paused)
	assert_eq(SimClock.step_count, 0)
	assert_eq(SimClock.get_seconds, hot.clock.get_s)
	var dyn := rt.dynamics
	var expected := dyn.aero.accelerations(dyn.orbit.r, dyn.orbit.v, dyn.mass,
			dyn.attitude.body_from_eci(), dyn.cg, dyn.attitude.omega)
	assert_eq(Bus.get_value("aero.q_dyn_pa"), expected.q_dyn)
	assert_eq(Bus.get_value("aero.heating_proxy"), expected.heating)
	assert_eq(Bus.get_value("dyn.accel_g"), expected.a_eci.length() / Units.G0)
	assert_gt(Bus.get_value("aero.plasma"), 0.0)
	assert_true(Bus.get_value("aero.blackout"))
	var loads := dyn.last_aero
	SimClock.paused = false
	SimClock.advance(SimClock.FIXED_DT)
	assert_eq(Bus.get_value("aero.heating_proxy"), loads.heating)
	assert_eq(Bus.get_value("aero.q_dyn_pa"), loads.q_dyn)


func test_restore_samples_accepted_canopy_area_before_publishing_g() -> void:
	rt.sequencer.start("main_descent")
	var dyn := rt.dynamics
	var up := dyn.orbit.r.normalized()
	dyn.orbit.r = up.mul(Orbit.RE + 2000.0)
	dyn.orbit.v = Dynamics._corotation_velocity(dyn.orbit.r).sub(up.mul(20.0))
	rt.sequencer.inject_event("main")
	SimClock.get_seconds += 16.0
	var saved := rt.snapshot()
	var received := []
	Bus.subscribe("dyn.accel_g", func(value): received.append(value))
	received.clear()
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_true(Bus.get_value("recovery.main_full_open"))
	var area := float(Bus.get_value("recovery.cd_s"))
	var expected := dyn.aero.accelerations(dyn.orbit.r, dyn.orbit.v, dyn.mass,
			dyn.attitude.body_from_eci(), dyn.cg, dyn.attitude.omega, area)
	assert_eq(received, [expected.a_eci.length() / Units.G0], "no transient bare-body load")


func test_restored_launch_g_comes_from_the_ascent_profile() -> void:
	rt.sequencer.start("prelaunch")
	rt.sequencer.inject_event("liftoff")
	SimClock.advance(0.1)
	var launch := rt.snapshot()
	var expected := float(Bus.get_value("dyn.accel_g"))
	assert_gt(expected, 0.0)
	_hot_checkpoint()
	assert_true(rt.restore(launch), rt.last_checkpoint_error)
	assert_eq(Bus.get_value("dyn.accel_g"), expected)
	assert_eq(Bus.get_value("aero.plasma"), 0.0)
	assert_false(Bus.get_value("aero.blackout"))


func test_restored_thrust_tracks_the_saved_valves_without_burning_fuel() -> void:
	rt.sequencer.start("orbit_coast")
	var coast := rt.snapshot()
	var dyn := rt.dynamics
	Bus.set_value("prop.thruster.oams_10.cmd", true)
	dyn.tick(SimClock.FIXED_DT)
	var burning := rt.snapshot()
	var force := dyn.last_force_body
	assert_gt(force.length(), 0.0)
	assert_true(rt.restore(coast), rt.last_checkpoint_error)
	assert_eq(Bus.get_value("dyn.thrust_accel_body"), Vector3.ZERO)
	assert_eq(dyn.last_torque, Vector3.ZERO)
	assert_true(rt.restore(burning), rt.last_checkpoint_error)
	assert_eq(dyn.propellant, burning.dynamics.propellant)
	assert_eq(Bus.get_value("dyn.thrust_accel_body"), force / dyn.mass)


func test_water_contact_and_restore_hold_the_body_fixed_to_earth() -> void:
	rt.sequencer.start("main_descent")
	var dyn := rt.dynamics
	var up := dyn.orbit.r.normalized()
	dyn.orbit.r = up.mul(Orbit.RE + 0.05)
	dyn.orbit.v = Dynamics._corotation_velocity(dyn.orbit.r).sub(up.mul(8.0))
	dyn.attitude.omega = Vector3(0.1, -0.2, 0.3)
	SimClock.advance(SimClock.FIXED_DT)
	assert_true(dyn.landed)
	_assert_cold()
	# The landed fixture may choose its local alignment before its first step.
	dyn.align_lvlh()
	var fixed := Frames.eci_to_ecef_basis(SimClock.julian_date()) * dyn.attitude.eci_from_body()
	var saved := rt.snapshot()
	# Exercise 600 seconds of actual 50 Hz rotations, including rounding in
	# Godot's single-precision attitude, without running the entire mission.
	for i in 30000:
		dyn._rotate_with_earth(SimClock.FIXED_DT)
	SimClock.get_seconds += 600.0
	_assert_earth_fixed(fixed)
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	_assert_earth_fixed(fixed)
	SimClock.advance(SimClock.FIXED_DT)
	_assert_earth_fixed(fixed)


func _assert_earth_fixed(fixed: Basis) -> void:
	var dyn := rt.dynamics
	var current := Frames.eci_to_ecef_basis(SimClock.julian_date()) * dyn.attitude.eci_from_body()
	for i in 3:
		assert_lt(current[i].angle_to(fixed[i]), 0.000002, "Earth-fixed body axis %d" % i)
	var w := dyn.attitude.eci_from_body() * dyn.attitude.omega
	assert_lt(w.distance_to(Vector3.BACK * Frames.EARTH_ROTATION_RATE), 1e-9)
	assert_lt(Aero.v_rel(dyn.orbit.r, dyn.orbit.v).length(), 1e-9)
