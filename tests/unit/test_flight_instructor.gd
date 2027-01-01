extends GutTest

const INSTRUCTOR := preload("res://src/mission/flight_instructor.gd")
const FEEDBACK := preload("res://src/mission/command_feedback.gd")
const ASSIST := preload("res://src/mission/checklist_assist.gd")
const ELECTRICAL := preload("res://src/systems/electrical.gd")
const SEQUENCE := preload("res://src/systems/sequence_control.gd")
const TIMER := preload("res://src/systems/event_timer.gd")
const ECS := preload("res://src/systems/environmental_control.gd")
const BUTTON := preload("res://scenes/controls/pushbutton.tscn")
const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")

var instructor: Node
var assist: Node
var controls := {}


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	for script in [ELECTRICAL, SEQUENCE, TIMER, ECS]:
		add_child_autofree(script.new())
	assist = add_child_autofree(ASSIST.new())
	instructor = add_child_autofree(INSTRUCTOR.new())
	controls = {}
	instructor.setup(controls, assist)


func _tick() -> void:
	SimClock.advance(SimClock.FIXED_DT)


func _press(channel: String) -> void:
	Bus.set_value(channel, true)
	_tick()
	Bus.set_value(channel, false)
	_tick()


func _retro_power() -> void:
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	Bus.set_value("ctl.seq.retro_power_arm", 1)
	_tick()


func test_retro_squib_hint_follows_first_missing_switch_then_clears_on_retry() -> void:
	_retro_power()
	for i in [1, 2, 4]:
		Bus.set_value("ctl.seq.retro_squib_%d" % i, 1)
	_press("ctl.seq.man_fire_retro")
	var epoch := Bus.command_epoch
	assert_false(FEEDBACK.accepted("ctl.seq.man_fire_retro"))
	var info: Dictionary = instructor.hint()
	assert_true(info.rejected)
	assert_eq(info.target, "RetroSquib3")
	assert_string_contains(info.text, "RETRO SQUIB 3")
	assert_eq(Bus.command_epoch, epoch, "hints cannot arm or actuate anything")
	Bus.set_value("ctl.seq.retro_squib_3", 1)
	_tick()
	assert_eq(instructor.hint().target, "ManFireRetro", "a fresh press is needed")
	_press("ctl.seq.man_fire_retro")
	assert_true(instructor.hint().is_empty())
	assert_true(FEEDBACK.accepted("ctl.seq.man_fire_retro"))
	var notes: Array = instructor.get_mistakes()
	assert_eq(notes.size(), 1)
	assert_string_contains(notes[0], "000:00:00")
	assert_string_contains(notes[0], "MAN FIRE RETRO")
	instructor.reset()
	assert_eq(instructor.get_mistakes(), [])
	instructor.restore_mistakes(notes)
	assert_eq(instructor.get_mistakes(), notes)
	notes.clear()
	assert_eq(instructor.get_mistakes().size(), 1, "debrief owns a copy")


func test_either_powered_retro_path_suffices_and_altitude_is_not_a_chute_interlock() -> void:
	_retro_power()
	Bus.set_value("ctl.elec.cb.retro_seq_1", false)
	_press("ctl.seq.sep_adapt")
	assert_eq(instructor.hint().target, "CbSeqFeed5")
	Bus.set_value("ctl.elec.squib_batt_2", 2)
	_press("ctl.seq.sep_adapt")
	assert_true(instructor.hint().is_empty(), "second live path is sufficient")
	Bus.set_value("dyn.alt_m", 70000.0)
	_press("ctl.seq.para")
	assert_eq(instructor.hint().target, "LandingArm")
	Bus.set_value("ctl.seq.landing_arm", 1)
	_press("ctl.seq.para")
	assert_true(instructor.hint().is_empty())


func test_live_timer_delay_and_splashdown_blockers_have_no_false_target() -> void:
	_retro_power()
	Bus.set_value("ctl.seq.retro_jett_arm", 1)
	Bus.set_value("mission.event_get.retro_1", 0.0)
	_press("ctl.seq.jett_retro")
	assert_string_contains(instructor.hint().text, "45 s")
	SimClock.get_seconds = 41.0
	_tick()
	assert_string_contains(instructor.hint().text, "4 s")
	_press("ctl.seq.para_jett")
	assert_string_contains(instructor.hint().text, "splashdown")
	assert_eq(instructor.hint().target, "")


func test_start_events_need_electrical_power_and_restore_discards_replayed_edges() -> void:
	_press("ctl.comp.start")
	assert_eq(instructor.hint().target, "ComputerOn")
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.elec.cb.event_timer", false)
	_press("ctl.timer.start")
	assert_eq(instructor.hint().target, "CbEventTimer")
	Bus.set_value("ctl.elec.cb.event_timer", true)
	_press("ctl.timer.start")
	assert_true(instructor.hint().is_empty())
	Bus.set_value("ctl.seq.man_fire_retro", true)
	instructor.reset()
	_tick()
	assert_eq(instructor.get_mistakes(), [])
	assert_true(instructor.hint().is_empty())


