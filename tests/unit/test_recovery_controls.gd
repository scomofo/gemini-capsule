## Accepted recovery commands must alter the carrying parachute state, not
## merely log a mission event. Flight trajectory coverage lives in test_reentry.
extends GutTest


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _runtime(phase: String) -> SimRuntime:
	var runtime := SimRuntime.build(self)
	autofree(runtime.dynamics)
	autofree(runtime.sequencer)
	autofree(runtime.cabin)
	for system in runtime.systems.values():
		autofree(system)
	runtime.sequencer.start(phase)
	runtime.dynamics.driven = true
	await get_tree().process_frame
	return runtime


func _power_landing(runtime: SimRuntime) -> void:
	runtime.controls["SquibBatt1"].position_index = 2
	runtime.controls["SquibBatt2"].position_index = 2
	runtime.controls["SquibBatt3"].position_index = 1
	runtime.controls["LandingArm"].position_index = 1


func _under_main() -> SimRuntime:
	var runtime := await _runtime("main_descent")
	# Seed accepted prior events instead of replaying an orbital entry in a
	# control regression. Hold translation until the landed fixture is set.
	for event in ["drogue", "main", "landing_att"]:
		runtime.sequencer.inject_event(event)
	_power_landing(runtime)
	SimClock.advance(4.1)
	return runtime


func _land(runtime: SimRuntime) -> void:
	runtime.dynamics.orbit.r = runtime.dynamics.orbit.r.normalized().mul(Orbit.RE)
	runtime.dynamics.orbit.v = Dynamics._corotation_velocity(runtime.dynamics.orbit.r)
	runtime.dynamics.driven = false
	runtime.dynamics.landed = true
	runtime.dynamics._publish()
	SimClock.advance(0.04)


func _press(runtime: SimRuntime, id: String = "ParaJett") -> void:
	runtime.controls[id].guard_open = true   # lift the hinged cover first
	runtime.controls[id].press()
	SimClock.advance(0.06)
	runtime.controls[id].release()
	SimClock.advance(0.02)


func _assert_attached() -> void:
	assert_true(Bus.get_value("recovery.main"))
	assert_gt(float(Bus.get_value("recovery.cd_s")), 0.0)
	assert_true(Bus.get_value("recovery.landing_att"))
	assert_not_null(Bus.get_value("recovery.hang_deg"))


func _assert_released() -> void:
	assert_eq(float(Bus.get_value("recovery.cd_s")), 0.0, "released canopy contributes no drag")
	assert_false(Bus.get_value("recovery.main"))
	assert_false(Bus.get_value("recovery.drogue"), "older drogue history cannot reattach a canopy")
	assert_false(Bus.get_value("recovery.landing_att"))
	assert_null(Bus.get_value("recovery.hang_deg"), "released bridles no longer constrain attitude")


func test_installed_para_jett_releases_canopy_and_bridles_without_undoing_splashdown() -> void:
	var runtime := await _under_main()
	_land(runtime)
	_assert_attached()
	var splashdown := float(Bus.get_value("recovery.splashdown_get_s"))
	assert_gte(splashdown, 0.0)
	_press(runtime)
	assert_true(Bus.get_value("mission.event.para_jett", false), "real button reaches the accepted mission event")
	_assert_released()
	assert_true(runtime.dynamics.landed)
	assert_true(Bus.get_value("dyn.landed"))
	assert_eq(Bus.get_value("mission.phase"), "splashdown")
	assert_almost_eq(float(Bus.get_value("recovery.splashdown_get_s")), splashdown, 1e-9)
	for event in ["drogue", "main", "landing_att", "splashdown"]:
		assert_true(Bus.get_value("mission.event." + event, false), "release preserves historical event " + event)
	var released_at := float(Bus.get_value("mission.event_get.para_jett"))
	_press(runtime)
	assert_eq(float(Bus.get_value("mission.event_get.para_jett")), released_at, "repeat presses cannot refire the one-shot")
	_assert_released()


func test_airborne_press_is_rejected_and_held_button_does_not_fire_on_landing() -> void:
	var runtime := await _under_main()
	runtime.controls["ParaJett"].guard_open = true
	runtime.controls["ParaJett"].press()
	SimClock.advance(0.06)
	assert_false(Bus.get_value("seq.cmd.para_jett", false))
	assert_false(Bus.get_value("mission.event.para_jett", false))
	_assert_attached()
	_land(runtime)
	assert_false(Bus.get_value("mission.event.para_jett", false), "touchdown must not replay a rejected held press")
	_assert_attached()
	runtime.controls["ParaJett"].release()
	SimClock.advance(0.02)
	_press(runtime)
	assert_true(Bus.get_value("mission.event.para_jett", false))
	_assert_released()


