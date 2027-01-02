extends GutTest

const ASSIST := preload("res://src/mission/checklist_assist.gd")
const REPORT := preload("res://src/mission/flight_report.gd")
const ROOT := "res://assets/data/missions/gemini_4/"
const FULL := ROOT + "full_flight.json"

var guide: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	guide = add_child_autofree(ASSIST.new())


func _runtime(with_cabin := true) -> SimRuntime:
	var rt := SimRuntime.build(self, "", with_cabin)
	if rt.cabin:
		autofree(rt.cabin)
	for n in [rt.sequencer, rt.dynamics] + rt.systems.values() + rt.displays.values():
		autofree(n)
	# Match the cockpit's dependent-stage registration order.
	SimClock.remove_ticker(guide.tick)
	SimClock.add_ticker(guide.tick, SimClock.Stage.DEPENDENT)
	guide.configure_waits(rt.mission, rt.dynamics.aero.cfg)
	return rt


func test_full_flight_offers_the_pad_from_practice_and_joins_each_procedure_once() -> void:
	Bus.set_value("mission.phase", "orbit_coast")
	Bus.set_value("mission.event_get.sep_booster", 0.0)
	guide.load(FULL)
	assert_eq(guide.status(), "blocked")
	assert_eq(guide.proc.start, "prelaunch")
	Bus.set_value("mission.phase", "prelaunch")
	guide.tick(0.02)
	assert_eq(guide.current().target, "Sect1Pwr")
	assert_eq(guide.title(), "Full flight · Prelaunch")
	var buttons := []
	for st in guide.proc.steps:
		if st.get("action") == "press_control":
			buttons.append(st.target)
	assert_eq(buttons, ["SepSpcft", "RcsActivate", "IndRetroAtt", "SepOamsLine", "SepElec",
		"SepAdapt", "ManFireRetro", "JettRetro", "StartComp", "HiAltDrogue", "Para", "LandingAtt", "ParaJett"])
	Bus.set_value("mission.phase", "orbit_coast")
	Bus.set_value("mission.event_get.sep_booster", 358.0)
	guide.load(FULL)
	assert_eq(guide.status(), "action")
	assert_eq(guide.title(), "Full flight · Retro preparation")
	assert_eq(guide.current().target, "MainBatt1")


func test_completed_power_and_lights_check_carries_across_guides_for_this_pad_session() -> void:
	var rt := _runtime()
	rt.sequencer.start("prelaunch", 10.0)
	var runner := ProcedureRunner.new(rt)
	var power := ROOT + "procedures/prelaunch_power.json"
	guide.load(power)
	for st in guide.proc.steps:
		if st.get("action") == "set_control":
			runner._do(st, "pad crew")
			SimClock.advance(0.04)
	assert_eq(guide.status(), "complete")
	guide.load(FULL)
	SimClock.advance(0.02)
	assert_eq(guide.title(), "Full flight · Launch and insertion")
	guide.load(power)
	SimClock.advance(0.02)
	assert_eq(guide.status(), "complete")
	Bus.set_value("mission.phase", "orbit_coast")
	Bus.set_value("mission.phase", "prelaunch")
	guide.load(FULL)
	guide.tick(0.02)
	assert_eq(guide.current().target, "SeqLightsTest", "verify the test again on a new flight")


func test_real_checkpoints_and_subsequent_guide_changes_do_not_replay_preparation() -> void:
	var rt := _runtime()
	assert_true(rt.load_checkpoint(ROOT + "checkpoints/retro_prep.json"), rt.last_checkpoint_error)
	for path in [FULL, ROOT + "procedures/retrofire.json", ROOT + "procedures/entry_chutes.json"]:
		guide.load(path)
		assert_eq(guide.warning(), "")
		assert_eq(guide.current().target, "ManFireRetro")
	assert_true(rt.load_checkpoint(ROOT + "checkpoints/entry_interface.json"), rt.last_checkpoint_error)
	for path in [FULL, ROOT + "procedures/entry_chutes.json"]:
		guide.load(path)
		assert_eq(guide.warning(), "")
		assert_eq(guide.current().target, "RetroPowerArm")
		assert_eq(guide.current().value, "SAFE")
		assert_eq(int(Bus.get_value("ctl.seq.retro_power_arm")), 1, "guide must never operate switches")