func test_guard_lift_does_not_count_as_rejection() -> void:
	var button: Node = BUTTON.instantiate()
	button.guarded = true
	button.label = "MAN FIRE RETRO"
	button.channel = "ctl.seq.man_fire_retro"
	add_child_autofree(button)
	controls["ManFireRetro"] = button
	assist.load_data({"id": "retro-test", "steps": [{"action": "press_control", "target": "ManFireRetro"}]})
	button.actuate(0)
	_tick()
	assert_true(button.guard_open)
	assert_eq(instructor.hint().target, "RetroPowerArm")
	assert_eq(instructor.get_mistakes().size(), 0)
	button.actuate(0)
	_tick()
	_tick()
	assert_eq(instructor.get_mistakes().size(), 1, "one rejected press while held")


func test_drill_hints_and_held_recock_follow_live_routing() -> void:
	Bus.set_value("sim.faults.active", PackedStringArray(["electrical_bus_overload"]))
	assert_string_contains(instructor.hint().text, "Clear the fault")
	Bus.set_value("sim.faults.active", PackedStringArray(["ecs_cabin_leak"]))
	assert_eq(instructor.hint().target, "SquibBatt3")
	Bus.set_value("ctl.elec.squib_batt_3", 1)
	_tick()
	assert_eq(instructor.hint().target, "O2HiRate")
	Bus.set_value("ctl.ecs.o2_recock", true)
	_press("ctl.seq.o2_hi_rate")
	assert_eq(instructor.hint().target, "O2Recock")
	Bus.set_value("ctl.ecs.o2_recock", false)
	_press("ctl.seq.o2_hi_rate")
	assert_true(FEEDBACK.accepted("ctl.seq.o2_hi_rate"))
	assert_true(instructor.hint().is_empty())


func test_inert_controls_marked_for_reading_but_hide_in_authentic_gaze() -> void:
	var toggle: Node = add_child_autofree(TOGGLE.instantiate())
	toggle.name = "BeaconCRnty"
	toggle.label = "C RNTY"
	var tip: Node = add_child_autofree(GazeTooltip.new())
	tip.observe(toggle, 0.5)
	assert_string_contains(Bus.get_value("present.tooltip.text"), "not simulated")
	assert_true(instructor.control_note("UhfSel").is_empty())
	for id in ["PlatformReset", "JettFairing", "SecGuidance", "OamsReg", "AntSel", "TmCalib"]:
		assert_false(instructor.control_note(id).is_empty(), id)
	Bus.set_value("present.comfort.authentic", true)
	tip.observe(toggle, 0.5)
	assert_eq(Bus.get_value("present.tooltip.text"), "")


func test_missing_indicator_supply_points_at_the_actual_breaker() -> void:
	assist.load_data({"id": "cue-check", "steps": [{"action": "wait_until", "target": "seq.ind.10_6k", "is_true": true}]})
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.seq.landing_arm", 1)
	Bus.set_value("ctl.elec.cb.para_control", false)
	_tick()
	assert_eq(instructor.hint().target, "CbSeqFeed12")
	Bus.set_value("ctl.elec.cb.para_control", true)
	Bus.set_value("ctl.elec.cb.seq_lights", false)
	_tick()
	assert_eq(instructor.hint().target, "CbSeqFeed10")
	assert_true(instructor.get_mistakes().is_empty(), "waiting for a cue is not a rejected press")


func test_no_stale_rejection_or_unrelated_hint_after_expiry() -> void:
	_press("ctl.seq.man_fire_retro")
	assert_true(instructor.hint().rejected)
	instructor._until_ms = 0
	assert_true(instructor.hint().is_empty())
	_tick()
	assist.load_data({"id": "shutdown", "steps": [{"expect": "channel", "target": "guid.comp.output_valid", "equals": false}]})
	assert_true(instructor.hint().is_empty())
	assert_eq(instructor.get_mistakes().size(), 1)


func test_only_unmodelled_detents_show_mode_limits() -> void:
	Bus.set_value("ctl.ace.mode", 5)
	assert_string_contains(instructor.control_note("AttControl"), "not simulated")
	Bus.set_value("ctl.ace.mode", 2)
	assert_true(instructor.control_note("AttControl").is_empty())
	Bus.set_value("ctl.comp.mode", 2)
	assert_string_contains(instructor.control_note("CompMode"), "Gemini IV")
	Bus.set_value("ctl.comp.mode", 1)
	assert_true(instructor.control_note("CompMode").is_empty())