func test_landing_arm_and_squib_supply_gate_the_release() -> void:
	var runtime := await _under_main()
	_land(runtime)
	runtime.controls["LandingArm"].position_index = 0
	_press(runtime)
	assert_false(Bus.get_value("mission.event.para_jett", false), "disarmed command is rejected")
	_assert_attached()
	runtime.controls["LandingArm"].position_index = 1
	for id in ["SquibBatt1", "SquibBatt2", "SquibBatt3"]:
		runtime.controls[id].position_index = 0
	_press(runtime)
	assert_false(Bus.get_value("mission.event.para_jett", false), "unpowered command is rejected")
	_assert_attached()
	runtime.controls["SquibBatt3"].position_index = 1
	_press(runtime)
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_false(Bus.get_value("mission.event.para_jett", false), "common-control power alone cannot fire the release squibs")
	_assert_attached()
	runtime.controls["SquibBatt1"].position_index = 2
	_press(runtime)
	assert_true(Bus.get_value("mission.event.para_jett", false))
	_assert_released()


func test_release_survives_power_loss_and_checkpoint_round_trip() -> void:
	var runtime := await _under_main()
	_land(runtime)
	var before: Variant = SimRuntime.from_json(SimRuntime.to_json(runtime.snapshot()))
	_press(runtime)
	var splashdown := float(Bus.get_value("recovery.splashdown_get_s"))
	for id in ["SquibBatt1", "SquibBatt2", "SquibBatt3"]:
		runtime.controls[id].position_index = 0
	runtime.controls["LandingArm"].position_index = 0
	SimClock.advance(0.06)
	_assert_released()
	var released: Variant = SimRuntime.from_json(SimRuntime.to_json(runtime.snapshot()))
	assert_true(runtime.restore(before), runtime.last_checkpoint_error)
	_assert_attached()
	assert_true(runtime.restore(released), runtime.last_checkpoint_error)
	_assert_released()
	assert_true(runtime.dynamics.landed)
	assert_almost_eq(float(Bus.get_value("recovery.splashdown_get_s")), splashdown, 1e-9)
	SimClock.advance(0.1)
	_assert_released()
	assert_true(runtime.dynamics.landed)
	assert_almost_eq(float(Bus.get_value("recovery.splashdown_get_s")), splashdown, 1e-9)


func test_checkpoint_between_acceptance_and_mission_event_keeps_release() -> void:
	var runtime := await _under_main()
	_land(runtime)
	runtime.controls["ParaJett"].guard_open = true
	runtime.controls["ParaJett"].press()
	runtime.systems["sequence_control"].tick(0.0)
	assert_true(Bus.get_value("seq.cmd.para_jett", false))
	assert_false(Bus.get_value("mission.event.para_jett", false), "mission has not consumed the accepted command yet")
	var accepted: Variant = SimRuntime.from_json(SimRuntime.to_json(runtime.snapshot()))
	runtime.controls["ParaJett"].release()
	assert_true(runtime.restore(accepted), runtime.last_checkpoint_error)
	SimClock.advance(0.04)
	assert_true(Bus.get_value("mission.event.para_jett", false))
	_assert_released()
	assert_true(runtime.dynamics.landed)


