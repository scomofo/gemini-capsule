extends GutTest

var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = _build()
	rt.sequencer.start("orbit_coast")
	rt.dynamics.orbit.use_j2 = false
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.comp.on", 1)
	Bus.set_value("ctl.platform.mode", 2)
	Bus.set_value("ctl.comp.mode", 1)
	SimClock.advance(0.02)


func _build(with_cabin: bool = false) -> SimRuntime:
	var runtime := SimRuntime.build(self, "", with_cabin)
	for node: Node in [runtime.dynamics, runtime.sequencer] + runtime.systems.values():
		autofree(node)
	if runtime.cabin:
		autofree(runtime.cabin)
	return runtime


func _start() -> void:
	Bus.set_value("ctl.comp.start", true)
	SimClock.advance(0.02)
	Bus.set_value("ctl.comp.start", false)
	SimClock.advance(0.02)


func _output() -> Dictionary:
	var out := {}
	for suffix in ["status", "output_valid", "sample_get_s", "dv_perigee_mps", "dv_apogee_mps", "perigee_alt_m", "apogee_alt_m"]:
		out[suffix] = Bus.get_value("guid.comp." + suffix)
	return out


func test_powered_start_runs_subprogram_without_claiming_complete_ascent() -> void:
	assert_eq(Bus.get_value("guid.comp.status"), "WAIT_START")
	_start()
	assert_eq(Bus.get_value("guid.comp.program"), "ORBIT_ADJUST")
	assert_eq(Bus.get_value("guid.comp.historical_program"), "MF-3 Mod II / 6444909 C")
	assert_eq(Bus.get_value("guid.comp.historical_status"), "PROGRAM_SOURCE_UNAVAILABLE")
	assert_eq(Bus.get_value("guid.comp.execution"), "FUNCTIONAL_RECONSTRUCTION")
	assert_eq(Bus.get_value("guid.comp.status"), "VALID")
	assert_true(Bus.get_value("guid.comp.output_valid"))
	assert_false(Bus.get_value("guid.comp.mode_implemented"), "launch steering remains unimplemented")
	assert_true(Bus.get_value("guid.comp.requires_fine_step"))
	assert_almost_eq(float(Bus.get_value("guid.comp.dv_perigee_mps")), 0.0, 0.002)
	for id in rt.dynamics.level:
		assert_eq(float(rt.dynamics.level[id]), 0.0, "computer does not thrust: " + id)
	var layout := CockpitLayout.load_default()
	for channel in Bus.channels():
		assert_true(layout.channel_known(channel), channel)


func test_live_seco_delay_and_half_second_sample_hold() -> void:
	rt.sequencer.start("insertion")
	_start()
	assert_eq(Bus.get_value("guid.comp.status"), "THRUST_DECAY")
	assert_null(Bus.get_value("guid.comp.dv_perigee_mps"))
	SimClock.advance(19.94)
	assert_eq(Bus.get_value("guid.comp.status"), "THRUST_DECAY")
	SimClock.advance(0.02)
	assert_true(Bus.get_value("guid.comp.output_valid"))
	var first := _output()
	# An ideal instantaneous tangential perturbation is a test input. The
	# sample must stay held until its next computation boundary.
	rt.dynamics.orbit.v = rt.dynamics.orbit.v.mul(0.9999)
	SimClock.advance(0.48)
	assert_eq(_output(), first)
	SimClock.advance(0.02)
	assert_almost_eq(float(Bus.get_value("guid.comp.sample_get_s")) - float(first.sample_get_s), 0.5, 1e-8)
	assert_gt(float(Bus.get_value("guid.comp.dv_perigee_mps")), float(first.dv_perigee_mps) + 0.1)