func test_return_to_entry_uses_observed_blackout_and_g_load_in_this_flight_only() -> void:
	Bus.set_value("mission.phase", "reentry")
	Bus.set_value("aero.blackout", true)
	Bus.set_value("dyn.accel_g", 2.0)
	Bus.set_value("aero.blackout", false)
	Bus.set_value("dyn.accel_g", 0.5)
	Bus.set_value("dyn.alt_m", 30000.0)
	for pass_index in 2:
		guide.load(FULL)
		for i in guide.proc.steps.size():
			if guide.proc.steps[i].get("target") == "aero.blackout":
				guide.step = i
				break
		guide.tick(0.02)
		if pass_index == 0:
			assert_eq(guide.current().target, "dyn.alt_m")
			Bus.set_value("mission.phase", "orbit_coast")
			Bus.set_value("mission.phase", "reentry")
		else:
			assert_eq(guide.current().target, "aero.blackout", "do not carry previous entry history")


func test_blackout_timeline_survives_guide_changes_and_resume_without_mutating_mission_history() -> void:
	var rt := _runtime(false)
	rt.sequencer.phase = "reentry"
	rt.sequencer.fired = {"entry_interface": 1000.0}
	Bus.set_value("mission.phase", "reentry")
	SimClock.get_seconds = 1200.0
	var wait := {"id": "G", "steps": [{"action": "wait_until", "target": "dyn.accel_g", "gt": 1.0}]}
	guide.load_data(wait)
	Bus.set_value("aero.heating_proxy", rt.dynamics.aero.cfg.blackout_heating_proxy * 0.75)
	assert_string_contains(REPORT.timeline(rt, guide), "Heating at 75% of threshold")
	Bus.set_value("aero.blackout", true)
	Bus.set_value("aero.heating_proxy", rt.dynamics.aero.cfg.blackout_heating_proxy * 1.25)
	SimClock.get_seconds += 32.0
	guide.load(FULL)
	guide.load_data(wait)
	assert_string_contains(guide.wait_feedback().text, "Radio blackout · 00:32 elapsed")
	var live := REPORT.timeline(rt, guide)
	assert_string_contains(live, "125% of threshold")
	assert_string_contains(live, "00:32 elapsed")
	assert_string_contains(live, "00:20:00   Radio blackout")
	var active: Dictionary = JSON.parse_string(JSON.stringify(guide.guide_state()))
	SimClock.get_seconds += 10.0
	Bus.set_value("aero.blackout", false)
	var cleared: Dictionary = JSON.parse_string(JSON.stringify(guide.guide_state()))
	Bus.set_value("mission.phase", "orbit_coast")
	assert_eq(guide.blackout_events(), {})
	Bus.set_value("mission.phase", "reentry")
	Bus.set_value("aero.blackout", true)
	assert_true(guide.resume_guide(active))
	assert_string_contains(REPORT.timeline(rt, guide), "00:42 elapsed")
	Bus.set_value("aero.blackout", false)
	SimClock.get_seconds += 100.0
	assert_true(guide.resume_guide(cleared))
	assert_string_contains(REPORT.timeline(rt, guide), "Next   HI ALT DROGUE")
	Bus.set_value("mission.phase", "chute_descent")
	rt.sequencer.phase = "chute_descent"
	var history := REPORT.timeline(rt, guide)
	assert_string_contains(history, "00:20:42   Blackout ended")
	assert_string_contains(history, "Blackout duration   00:00:42")
	assert_eq(rt.sequencer.fired, {"entry_interface": 1000.0})
	Bus.reset_values_only()
	Bus.set_value("mission.phase", "chute_descent")
	assert_eq(guide.blackout_events(), {}, "no old history after restoring a legacy checkpoint")


func test_timeline_uses_scheduled_ignition_order_and_the_live_jettison_cue() -> void:
	var rt := _runtime(false)
	rt.sequencer.phase = "retrofire"
	rt.sequencer.phase_entry_get = 400.0
	rt.sequencer.fired = {"retro_1": 400.0}
	SimClock.get_seconds = 405.4
	Bus.set_value("seq.jett_retro_remaining_s", 39.6)
	var current := REPORT.timeline(rt, guide)
	assert_string_contains(current, "Next   Retro motor 3 · 00:00:01 remaining")
	assert_string_contains(current, "JETT RETRO cue · 00:00:40 remaining")
	rt.sequencer.fired.retro_3 = 405.5
	SimClock.get_seconds = 405.5
	assert_string_contains(REPORT.timeline(rt, guide), "Next   Retro motor 2 · 00:00:06 remaining")


