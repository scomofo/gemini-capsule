extends GutTest

const ASSIST := preload("res://src/mission/checklist_assist.gd")
const TELELIGHT := preload("res://scenes/controls/telelight_switch.tscn")
const PROCEDURES := "res://assets/data/missions/gemini_4/procedures/"


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _guide(steps: Array, preconditions: Array = []) -> Node:
	var guide: Node = add_child_autofree(ASSIST.new())
	guide.load_data({"id": "TEST-GUIDE", "title": "Test guide", "steps": steps, "preconditions": preconditions})
	return guide


func test_notes_require_acknowledgment_and_completion_is_clamped() -> void:
	var guide := _guide([{"action": "note", "text": "Read this", "hold_s": 0.01}])
	SimClock.advance(20.0)
	assert_eq(guide.step, 0, "even legacy hold_s never dismisses a note")
	assert_true(guide.can_acknowledge())
	assert_eq(guide.status(), "note")
	assert_eq(guide.title(), "Test guide")
	assert_eq(guide.get_rows()[0]["state"], "current")
	assert_true(guide.acknowledge())
	assert_false(guide.acknowledge(), "Continue cannot advance beyond the last step")
	SimClock.advance(1.0)
	assert_eq(guide.step, 1)
	assert_eq(guide.progress(), {"current": 1, "completed": 1, "total": 1, "done": true, "warning": ""})
	assert_eq(Bus.get_value("present.checklist.step"), 1)
	assert_eq(Bus.get_value("present.checklist.current"), 1)
	assert_eq(Bus.get_value("present.checklist.title"), "Test guide")
	assert_eq(Bus.get_value("present.checklist.status"), "complete")
	assert_eq(guide.get_rows()[0]["state"], "completed")


func test_waits_evaluate_conditions_including_phase_and_missing_false() -> void:
	var guide := _guide([
		{"action": "wait_until", "target": "mission.event.beco", "is_true": true},
		{"action": "wait_until", "expect": "phase", "equals": "insertion"},
		{"expect": "channel", "target": "mission.event.sep_booster", "is_true": false},
		{"expect": "channel", "target": "guid.rate.pitch", "approx": 0.0, "tolerance": 0.01},
	])
	SimClock.advance(1.0)
	assert_eq(guide.step, 0)
	assert_false(guide.acknowledge(), "Continue cannot bypass a wait")
	Bus.set_value("mission.event.beco", true)
	SimClock.advance(0.02)
	assert_eq(guide.step, 1)
	Bus.set_value("mission.phase", "insertion")
	SimClock.advance(0.02)
	assert_eq(guide.step, 2, "absent false channel is not a confirmed false state")
	Bus.set_value("mission.event.sep_booster", null)
	SimClock.advance(0.02)
	assert_eq(guide.step, 2, "explicit null is not a confirmed false state either")
	Bus.set_value("mission.event.sep_booster", false)
	Bus.set_value("guid.rate.pitch", 0.05)
	SimClock.advance(0.02)
	assert_eq(guide.step, 3)
	Bus.set_value("guid.rate.pitch", 0.005)
	SimClock.advance(0.02)
	assert_true(guide.progress()["done"])


func test_elapsed_wait_starts_on_entry_and_uses_simulation_time() -> void:
	var guide := _guide([{"action": "note"}, {"action": "advance_time", "seconds": 1.0}, {"action": "note"}])
	SimClock.advance(100.0)
	guide.acknowledge()
	SimClock.advance(0.98)
	assert_eq(guide.step, 1)
	assert_false(guide.can_acknowledge())
	assert_true(guide.step_text().contains("remaining"))
	SimClock.paused = true
	SimClock.frame(10.0)
	assert_eq(guide.step, 1, "wall time during pause cannot fulfill a simulation wait")
	SimClock.paused = false
	SimClock.advance(0.02)
	assert_eq(guide.step, 2)
	SimClock.advance(10.0)
	assert_eq(guide.step, 2, "arriving at a note never auto-acknowledges it")


func test_scheduled_waits_follow_mission_time_but_only_the_observation_advances() -> void:
	Bus.set_value("mission.phase", "launch")
	var guide := _guide([
		{"action": "wait_until", "target": "mission.event.beco", "is_true": true, "timeout_s": 200.0},
		{"action": "wait_until", "expect": "phase", "equals": "insertion", "timeout_s": 400.0},
	])
	guide.configure_waits(Mission.load_default(), {})
	assert_eq(guide.wait_feedback().text, "02:36 remaining")
	SimClock.rate = 10.0
	SimClock.frame(1.0)
	assert_eq(guide.wait_feedback().text, "02:26 remaining")
	SimClock.paused = true
	SimClock.frame(5.0)
	assert_eq(guide.wait_feedback().text, "02:26 remaining · Paused")
	SimClock.paused = false
	SimClock.get_seconds = 156.0
	guide.tick(146.0)
	assert_eq(guide.wait_feedback(), {"text": "02:36 elapsed"})
	assert_eq(guide.step, 0)
	Bus.set_value("mission.event.beco", true)
	guide.tick(0.0)
	assert_eq(guide.wait_feedback(), {"text": "03:02 remaining", "fraction": 0.0})
	Bus.set_value("mission.phase", "insertion")
	guide.tick(0.0)
	assert_true(guide.wait_feedback().is_empty())