func test_platform_loss_blanks_and_reacquires_but_computer_loss_needs_start() -> void:
	_start()
	Bus.set_value("ctl.elec.cb.platform", false)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("guid.comp.status"), "PLATFORM_UNAVAILABLE")
	assert_null(Bus.get_value("guid.comp.dv_perigee_mps"))
	Bus.set_value("ctl.elec.cb.platform", true)
	SimClock.advance(0.02)
	assert_true(Bus.get_value("guid.comp.output_valid"))
	Bus.set_value("ctl.elec.cb.computer", false)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("guid.comp.status"), "POWER_OFF")
	assert_false(Bus.get_value("guid.comp.output_valid"))
	Bus.set_value("ctl.elec.cb.computer", true)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("guid.comp.status"), "WAIT_START")
	_start()
	assert_true(Bus.get_value("guid.comp.output_valid"))


func test_other_modes_and_later_phases_cannot_reuse_orbit_adjust_output() -> void:
	_start()
	for mode in [0, 2, 3, 4]:
		Bus.set_value("ctl.comp.mode", mode)
		SimClock.advance(0.02)
		assert_false(Bus.get_value("guid.comp.output_valid"))
		assert_null(Bus.get_value("guid.comp.dv_perigee_mps"))
		assert_false(Bus.get_value("guid.comp.mode_implemented"))
		if mode in [2, 3]:
			assert_eq(Bus.get_value("guid.comp.status"), "NOT_FLOWN_ON_SC4")
			assert_eq(Bus.get_value("guid.comp.historical_status"), "NOT_FLOWN_ON_SC4")
	Bus.set_value("ctl.comp.mode", 1)
	SimClock.advance(0.02)
	assert_true(Bus.get_value("guid.comp.output_valid"))
	rt.sequencer._enter("retro_prep")
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("guid.comp.status"), "OUTSIDE_INSERTION")
	assert_false(Bus.get_value("guid.comp.output_valid"))


func test_sample_and_pending_start_replay_in_fresh_runtime() -> void:
	Bus.set_value("ctl.comp.start", true)
	var pending: Dictionary = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	assert_true(rt.restore(pending), rt.last_checkpoint_error)
	assert_false(Bus.get_value("guid.comp.running"))
	assert_null(Bus.get_value("guid.comp.sample_get_s"))
	SimClock.advance(0.22)
	var saved: Dictionary = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	var held := _output()
	SimClock.advance(0.8)
	var expected := _output()
	var expected_r: Vec3d = rt.dynamics.orbit.r
	Bus.reset()
	SimClock.reset()
	var fresh := _build()
	assert_true(fresh.restore(saved), fresh.last_checkpoint_error)
	assert_eq(fresh.systems.guidance.snapshot().comp_sample, saved.systems.guidance.comp_sample, "restore publishes serialized sample without recomputing")
	_assert_replayed_output(_output(), held)
	SimClock.advance(0.8)
	_assert_replayed_output(_output(), expected)
	assert_lt(fresh.dynamics.orbit.r.distance_to(expected_r), 1e-6)
	assert_true(fresh.restore(pending), fresh.last_checkpoint_error)
	assert_false(Bus.get_value("guid.comp.running"))
	SimClock.advance(0.02)
	assert_true(Bus.get_value("guid.comp.output_valid"))


func _assert_replayed_output(actual: Dictionary, expected: Dictionary) -> void:
	# JSON decimal encoding is not bit-preserving. Millimetre apsis and
	# micrometre/second burn tolerances are far below the 1 ft/s readout.
	for key in expected:
		if expected[key] is float:
			var tolerance := 1e-3 if key.ends_with("alt_m") else (1e-9 if key == "sample_get_s" else 1e-6)
			assert_almost_eq(float(actual[key]), float(expected[key]), tolerance, key)
		else:
			assert_eq(actual[key], expected[key], key)


func test_pause_and_acceleration_preserve_sampling_and_do_not_coast_over_it() -> void:
	_start()
	var saved := rt.snapshot()
	SimClock.advance(3.0)
	var expected := _output()
	var expected_r: Vec3d = rt.dynamics.orbit.r
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	SimClock.paused = true
	var held := _output()
	SimClock.frame(10.0)
	assert_eq(_output(), held)
	SimClock.paused = false
	SimClock.rate = 1000.0
	assert_eq(SimClock.step_dt(), SimClock.FIXED_DT)
	SimClock.frame(0.003)
	assert_eq(_output(), expected)
	assert_lt(rt.dynamics.orbit.r.distance_to(expected_r), 1e-6)