func _check_emergency_route(phase: String) -> void:
	var runtime := await _runtime(phase)
	_power_landing(runtime)
	SimClock.advance(2.1)
	var was_on_drogue := phase == "chute_descent"
	assert_eq(bool(Bus.get_value("recovery.drogue")), was_on_drogue)
	var fuel := runtime.dynamics.propellant.duplicate()
	_press(runtime, "EmergDrogue")
	assert_eq(Bus.get_value("mission.phase"), "emergency_main_descent")
	assert_true(Bus.get_value("mission.event.emergency_drogue", false))
	assert_false(Bus.get_value("seq.cmd.para", false), "emergency route does not invent a normal PARA press")
	assert_eq(bool(Bus.get_value("mission.event.drogue", false)), was_on_drogue,
		"bypass preserves prior events without claiming the normal drogue fired")
	var initiated := float(Bus.get_value("mission.event_get.emergency_drogue"))
	assert_almost_eq(runtime.sequencer.next_scheduled_get(), initiated + 0.5, 1e-9,
		"pilot mortar delay remains visible to the simulation scheduler")
	assert_eq(float(Bus.get_value("recovery.cd_s")), 0.0, "cut drogue no longer carries during the pilot-only gap")
	assert_false(Bus.get_value("mission.event.pilot_chute", false))
	SimClock.advance(initiated + 0.6 - SimClock.get_seconds)
	assert_true(Bus.get_value("mission.event.pilot_chute", false))
	assert_false(Bus.get_value("mission.event.main", false))
	assert_false(Bus.get_value("recovery.drogue"))
	assert_false(Bus.get_value("recovery.main"))
	assert_eq(float(Bus.get_value("recovery.cd_s")), 0.0, "separate pilot receives no invented drogue coefficient")
	assert_eq(runtime.dynamics.propellant, fuel, "pyrotechnic recovery actions do not consume thruster propellant")
	assert_almost_eq(runtime.sequencer.next_scheduled_get(), initiated + 2.5, 1e-9)
	SimClock.advance(initiated + 2.6 - SimClock.get_seconds)
	assert_true(Bus.get_value("mission.event.main", false))
	assert_true(Bus.get_value("recovery.main"))
	assert_gt(float(Bus.get_value("recovery.cd_s")), 0.0, "existing main inflation model now supplies drag")
	assert_false(Bus.get_value("recovery.drogue"))
	var main_at := float(Bus.get_value("mission.event_get.main"))
	_press(runtime, "EmergDrogue")
	assert_eq(float(Bus.get_value("mission.event_get.emergency_drogue")), initiated)
	assert_eq(float(Bus.get_value("mission.event_get.main")), main_at, "repeat emergency press cannot restart deployment")
	_press(runtime, "LandingAtt")
	assert_true(Bus.get_value("recovery.landing_att"), "emergency path retains the separate LDG ATT action")
	_land(runtime)
	assert_eq(Bus.get_value("mission.phase"), "splashdown")
	_press(runtime)
	_assert_released()
	assert_true(runtime.dynamics.landed)


func test_installed_emergency_button_bypasses_failed_normal_drogue() -> void:
	await _check_emergency_route("reentry")


func test_installed_emergency_button_cuts_existing_drogue_and_starts_main_sequence() -> void:
	await _check_emergency_route("chute_descent")


func test_emergency_branch_takes_priority_over_simultaneous_normal_command() -> void:
	var runtime := await _runtime("reentry")
	_power_landing(runtime)
	SimClock.advance(0.04)
	runtime.controls["HiAltDrogue"].guard_open = true
	runtime.controls["HiAltDrogue"].press()
	runtime.controls["EmergDrogue"].press()
	SimClock.advance(0.06)
	assert_true(Bus.get_value("seq.cmd.drogue", false))
	assert_true(Bus.get_value("seq.cmd.emerg_drogue", false))
	assert_eq(Bus.get_value("mission.phase"), "emergency_main_descent")
	assert_true(Bus.get_value("mission.event.emergency_drogue", false))
	assert_false(Bus.get_value("mission.event.drogue", false), "unselected normal branch does not emit its deployment event")
	assert_eq(float(Bus.get_value("recovery.cd_s")), 0.0)


func test_emergency_requires_power_arm_and_a_fresh_crew_press() -> void:
	var runtime := await _runtime("reentry")
	_press(runtime, "EmergDrogue")
	assert_false(Bus.get_value("seq.cmd.emerg_drogue", false), "unpowered emergency press is rejected")
	_power_landing(runtime)
	runtime.controls["LandingArm"].position_index = 0
	_press(runtime, "EmergDrogue")
	assert_false(Bus.get_value("seq.cmd.emerg_drogue", false), "landing SAFE inhibits emergency release")
	runtime.controls["LandingArm"].position_index = 1
	runtime.controls["SquibBatt1"].position_index = 0
	runtime.controls["SquibBatt2"].position_index = 0
	runtime.controls["EmergDrogue"].press()
	SimClock.advance(0.06)
	assert_false(Bus.get_value("seq.cmd.emerg_drogue", false), "common-control power without squib feed is insufficient")
	runtime.controls["SquibBatt1"].position_index = 2
	SimClock.advance(0.06)
	assert_false(Bus.get_value("mission.event.emergency_drogue", false), "restoring power cannot replay a rejected held press")
	runtime.controls["EmergDrogue"].release()
	SimClock.advance(0.02)
	# CB6-1 supplies the barostat lamps from Main; squib power alone is insufficient.
	runtime.controls["MainBatt1"].position_index = 2
	# A barostat cue alone must not use either normal or emergency path.
	runtime.dynamics.orbit.r = runtime.dynamics.orbit.r.normalized().mul(Orbit.RE + 2500.0)
	SimClock.advance(0.1)
	assert_true(Bus.get_value("seq.ind.10_6k"))
	assert_eq(Bus.get_value("mission.phase"), "reentry")
	assert_false(Bus.get_value("mission.event.drogue", false))
	assert_false(Bus.get_value("mission.event.pilot_chute", false))
	_press(runtime, "EmergDrogue")
	assert_true(Bus.get_value("mission.event.emergency_drogue", false))
	assert_eq(Bus.get_value("mission.phase"), "emergency_main_descent")