func test_descent_and_canopy_progress_use_the_current_step_and_deployment_event() -> void:
	Bus.set_value("mission.phase", "main_descent")
	Bus.set_value("dyn.alt_m", 3000.5)
	var guide := _guide([
		{"action": "wait_until", "target": "recovery.main_full_open", "is_true": true},
		{"action": "wait_until", "expect": "phase", "equals": "splashdown"},
	])
	guide.configure_waits(Mission.load_default(), Aero.load_default().cfg)
	guide.tick(2.0)
	assert_eq(guide.wait_feedback(), {"text": "00:02 elapsed"}, "no assumed deployment time")
	Bus.set_value("mission.event_get.main", 100.0)
	SimClock.get_seconds = 109.5
	assert_eq(guide.wait_feedback().text, "00:05 remaining")
	Bus.set_value("recovery.main_full_open", true)
	guide.tick(0.0)
	Bus.set_value("dyn.alt_m", 1500.5)
	assert_eq(guide.wait_feedback().fraction, 0.5)
	assert_string_contains(guide.wait_feedback().text, "1500 m to go")
	guide.enabled = false
	assert_true(guide.wait_feedback().is_empty())


func test_mission_event_waits_for_real_event_without_injection() -> void:
	var guide := _guide([{"action": "inject_mission_event", "event": "liftoff"}])
	assert_true(guide.step_text().contains("T"))
	SimClock.advance(10.0)
	assert_eq(guide.step, 0)
	assert_false(Bus.has_channel("mission.event.liftoff"))
	assert_false(guide.acknowledge())
	Bus.set_value("mission.event.liftoff", true)
	SimClock.advance(0.02)
	assert_true(guide.progress()["done"])


func test_fresh_physical_press_is_required_and_a_pulse_is_not_lost() -> void:
	var button: Node = TELELIGHT.instantiate()
	button.channel = "ctl.seq.rcs_activate"
	add_child_autofree(button)
	button.press()
	var guide := _guide([
		{"action": "press_control", "target": "RcsActivate"},
		{"action": "press_control", "target": "RcsActivate"},
	])
	SimClock.advance(1.0)
	assert_eq(guide.step, 0, "an input held before entry is not a fresh press")
	button.release()
	button.press()
	SimClock.advance(0.02)
	assert_eq(guide.step, 1, "one edge cannot satisfy two adjacent press steps")
	SimClock.advance(1.0)
	assert_eq(guide.step, 1)
	button.release()
	button.press()
	button.release()  # A full physical pulse between simulation ticks is still observed.
	SimClock.advance(0.02)
	assert_true(guide.progress()["done"])
	assert_false(Bus.get_value("ctl.seq.rcs_activate"))


func test_press_before_note_acknowledgment_does_not_count_for_later_step() -> void:
	var guide := _guide([{"action": "note"}, {"action": "pull_control", "target": "O2Recock", "hold_s": 0.25}])
	Bus.set_value("ctl.ecs.o2_recock", true)
	guide.acknowledge()
	SimClock.advance(1.0)
	assert_eq(guide.step, 1)
	Bus.set_value("ctl.ecs.o2_recock", false)
	Bus.set_value("ctl.ecs.o2_recock", true)
	SimClock.advance(0.02)
	assert_true(guide.progress()["done"], "interactive pull observes the physical edge; hold_s is runner timing")


