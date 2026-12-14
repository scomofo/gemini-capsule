## Powered guidance and instrument samples must not leak perfect Dynamics truth.
extends GutTest

const FDAI := preload("res://scenes/instruments/fdai.tscn")
const FLAG := preload("res://scenes/instruments/flag_indicator.tscn")
var rt: SimRuntime

func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = _build()
	rt.sequencer.start("orbit_coast")
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.platform.mode", 2)
	Bus.set_value("ctl.ctlpwr.oams", 1)
	Bus.set_value("ctl.ace.mode", 6)
	_sample(25.0)

func _build() -> SimRuntime:
	var result := SimRuntime.build(self, "", false)
	autofree(result.dynamics)
	autofree(result.sequencer)
	for system in result.systems.values() + result.displays.values():
		autofree(system)
	return result

func _sample(pitch: float) -> void:
	Bus.set_value("guid.att.lvlh", Quaternion(Vector3.UP, deg_to_rad(pitch)))
	rt.systems.electrical.tick(0.0)
	rt.systems.guidance.tick(0.02)
	rt.systems.ace.tick(0.02)

func _total_duty() -> float:
	var total := 0.0
	for value in rt.systems.ace.last_duty_by_id.values():
		total += float(value)
	return total

func _assert_held(expected: Quaternion) -> void:
	var actual: Quaternion = Bus.get_value("guid.indicator.attitude")
	assert_almost_eq(absf(actual.dot(expected)), 1.0, 1e-6)

func test_platform_switch_loss_holds_display_and_stops_steering() -> void:
	assert_gt(_total_duty(), 0.0, "powered platform corrects the attitude error")
	var held: Quaternion = Bus.get_value("guid.indicator.attitude")
	Bus.set_value("ctl.platform.mode", 0)
	_sample(70.0)
	assert_false(Bus.get_value("guid.platform.valid"))
	assert_false(Bus.get_value("guid.indicator.valid"))
	assert_null(Bus.get_value("guid.platform.target"))
	assert_null(Bus.get_value("guid.att_error_deg"))
	assert_false(Bus.get_value("guid.retro_att_ok"))
	assert_false(Bus.get_value("ace.active"))
	assert_false(Bus.get_value("ace.autonomous"))
	assert_eq(_total_duty(), 0.0)
	_assert_held(held)
	Bus.set_value("ctl.platform.mode", 2)
	_sample(70.0)
	assert_true(Bus.get_value("guid.indicator.valid"))
	assert_true(Bus.get_value("ace.active"))
	assert_gt(_total_duty(), 0.0)
	_assert_held(Quaternion(Vector3.UP, deg_to_rad(70.0)))

func test_att_ind_breaker_freezes_ball_and_shows_flag_without_disabling_platform() -> void:
	var fdai := FDAI.instantiate()
	add_child_autofree(fdai)
	var flag := FLAG.instantiate()
	flag.channel = "guid.indicator.valid"
	flag.inverted = true
	add_child_autofree(flag)
	var ball: MeshInstance3D = fdai.get_node("Ball")
	var basis := ball.global_basis
	assert_false(flag.shown)
	Bus.set_value("ctl.att_ind.cmd", 0)
	_sample(80.0)
	assert_true(flag.shown)
	assert_true(ball.global_basis.is_equal_approx(basis))
	assert_true(Bus.get_value("guid.platform.valid"))
	assert_true(Bus.get_value("ace.active"))
	assert_gt(_total_duty(), 0.0)
	Bus.set_value("ctl.att_ind.cmd", 1)
	_sample(80.0)
	assert_false(flag.shown)
	assert_false(ball.global_basis.is_equal_approx(basis))