func test_emergency_checkpoint_preserves_remaining_main_delay_and_cut_drogue() -> void:
	var runtime := await _runtime("chute_descent")
	_power_landing(runtime)
	SimClock.advance(2.1)
	_press(runtime, "EmergDrogue")
	var initiated := float(Bus.get_value("mission.event_get.emergency_drogue"))
	SimClock.advance(initiated + 0.8 - SimClock.get_seconds)
	var during_delay: Variant = SimRuntime.from_json(SimRuntime.to_json(runtime.snapshot()))
	SimClock.advance(3.0)
	assert_true(Bus.get_value("recovery.main"))
	assert_true(runtime.restore(during_delay), runtime.last_checkpoint_error)
	assert_eq(Bus.get_value("mission.phase"), "emergency_main_descent")
	assert_false(Bus.get_value("recovery.drogue"))
	assert_false(Bus.get_value("recovery.main"))
	assert_eq(float(Bus.get_value("recovery.cd_s")), 0.0)
	assert_almost_eq(runtime.sequencer.next_scheduled_get(), initiated + 2.5, 1e-9)
	SimClock.advance(initiated + 2.4 - SimClock.get_seconds)
	assert_false(Bus.get_value("mission.event.main", false), "restore must not shorten remaining relay delay")
	SimClock.advance(0.2)
	assert_true(Bus.get_value("recovery.main"))
	assert_almost_eq(float(Bus.get_value("mission.event_get.main")), initiated + 2.56, 0.021)
	assert_almost_eq(float(Bus.get_value("mission.event_get.emergency_drogue")), initiated, 1e-9)


func test_out_of_phase_emergency_press_is_not_queued_for_later_reentry() -> void:
	var runtime := await _runtime("orbit_coast")
	_press(runtime, "EmergDrogue")
	assert_false(Bus.get_value("seq.cmd.emerg_drogue", false))
	_power_landing(runtime)
	SimClock.advance(0.04)
	runtime.controls["EmergDrogue"].press()
	SimClock.advance(0.06)
	assert_false(Bus.get_value("seq.cmd.emerg_drogue", false), "powered orbit press is outside the implemented recovery capability")
	assert_false(Bus.get_value("mission.event.emergency_drogue", false))
	# Keep the physical button down while the fixture enters the supported
	# phase: a rejected prior press must not become a delayed deployment.
	runtime.sequencer._enter("reentry")
	SimClock.advance(0.06)
	assert_eq(Bus.get_value("mission.phase"), "reentry")
	assert_false(Bus.get_value("mission.event.emergency_drogue", false))
	runtime.controls["EmergDrogue"].release()
	SimClock.advance(0.02)
	_press(runtime, "EmergDrogue")
	assert_true(Bus.get_value("mission.event.emergency_drogue", false))
	assert_eq(Bus.get_value("mission.phase"), "emergency_main_descent")


func test_landing_covers_must_be_lifted_before_a_press_registers() -> void:
	var runtime := await _under_main()
	for id in ["HiAltDrogue", "Para", "LandingAtt", "ParaJett"]:
		var button: Node = runtime.controls[id]
		assert_true(button.guarded, id + " carries the hinged cover of sheet 3 / S65-18695")
		assert_false(button.guard_open, id + " cover starts closed")
		button.actuate(-1)
		assert_true(button.guard_open, id + ": the first push lifts the cover")
		assert_false(Bus.get_value(button.channel, false), id + ": lifting the cover presses nothing")
		button.release()
		button.guard_open = false
		button.press()
		assert_false(Bus.get_value(button.channel, false), id + ": no press through a closed cover")
		button.release()