func test_auto_retro_arming_waits_for_ignition_across_coarse_coast_steps() -> void:
	var rt := _runtime(false)
	rt.sequencer.start("orbit_coast")
	var due := SimClock.get_seconds + 5.4
	rt.mission.data.retrofire_get_s = due
	for n in range(1, 4):
		Bus.set_value("ctl.elec.squib_batt_%d" % n, 1 if n == 3 else 2)
	for n in range(1, 5):
		Bus.set_value("ctl.seq.retro_squib_%d" % n, 1)
	Bus.set_value("ctl.seq.retro_power_arm", 1)
	SimClock.advance(0.04)
	Bus.set_value("ctl.seq.sep_adapt", true)
	SimClock.advance(0.04)
	Bus.set_value("ctl.seq.sep_adapt", false)
	guide.load(FULL)
	assert_eq(guide.current().target, "ManFireRetro")
	var fire_step: int = guide.step
	Bus.set_value("ctl.seq.arm_auto_retro", true)
	SimClock.advance(0.02)
	Bus.set_value("ctl.seq.arm_auto_retro", false)
	assert_true(Bus.get_value("seq.auto_retro_armed"))
	assert_eq(guide.status(), "waiting")
	assert_eq(guide.step, fire_step)
	assert_eq(Bus.get_value("present.checklist.next_control"), "")
	assert_string_contains(guide.wait_feedback().text, "00:06 remaining")
	assert_true(guide.can_fast_forward())
	Bus.set_value("ctl.elec.cb.retro_auto", false)
	SimClock.advance(0.02)
	assert_eq(guide.current().target, "ManFireRetro", "a broken timer feed restores the manual prompt")
	Bus.set_value("ctl.elec.cb.retro_auto", true)
	SimClock.advance(0.02)
	SimClock.rate = 1000.0
	assert_eq(SimClock.step_dt(), SimClock.COAST_DT)
	SimClock.advance(5.0)
	assert_eq(guide.step, fire_step)
	assert_eq(rt.sequencer.phase, "retro_prep")
	SimClock.advance(0.4)
	assert_eq(rt.sequencer.phase, "retrofire")
	assert_almost_eq(Bus.get_value("mission.event_get.retro_1"), due, 0.021)
	assert_false(Bus.get_value("seq.cmd.retro_fire"))
	assert_eq(guide.current().target, "retro.complete")
	assert_eq(guide.get_rows()[fire_step].text, "Automatic ignition")


func test_timeline_distinguishes_scheduled_canopy_from_live_descent_projection() -> void:
	var rt := _runtime(false)
	rt.sequencer.phase = "main_descent"
	rt.sequencer.fired = {"main": 100.0}
	SimClock.get_seconds = 109.0
	Bus.set_value("dyn.alt_m", 600.5)
	Bus.set_value("dyn.descent_mps", 10.0)
	assert_string_contains(REPORT.timeline(rt, guide), "Main fully open · 00:00:05 remaining")
	Bus.set_value("recovery.main_full_open", true)
	assert_string_contains(REPORT.timeline(rt, guide), "Landing attitude · Crew command")
	rt.sequencer.fired.landing_att = 115.0
	SimClock.get_seconds = 115.0
	assert_string_contains(REPORT.timeline(rt, guide), "About 00:01:00 at 10.0 m/s descent")
	Bus.set_value("dyn.descent_mps", 5.0)
	assert_string_contains(REPORT.timeline(rt, guide), "About 00:02:00 at 5.0 m/s descent")
	for value in [0.0, -1.0, INF, null]:
		Bus.set_value("dyn.descent_mps", value)
		assert_false(REPORT.timeline(rt, guide).contains("About"))


func test_debrief_compares_ignitions_with_historical_motor_sequence() -> void:
	var rt := _runtime(false)
	rt.attach_training(self)
	autofree(rt.systems.fault_injection)
	autofree(rt.systems.flight_evaluation)
	rt.sequencer.fired = {"retro_1": 320.0, "retro_3": 325.4, "retro_2": 330.9, "retro_4": 336.5, "splashdown": 1900.0}
	var report := REPORT.debrief(rt, [], null)
	assert_string_contains(report, "Motor 3   5.4 s / 5.5 s")
	assert_string_contains(report, "Motor 2   10.9 s / 10.7 s")
	assert_string_contains(report, "Motor 4   16.5 s / 16.5 s")
	assert_false(report.contains("km from reference"), "do not invent a landing position without telemetry")


func test_insertion_resume_honours_remaining_seco_wait_without_missing_false_flag() -> void:
	Bus.set_value("mission.phase", "insertion")
	Bus.set_value("mission.event_get.seco", 338.0)
	Bus.set_value("seq.cmd.sep_spcft", false)
	SimClock.get_seconds = 357.0
	guide.load(FULL)
	assert_string_contains(guide.step_text(), "1 s remaining")
	SimClock.advance(1.0)
	assert_eq(guide.current().target, "SepSpcft")
	Bus.set_value("ctl.seq.sep_spcft", true)
	SimClock.advance(0.02)
	assert_eq(guide.current().target, "SepSpcft", "stay on a rejected press")
	Bus.set_value("seq.cmd.sep_spcft", true)
	SimClock.advance(0.02)
	assert_eq(guide.current().equals, "orbit_coast")


