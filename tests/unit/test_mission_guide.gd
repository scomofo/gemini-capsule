extends GutTest

const ASSIST := preload("res://src/mission/checklist_assist.gd")
const ROOT := "res://assets/data/missions/gemini_4/"
const FULL := ROOT + "full_flight.json"

var guide: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	guide = add_child_autofree(ASSIST.new())


func _runtime() -> SimRuntime:
	var rt := SimRuntime.build(self)
	for n in [rt.cabin, rt.sequencer, rt.dynamics] + rt.systems.values() + rt.displays.values():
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
