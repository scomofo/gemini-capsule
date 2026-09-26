## SEDR 300 XII Figs. 12-2/12-4 timing and recovery replay regressions.
## These validate the implemented surrogate, not historical opening loads.
extends GutTest


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _runtime(phase: String) -> SimRuntime:
	var rt := SimRuntime.build(self)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	autofree(rt.cabin)
	for system in rt.systems.values():
		autofree(system)
	rt.sequencer.start(phase)
	rt.dynamics.driven = true
	# Publish the orbital fixture before the first mission tick evaluates
	# main_descent's splashdown altitude condition.
	rt.dynamics._publish()
	await get_tree().process_frame
	rt.controls["SquibBatt1"].position_index = 2
	rt.controls["SquibBatt2"].position_index = 2
	rt.controls["SquibBatt3"].position_index = 1
	rt.controls["LandingArm"].position_index = 1
	SimClock.advance(0.04)
	return rt


func _press(rt: SimRuntime, id: String) -> void:
	rt.controls[id].guard_open = true   # lift the hinged cover first
	rt.controls[id].press()
	SimClock.advance(0.04)
	rt.controls[id].release()


func _until(get_s: float) -> void:
	SimClock.advance(maxf(get_s - SimClock.get_seconds, 0.0))


func _state() -> Dictionary:
	var result := {}
	for channel in ["drogue_stage", "pilot_stage", "pilot_attached", "rr_separated", "main_stage", "main_full_open", "cd_s"]:
		result[channel] = Bus.get_value("recovery." + channel)
	return result


func _assert_state(expected: Dictionary, context: String) -> void:
	var actual := _state()
	for key in expected:
		if key == "cd_s":
			assert_almost_eq(float(actual[key]), float(expected[key]), 1e-8, context + ": CdS after JSON round trip")
		else:
			assert_eq(actual[key], expected[key], context + ": " + key)


func test_drogue_holds_reefed_area_until_sixteen_second_cutter_then_opens_continuously() -> void:
	var recovery: Node = add_child_autofree(load("res://src/systems/recovery.gd").new())
	Bus.set_value("mission.event_get.drogue", 100.0)
	SimClock.get_seconds = 99.0
	recovery.tick(0.0)
	assert_eq(Bus.get_value("recovery.drogue_stage"), "stowed")
	assert_eq(float(Bus.get_value("recovery.cd_s")), 0.0)
	for t in [102.0, 115.999, 116.0]:
		SimClock.get_seconds = t
		recovery.tick(0.0)
		assert_almost_eq(float(Bus.get_value("recovery.cd_s")), 0.3, 1e-9, "estimated reefed plateau survives the cutter boundary")
	assert_eq(Bus.get_value("recovery.drogue_stage"), "disreefing")
	SimClock.get_seconds = 117.0
	recovery.tick(0.0)
	assert_between(float(Bus.get_value("recovery.cd_s")), 0.3, 1.6)
	SimClock.get_seconds = 118.0
	recovery.tick(0.0)
	assert_eq(Bus.get_value("recovery.drogue_stage"), "open")
	assert_almost_eq(float(Bus.get_value("recovery.cd_s")), 1.6, 1e-9)


func test_normal_para_separates_pilot_mdf_and_rr_before_main_reefing() -> void:
	var rt := await _runtime("chute_descent")
	SimClock.advance(2.0)
	_press(rt, "Para")
	var t := rt.sequencer.phase_entry_get
	_until(t + 0.06)
	assert_true(Bus.get_value("recovery.drogue"), "normal guillotine delay has not elapsed")
	assert_false(Bus.get_value("mission.event.pilot_chute", false))
	_until(t + 0.10)
	assert_false(Bus.get_value("recovery.drogue"))
	assert_eq(Bus.get_value("recovery.pilot_stage"), "reefed")
	assert_true(Bus.get_value("recovery.pilot_attached"))
	assert_false(Bus.get_value("recovery.main"))
	assert_eq(float(Bus.get_value("recovery.cd_s")), 0.0, "pilot-only force is explicitly unmodelled")
	_until(t + 2.52)
	assert_true(Bus.get_value("mission.event.mdf_ring", false))
	assert_false(Bus.get_value("recovery.rr_separated"), "MDF propagation delay is separate from relay time")
	assert_false(Bus.get_value("recovery.main"))
	_until(t + 2.60)
	assert_true(Bus.get_value("recovery.rr_separated"))
	assert_false(Bus.get_value("recovery.pilot_attached"))
	assert_eq(Bus.get_value("recovery.main_stage"), "reefed")
	assert_almost_eq(float(rt.sequencer.fired["pilot_chute"]) - t, 0.08, 0.021)
	assert_almost_eq(float(rt.sequencer.fired["mdf_ring"]) - t, 2.5, 0.021)
	assert_almost_eq(float(rt.sequencer.fired["sep_rr"]) - t, 2.56, 0.021)
	assert_almost_eq(float(rt.sequencer.fired["main"]) - t, 2.56, 0.021)
	_until(t + 6.12)
	assert_eq(Bus.get_value("recovery.pilot_stage"), "open", "pilot disreefs on the detached R&R section")
	var main_get := float(rt.sequencer.fired["main"])
	_until(main_get + 9.96)
	assert_eq(Bus.get_value("recovery.main_stage"), "reefed")
	assert_almost_eq(float(Bus.get_value("recovery.cd_s")), 40.0, 1e-9)
	_until(main_get + 10.04)
	assert_eq(Bus.get_value("recovery.main_stage"), "disreefing")
	assert_gte(float(Bus.get_value("recovery.cd_s")), 40.0, "cutter action cannot reset drag to zero")
	_until(main_get + 14.04)
	assert_true(Bus.get_value("recovery.main_full_open"))
	assert_almost_eq(float(Bus.get_value("recovery.cd_s")), 386.0, 1e-9)
	assert_false(Bus.get_value("recovery.landing_att"), "full opening does not operate LDG ATT")
	_press(rt, "LandingAtt")
	assert_true(Bus.get_value("recovery.landing_att"))
	assert_almost_eq(float(Bus.get_value("recovery.hang_deg")), 35.0, 1e-9)