func test_malformed_computer_checkpoint_is_rejected_before_mutation() -> void:
	_start()
	var saved := rt.snapshot()
	for change in [
		{"comp_mode_previous": 5}, {"comp_sample_get": INF},
		{"comp_sample_get": SimClock.get_seconds + 1.0},
		{"comp_sample": {"status": "VALID"}},
		{"comp_sample": {"status": "UNKNOWN"}},
		{"comp_sample_get": -1.0},
	]:
		var bad := saved.duplicate(true)
		bad.systems.guidance.merge(change, true)
		assert_false(rt.restore(bad))
		assert_eq(rt.snapshot(), saved, "failed restore changes no owners")
	var legacy := saved.duplicate(true)
	for key in ["comp_mode_previous", "comp_sample", "comp_sample_get"]:
		legacy.systems.guidance.erase(key)
	assert_true(rt.restore(legacy), rt.last_checkpoint_error)
	assert_false(Bus.get_value("guid.comp.output_valid"), "legacy save has no sampled answer")
	SimClock.advance(0.02)
	assert_true(Bus.get_value("guid.comp.output_valid"))


func test_scene_runtime_uses_its_mission_target() -> void:
	# Main constructs from scene-owned nodes, whereas headless uses build().
	rt.mission.data.insertion.apogee_km = 300.0
	SimRuntime.from_nodes(rt.mission, rt.dynamics, rt.sequencer, rt.systems)
	_start()
	assert_gt(float(Bus.get_value("guid.comp.dv_perigee_mps")), 5.0)


func test_unresearched_variant_does_not_inherit_sc4_program_identity() -> void:
	rt.mission.data.spacecraft = 8
	SimRuntime.from_nodes(rt.mission, rt.dynamics, rt.sequencer, rt.systems)
	Bus.set_value("ctl.comp.mode", 2)
	_start()
	assert_eq(Bus.get_value("guid.comp.historical_program"), "UNKNOWN")
	assert_eq(Bus.get_value("guid.comp.historical_status"), "VARIANT_UNRESEARCHED")
	assert_eq(Bus.get_value("guid.comp.status"), "MODE_UNIMPLEMENTED")
	assert_eq(Bus.get_value("guid.comp.execution"), "NONE")
	assert_false(Bus.get_value("guid.comp.output_valid"))


func test_installed_controls_displays_and_guided_procedure() -> void:
	Bus.reset()
	SimClock.reset()
	var cockpit := _build(true)
	cockpit.sequencer.start("orbit_coast")
	var proc := ProcedureRunner.load_json("res://assets/data/missions/gemini_4/procedures/computer_orbit_adjust.json")
	var runner := ProcedureRunner.new(cockpit)
	assert_true(runner.run(proc), "\n".join(runner.failures))
	# The solution reaches the crew as the IVI's FWD/AFT counter (the flown
	# loading is estimated: tangential burn at perigee, SEF attitude).
	var panel: Node = cockpit.cabin.panel_node("LeftInstrumentPanel")
	var ivi: Node = panel.get_node("Ivi")
	var loaded := Units.convert(float(Bus.get_value("guid.comp.dv_perigee_mps")), "mps_to_fps")
	assert_almost_eq(float(Bus.get_value("guid.ivi.fwd_fps")), loaded, 0.5)
	assert_eq(ivi.counter_text("fwd"), "%03d" % int(roundf(absf(loaded))))
	cockpit.controls.CbComputer.set_closed(false)
	SimClock.advance(0.02)
	assert_almost_eq(float(Bus.get_value("guid.ivi.fwd_fps")), loaded, 0.5,
		"the loaded counter stays on the main-bus IVI after the computer loses power")