func test_ac_power_and_main_bus_loss_invalidate_reference() -> void:
	for channel in ["ctl.elec.ac_power", "ctl.elec.main_batt_1"]:
		Bus.set_value(channel, 0)
		_sample(40.0)
		assert_false(Bus.get_value("guid.platform.valid"), channel)
		assert_false(Bus.get_value("ace.active"), channel)
		assert_eq(_total_duty(), 0.0, channel)
		Bus.set_value(channel, 1)
		_sample(40.0)
		assert_true(Bus.get_value("guid.platform.valid"), channel)

func test_manual_modes_remain_available_without_platform() -> void:
	Bus.set_value("ctl.platform.mode", 0)
	Bus.set_value("ctl.hand_controller.pitch", 0.5)
	Bus.set_value("seq.rcs_activated", true)
	for mode in [0, 1, 2, 3]:
		Bus.set_value("ctl.ace.mode", mode)
		_sample(50.0)
		assert_true(Bus.get_value("ace.active"), str(mode))
		assert_gt(_total_duty(), 0.0, str(mode))
	Bus.set_value("ctl.ace.mode", 4)
	_sample(50.0)
	assert_false(Bus.get_value("ace.active"), "automatic bank control also needs attitude reference")
	assert_eq(_total_duty(), 0.0)

func test_power_loss_discards_pending_valve_commands_on_tick_and_restore() -> void:
	# Exercise a pulse longer than one step, including a checkpoint between steps.
	rt.systems.ace._pulse_timer["oams_5"] = 0.1
	Bus.set_value("ctl.platform.mode", 0)
	rt.systems.electrical.tick(0.0)
	var saved := rt.snapshot()
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_eq(_total_duty(), 0.0, "restore cannot republish a powered-off command")
	rt.systems.ace._pulse_timer["oams_5"] = 0.1
	rt.systems.ace.tick(0.02)
	assert_eq(_total_duty(), 0.0, "power loss cancels even a pending minimum impulse")

func test_held_sample_round_trips_into_existing_and_fresh_runtime() -> void:
	var held: Quaternion = Bus.get_value("guid.indicator.attitude")
	Bus.set_value("ctl.att_ind.cmd", 0)
	_sample(60.0)
	var saved: Dictionary = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	Bus.set_value("ctl.att_ind.cmd", 1)
	_sample(100.0)
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	_assert_held(held)
	assert_false(Bus.get_value("guid.indicator.valid"))
	Bus.reset()
	SimClock.reset()
	rt = _build()
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	_assert_held(held)
	_sample(120.0)
	_assert_held(held)
	Bus.set_value("ctl.att_ind.cmd", 1)
	_sample(120.0)
	_assert_held(Quaternion(Vector3.UP, deg_to_rad(120.0)))

func test_publication_preserves_sample_and_legacy_save_gets_deterministic_seed() -> void:
	var held: Quaternion = Bus.get_value("guid.indicator.attitude")
	Bus.set_value("guid.att.lvlh", Quaternion.IDENTITY)
	rt.systems.guidance.publish_state()
	_assert_held(held)
	var saved := rt.snapshot()
	saved.systems.guidance.erase("indicated_attitude")
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	_assert_held(Bus.get_value("guid.att.lvlh"))

func test_missing_reference_clears_achieved_indication() -> void:
	Bus.set_value("guid.att.lvlh", rt.systems.guidance.retro_attitude())
	rt.systems.guidance.tick(0.02)
	assert_true(Bus.get_value("guid.retro_att_ok"))
	Bus.set_value("guid.att.lvlh", null)
	rt.systems.guidance.tick(0.02)
	rt.systems.ace.tick(0.02)
	assert_false(Bus.get_value("guid.retro_att_ok"))
	assert_false(Bus.get_value("guid.indicator.valid"))
	assert_eq(_total_duty(), 0.0)

func test_invalid_held_samples_rejected_before_mutation() -> void:
	var baseline := rt.snapshot()
	for bad in [[0, 0, 0], [0, 0, 0, 0], [0, 0, "bad", 1], [INF, 0, 0, 1]]:
		var invalid := baseline.duplicate(true)
		invalid.systems.guidance.indicated_attitude = bad
		assert_false(rt.restore(invalid), str(bad))
		assert_eq(rt.snapshot(), baseline, "rejection is atomic")