func test_emergency_uses_its_own_pilot_clock_and_mechanical_stages_survive_power_loss() -> void:
	var rt := await _runtime("reentry")
	_press(rt, "EmergDrogue")
	var t := rt.sequencer.phase_entry_get
	_until(t + 0.48)
	assert_eq(Bus.get_value("recovery.pilot_stage"), "stowed")
	_until(t + 0.54)
	assert_true(Bus.get_value("recovery.pilot_attached"))
	assert_eq(Bus.get_value("recovery.pilot_stage"), "reefed")
	_until(t + 2.62)
	assert_true(Bus.get_value("recovery.rr_separated"))
	assert_false(Bus.get_value("recovery.pilot_attached"))
	for id in ["SquibBatt1", "SquibBatt2", "SquibBatt3", "LandingArm"]:
		rt.controls[id].position_index = 0
	_until(float(rt.sequencer.fired["pilot_chute"]) + 5.96)
	assert_eq(Bus.get_value("recovery.pilot_stage"), "reefed")
	_until(float(rt.sequencer.fired["pilot_chute"]) + 6.04)
	assert_eq(Bus.get_value("recovery.pilot_stage"), "open")
	_until(float(rt.sequencer.fired["main"]) + 14.04)
	assert_true(Bus.get_value("recovery.main_full_open"), "lanyard cutters do not require continuing electrical power")
	assert_false(Bus.get_value("mission.event.drogue", false))
	assert_false(Bus.get_value("recovery.drogue"))


func test_restore_reconstructs_pending_extraction_and_each_reefing_stage_without_future_leaks() -> void:
	var rt := await _runtime("chute_descent")
	_press(rt, "Para")
	var start: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	var t := rt.sequencer.phase_entry_get
	for offset in [0.04, 0.2, 2.52, 3.0, 12.5, 13.5, 17.0]:
		assert_true(rt.restore(start), rt.last_checkpoint_error)
		_until(t + offset)
		var expected := _state()
		var checkpoint: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
		SimClock.advance(1.0)
		var next := _state()
		SimClock.advance(20.0)
		assert_true(rt.restore(checkpoint), rt.last_checkpoint_error)
		_assert_state(expected, "GET-derived canopy state restored at offset %.2f" % offset)
		SimClock.advance(1.0)
		_assert_state(next, "deployment clocks resume at offset %.2f" % offset)


func test_pausing_and_acceleration_preserve_deployment_elapsed_time() -> void:
	var rt := await _runtime("main_descent")
	SimClock.advance(5.0)
	var checkpoint: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	var before := _state()
	SimClock.paused = true
	SimClock.frame(30.0)
	assert_eq(_state(), before)
	SimClock.paused = false
	SimClock.frame(12.0)
	var at_normal_rate := _state()
	assert_true(rt.restore(checkpoint), rt.last_checkpoint_error)
	SimClock.rate = 1000.0
	SimClock.frame(0.012)
	_assert_state(at_normal_rate, "accelerated deployment agrees")
	assert_true(Bus.get_value("recovery.main_full_open"))


func test_mid_reefing_checkpoint_replays_free_descent_through_full_opening() -> void:
	var rt := await _runtime("main_descent")
	var radial := rt.dynamics.orbit.r.normalized()
	rt.dynamics.orbit.r = radial.mul(Orbit.RE + 3000.0)
	rt.dynamics.orbit.v = Dynamics._corotation_velocity(rt.dynamics.orbit.r).sub(radial.mul(60.0))
	rt.dynamics.driven = false
	rt.dynamics._publish()
	SimClock.advance(6.0)
	assert_eq(Bus.get_value("recovery.main_stage"), "reefed")
	var checkpoint: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	SimClock.advance(15.0)
	var r := rt.dynamics.orbit.r.mul(1.0)
	var v := rt.dynamics.orbit.v.mul(1.0)
	assert_true(Bus.get_value("recovery.main_full_open"))
	assert_true(rt.restore(checkpoint), rt.last_checkpoint_error)
	SimClock.advance(15.0)
	assert_lt(rt.dynamics.orbit.r.sub(r).length(), 0.001, "resumed descent position agrees within 1 mm")
	assert_lt(rt.dynamics.orbit.v.sub(v).length(), 0.00001, "resumed descent velocity agrees within 10 um/s")
	assert_true(Bus.get_value("recovery.main_full_open"))
	assert_false(rt.dynamics.landed)


func test_previous_mission_version_is_rejected_without_mutating_live_recovery() -> void:
	var rt := await _runtime("main_descent")
	SimClock.advance(6.0)
	var before := _state()
	var clock_before := SimClock.get_seconds
	var obsolete := rt.snapshot()
	obsolete["mission_data_version"] = 7
	assert_false(rt.restore(obsolete))
	assert_true(rt.last_checkpoint_error.contains("incompatible with version 8"))
	assert_eq(SimClock.get_seconds, clock_before)
	assert_eq(_state(), before)