func test_saved_guide_restores_elapsed_time_and_rejects_invalid_or_unrelated_progress() -> void:
	var data := {"id": "WAIT", "steps": [{"action": "note"}, {"action": "advance_time", "seconds": 10.0}]}
	guide.load_data(data)
	guide.acknowledge()
	SimClock.advance(2.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(guide.guide_state()))
	guide.load_data(data)
	assert_true(guide.resume_guide(saved))
	assert_eq(guide.step, 1)
	assert_string_contains(guide.step_text(), "8 s remaining")
	saved.step = 999
	assert_false(guide.resume_guide(saved))
	saved.step = 0
	saved.id = "OTHER"
	assert_false(guide.resume_guide(saved))
	assert_eq(guide.step, 1)


func test_automatic_wait_stops_on_input_even_mid_frame_and_never_acts() -> void:
	guide.auto_advance_waits = true
	guide.load_data({"steps": [{"action": "advance_time", "seconds": 1.0},
		{"action": "advance_time", "seconds": 1.0}, {"action": "inject_mission_event", "event": "liftoff"}]})
	SimClock.frame(0.02)
	assert_true(guide.fast_forwarding)
	assert_eq(SimClock.rate, 10.0)
	SimClock.frame(1.0)
	assert_almost_eq(SimClock.get_seconds, 2.0, 1e-6)
	assert_eq(SimClock.rate, 1.0)
	assert_false(guide.fast_forwarding)
	assert_false(guide.can_fast_forward())
	assert_false(Bus.has_channel("mission.event.liftoff"))
	SimClock.faster()
	assert_eq(SimClock.rate, 10.0, "the manual rate selector stays synchronized")


func test_cancel_pause_manual_override_hidden_guide_and_faults_return_control() -> void:
	Bus.set_value("mission.phase", "reentry")
	guide.load_data({"steps": [{"action": "wait_until", "target": "aero.blackout", "is_true": true}]})
	SimClock.frame(0.02)
	assert_false(guide.fast_forwarding, "automatic advance is opt-in")
	guide.toggle_fast_forward()
	assert_true(guide.fast_forwarding)
	guide.auto_advance_waits = true
	guide.toggle_fast_forward()
	SimClock.frame(0.1)
	assert_eq(SimClock.rate, 1.0, "cancel stays cancelled")
	guide.toggle_fast_forward()
	SimClock.paused = true
	assert_eq(SimClock.rate, 1.0)
	assert_false(guide.can_fast_forward())
	SimClock.paused = false
	guide.toggle_fast_forward()
	SimClock.slower()
	SimClock.frame(0.1)
	assert_false(guide.fast_forwarding)
	assert_eq(SimClock.rate, 1.0)
	guide.toggle_fast_forward()
	guide.wait_controls_visible = false
	assert_eq(SimClock.rate, 1.0)
	assert_false(guide.can_fast_forward())
	guide.wait_controls_visible = true
	guide.toggle_fast_forward()
	Bus.set_value("ctl.hand_controller.pitch", 0.1)
	SimClock.advance(0.02)
	assert_eq(SimClock.rate, 1.0)
	assert_false(guide.can_fast_forward())
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	guide.toggle_fast_forward()
	Bus.set_value("sim.faults.active", PackedStringArray(["ecs_cabin_leak"]))
	assert_eq(SimClock.rate, 1.0)
	assert_false(guide.can_fast_forward())


func test_no_acceleration_for_manual_flight_unknown_or_stalled_conditions() -> void:
	guide.auto_advance_waits = true
	Bus.set_value("mission.phase", "reentry")
	for st in [{"action": "note"}, {"action": "set_hand_controller", "pitch": 0.1, "for_s": 20},
			{"action": "wait_until", "target": "guid.rate.roll", "between": [-7, -5]},
			{"action": "wait_until", "target": "unknown", "is_true": true}]:
		guide.load_data({"steps": [st]})
		SimClock.advance(0.1)
		assert_false(guide.can_fast_forward())
		assert_eq(SimClock.rate, 1.0)
	guide.load_data({"steps": [{"action": "wait_until", "target": "aero.blackout", "is_true": true, "timeout_s": 1.0}]})
	SimClock.advance(1.5)
	assert_eq(SimClock.rate, 1.0)
	assert_eq(guide.step, 0, "a timeout never advances the step")