func test_installed_controls_and_sparse_restore_match_held_instrument() -> void:
	# Remove headless fixture before constructing the installed cockpit.
	for system in rt.systems.values() + rt.displays.values():
		remove_child(system)
	remove_child(rt.dynamics)
	remove_child(rt.sequencer)
	Bus.reset()
	SimClock.reset()
	rt = SimRuntime.build(self, "", true)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	autofree(rt.cabin)
	for system in rt.systems.values() + rt.displays.values():
		autofree(system)
	rt.sequencer.start("orbit_coast")
	rt.controls.MainBatt1.set_position_index(2)
	rt.controls.PlatformMode.set_position_index(2)
	_sample(35.0)
	var flag := rt.cabin.find_child("FdaiOffFlag", true, false)
	var fdai := rt.cabin.find_child("FDAI", true, false)
	assert_eq(fdai.channel, "guid.indicator.attitude")
	assert_false(flag.shown)
	rt.controls.AttIndCmd.set_position_index(1)
	_sample(70.0)
	assert_true(flag.shown)
	var held: Quaternion = Bus.get_value("guid.indicator.attitude")
	rt.controls.AcPower.set_position_index(1)
	var saved := rt.snapshot()
	saved.erase("controls")
	rt.controls.PlatformMode.set_position_index(0)
	rt.controls.AcPower.set_position_index(2)
	rt.controls.AttIndCmd.set_position_index(2)
	_sample(100.0)
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_eq(rt.controls.PlatformMode.position_index, 2, "SEF from the bus")
	assert_eq(rt.controls.AcPower.position_index, 1, "AC POWER OFF restored from the bus")
	assert_eq(rt.controls.AttIndCmd.position_index, 1, "OFF restored from the bus")
	assert_true(flag.shown)
	_assert_held(held)


func test_installed_balls_agree_relative_to_their_indices() -> void:
	var carrier := Node3D.new()
	carrier.rotation_degrees = Vector3(3, 19, -7)
	add_child_autofree(carrier)
	var cases: Array[Node3D] = []
	for panel in CabinDatum.new().panels:
		if panel.name in ["LeftInstrumentPanel", "RightInstrumentPanel"]:
			var instrument: Node3D = FDAI.instantiate()
			instrument.transform = CabinDatum.panel_transform(panel)
			carrier.add_child(instrument)
			cases.append(instrument)
	assert_eq(cases.size(), 2)
	for q in [Quaternion.IDENTITY, Quaternion(Vector3.UP, deg_to_rad(25)),
			Quaternion(Vector3.UP, deg_to_rad(-25)), Quaternion(Vector3.RIGHT, deg_to_rad(15)),
			Quaternion(Vector3.RIGHT, deg_to_rad(-15)), Quaternion(Vector3.BACK, deg_to_rad(20))]:
		Bus.set_value("guid.indicator.attitude", q)
		var axes := Frames.BODY_TO_GODOT
		var expected := axes * Basis(q).inverse() * axes.inverse()
		for instrument in cases:
			var ball: Node3D = instrument.get_node("Ball")
			var relative := instrument.global_basis.inverse() * ball.global_basis
			assert_true(relative.is_equal_approx(expected), str(q))
			assert_true(instrument.get_node("Aircraft").basis.is_equal_approx(Basis.IDENTITY))


func test_attitude_scale_lighting_has_its_own_circuit() -> void:
	var fdai: Node3D = add_child_autofree(FDAI.instantiate())
	var material: ShaderMaterial = fdai.get_node("Ball").material_override
	for powered in [true, false, true]:
		Bus.set_value("elec.load.att_ind_light.powered", powered)
		assert_eq(material.get_shader_parameter("scale_lit"), powered)