func test_hand_controller_requires_matching_input_uninterrupted_hold_and_release() -> void:
	Bus.set_value("ctl.hand_controller.yaw", 0.0)
	Bus.set_value("ctl.hand_controller.roll", 0.0)
	var guide := _guide([{"action": "set_hand_controller", "pitch": 0.1, "for_s": 0.2}])
	assert_true(guide.step_text().contains("Shift+K"))
	SimClock.advance(1.0)
	assert_eq(guide.step, 0)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(1.0)
	assert_eq(guide.step, 0, "full input is not the requested ten-percent command")
	Bus.set_value("ctl.hand_controller.pitch", 0.1)
	SimClock.advance(0.1)
	assert_almost_eq(guide.wait_feedback().fraction, 0.5, 1e-6)
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	assert_eq(guide.wait_feedback().fraction, 0.0)
	Bus.set_value("ctl.hand_controller.pitch", 0.1)  # Release/reapply entirely between ticks.
	SimClock.advance(0.1)
	assert_eq(guide.step_text(), "Hold Shift+K (or pitch +10%) for 0.2 s; then release.", "interrupted holds do not accumulate")
	SimClock.advance(0.1)
	assert_eq(guide.step, 0, "user must release; assist never clears their input")
	assert_eq(guide.step_text(), "Release the hand controller to neutral.")
	assert_true(guide.wait_feedback().is_empty())
	assert_eq(Bus.get_value("ctl.hand_controller.pitch"), 0.1)
	Bus.set_value("ctl.hand_controller.roll", 1.0)
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	SimClock.advance(0.02)
	assert_eq(guide.step, 0, "neutral requires release on every axis")
	Bus.set_value("ctl.hand_controller.roll", 0.0)
	SimClock.advance(0.02)
	assert_true(guide.progress()["done"])


func test_hand_controller_without_duration_and_explicit_neutral_are_observed() -> void:
	var guide := _guide([
		{"action": "set_hand_controller", "roll": -0.4333333333},
		{"action": "wait_until", "target": "dyn.alt_m", "lt": 30480.0},
		{"action": "set_hand_controller", "roll": 0.0},
	])
	SimClock.advance(1.0)
	assert_eq(guide.step, 0)
	Bus.set_value("ctl.hand_controller.roll", -0.433)
	SimClock.advance(0.02)
	assert_eq(guide.step, 1)
	Bus.set_value("dyn.alt_m", 30000.0)
	SimClock.advance(0.02)
	assert_eq(guide.step, 2)
	assert_eq(Bus.get_value("ctl.hand_controller.roll"), -0.433)
	Bus.set_value("ctl.hand_controller.roll", 0.0)
	SimClock.advance(0.02)
	assert_true(guide.progress()["done"])


func test_preconditions_block_until_valid_then_latch_across_phase_changes() -> void:
	Bus.set_value("mission.phase", "prelaunch")
	var guide := _guide([{"action": "note"}, {"expect": "phase", "equals": "retro_prep"}],
		[{"expect": "phase", "equals": "orbit_coast"}])
	assert_eq(guide.status(), "blocked")
	assert_true(guide.warning().contains("Orbital coast"))
	assert_false(guide.acknowledge())
	Bus.set_value("mission.phase", "orbit_coast")
	SimClock.advance(0.02)
	assert_eq(guide.warning(), "")
	assert_true(guide.acknowledge())
	Bus.set_value("mission.phase", "retro_prep")
	SimClock.advance(0.02)
	assert_true(guide.progress()["done"], "initial phase prerequisite is not a permanent phase lock")


func test_unsupported_actions_remain_blocked_and_never_write_truth() -> void:
	var guide := _guide([{"action": "set_channel", "target": "ctl.ctlpwr.oams", "value": 1}])
	var observed: Array[String] = []
	var watch := func(channel: String, _value: Variant): observed.append(channel)
	Bus.value_changed.connect(watch)
	guide.tick(20.0)
	assert_eq(guide.status(), "blocked")
	assert_true(guide.step_text().contains("test-only"))
	assert_false(guide.acknowledge())
	assert_false(Bus.has_channel("ctl.ctlpwr.oams"))
	guide.load_data({"steps": [{"action": "load_checkpoint", "path": "nonexistent"}]})
	guide.tick(20.0)
	assert_eq(guide.status(), "blocked")
	assert_false(guide.acknowledge())
	for channel in observed:
		assert_true(channel.begins_with("present.checklist."), "guidance writes only its presentation channels")
	Bus.value_changed.disconnect(watch)


func test_readable_rows_preserve_control_labels_condition_units_and_enum_meanings() -> void:
	var guide := _guide([
		{"action": "set_control", "target": "MainBatt1", "value": "ON"},
		{"action": "wait_until", "target": "dyn.alt_m", "lt": 3230.0},
		{"expect": "channel", "target": "ctl.seq.lights_test", "equals": 0},
		{"expect": "channel", "target": "seq.ind.jett_retro", "equals": 1},
	])
	var rows: Array = guide.get_rows()
	assert_eq(rows[0]["target"], "MainBatt1")
	assert_eq(rows[0]["state"], "current")
	assert_eq(rows[1]["state"], "upcoming")
	assert_true(rows[0]["text"].contains("MAIN BATT 1"), rows[0]["text"])
	assert_true(rows[1]["text"].contains("altitude below 3230 m"), rows[1]["text"])
	assert_true(rows[2]["text"].ends_with("AMBER"), rows[2]["text"])
	assert_true(rows[3]["text"].ends_with("AMBER"), rows[3]["text"])
	var parsed: Dictionary = JSON.parse_string('{"expect":"channel","target":"seq.ind.jett_retro","equals":1}')
	assert_true(guide.describe_step(parsed).ends_with("AMBER"), "JSON numbers parse as floats")
	assert_eq(guide.describe_step({"expect": "channel", "target": "custom.future_value", "is_true": true}), "Verify Custom Future Value: yes")
	Bus.set_value("ctl.elec.main_batt_1", 1)
	SimClock.advance(0.02)
	assert_eq(guide.get_rows()[0]["state"], "completed", "set states may already be satisfied")
	assert_eq(guide.get_rows()[1]["state"], "current")
	assert_eq(Bus.get_value("present.checklist.next_control"), "")


func test_breaker_steps_read_on_off_for_levers_and_push_pull_for_push_pull_breakers() -> void:
	var guide := _guide([])
	assert_eq(guide.describe_step({"action": "push_breaker", "target": "CbSuitFan"}), "SUIT FAN 1 — ON")
	assert_eq(guide.describe_step({"action": "pull_breaker", "target": "CbAce"}), "ACME INV — OFF")
	guide._rows["CbPushPull"] = {"id": "CbPushPull", "type": "circuit_breaker", "label": "PUSH-PULL", "channel": "ctl.elec.cb.test"}
	assert_eq(guide.describe_step({"action": "pull_breaker", "target": "CbPushPull"}), "PUSH-PULL — PULL")
	assert_eq(guide.describe_step({"action": "push_breaker", "target": "CbPushPull"}), "PUSH-PULL — PUSH")


func test_all_current_procedures_have_readable_action_and_condition_descriptions() -> void:
	var guide := _guide([])
	for file in DirAccess.get_files_at(PROCEDURES):
		if not file.ends_with(".json"): continue
		var data := ProcedureRunner.load_json(PROCEDURES + file)
		for st in data["steps"]:
			var text: String = guide.describe_step(st)
			assert_false(text.is_empty(), file)
			if st.has("target") and str(st["target"]).contains(".") and not st.has("text"):
				assert_false(text.contains(st["target"]), "raw channel hidden in " + file)


func test_newly_satisfied_prerequisites_do_not_count_time_before_entry() -> void:
	Bus.set_value("mission.phase", "prelaunch")
	var guide := _guide([{"action": "advance_time", "seconds": 1.0}],
		[{"expect": "phase", "equals": "orbit_coast"}])
	# A prior simulation stage establishes the prerequisite at the end of a
	# coarse interval, immediately before this dependent-stage observation.
	Bus.set_value("mission.phase", "orbit_coast")
	guide.tick(1.0)
	assert_eq(guide.step, 0, "the preceding coarse second was spent outside the checklist")
	guide.tick(0.98)
	assert_eq(guide.step, 0)
	guide.tick(0.02)
	assert_true(guide.progress()["done"])


func test_disabled_guide_clears_presentation_and_discards_unobserved_presses() -> void:
	var guide := _guide([{"action": "press_control", "target": "RcsActivate"}])
	assert_eq(Bus.get_value("present.checklist.next_control"), "RcsActivate")
	guide.enabled = false
	assert_eq(Bus.get_value("present.checklist.status"), "disabled")
	assert_eq(Bus.get_value("present.checklist.next_control"), "")
	assert_eq(Bus.get_value("present.checklist.text"), "")
	Bus.set_value("ctl.seq.rcs_activate", true)
	SimClock.advance(1.0)
	guide.enabled = true
	SimClock.advance(0.02)
	assert_eq(guide.step, 0, "a held command from the disabled interval is not a new action")
	assert_eq(Bus.get_value("present.checklist.status"), "action")
	Bus.set_value("ctl.seq.rcs_activate", false)
	Bus.set_value("ctl.seq.rcs_activate", true)
	SimClock.advance(0.02)
	assert_true(guide.progress()["done"])


func test_set_control_on_a_value_mapped_control_completes_on_its_published_value() -> void:
	# SEQ LIGHTS TEST lists RED & GREEN | OFF | AMBER bottom to top but
	# publishes 2 | 1 | 0: AMBER is position 2 and value 0.
	var guide := _guide([{"action": "set_control", "target": "SeqLightsTest", "value": "AMBER"}])
	Bus.set_value("ctl.seq.lights_test", 2)
	SimClock.advance(0.1)
	assert_eq(guide.step, 0, "position 2's index is not AMBER's value")
	Bus.set_value("ctl.seq.lights_test", 0)
	SimClock.advance(0.1)
	assert_true(guide.progress()["done"], "AMBER publishes 0")
