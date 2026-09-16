## M5B: the gaze tooltip names a control and its position after a dwell and
## hides in authentic mode; the first-run tutorial loads through the
## checklist assist, its note steps wait for acknowledgment, and its control
## steps follow the bus like a mission procedure.
extends GutTest

const TOOLTIP := preload("res://src/presentation/gaze_tooltip.gd")
const ASSIST := preload("res://src/mission/checklist_assist.gd")
const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")
const ROTARY := preload("res://scenes/controls/rotary_switch.tscn")
const BREAKER := preload("res://scenes/controls/circuit_breaker.tscn")
const PUSH := preload("res://scenes/controls/pushbutton.tscn")
const TUTORIAL := "res://assets/data/tutorials/first_run.json"


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func test_state_text_per_control_type() -> void:
	var t: Node = add_child_autofree(TOGGLE.instantiate())
	t.label = "MAIN BATT 1"
	t.labels = PackedStringArray(["OFF", "ON"])
	t.set_position_index(1)
	assert_eq(GazeTooltip.text_for(t), "MAIN BATT 1\nON")
	var r: Node = add_child_autofree(ROTARY.instantiate())
	r.label = "ATT CONTROL"
	r.labels = PackedStringArray(["DIRECT", "PULSE", "RATE CMD"])
	r.set_position_index(2)
	assert_eq(GazeTooltip.text_for(r), "ATT CONTROL\nRATE CMD")
	var b: Node = add_child_autofree(BREAKER.instantiate())
	b.label = "CABIN LTS"
	b.set_closed(false)
	assert_eq(GazeTooltip.text_for(b), "CABIN LTS\nOPEN")
	var p: Node = add_child_autofree(PUSH.instantiate())
	p.label = "LAMP TEST"
	assert_eq(GazeTooltip.text_for(p), "LAMP TEST\nOFF")


func test_dwell_shows_then_authentic_hides() -> void:
	var tip: GazeTooltip = add_child_autofree(TOOLTIP.new())
	var t: Node = add_child_autofree(TOGGLE.instantiate())
	t.label = "MAIN BATT 1"
	tip.observe(t, 0.2)
	assert_eq(Bus.get_value("present.tooltip.control", ""), "", "not yet: dwell is 0.4 s")
	tip.observe(t, 0.3)
	assert_eq(Bus.get_value("present.tooltip.control"), t.name)
	assert_true(str(Bus.get_value("present.tooltip.text")).begins_with("MAIN BATT 1"))
	assert_true(tip.get_node("Tip").visible)
	tip.observe(null, 0.1)
	assert_eq(Bus.get_value("present.tooltip.control"), "", "looking away hides")
	Bus.set_value("present.comfort.authentic", true)
	tip.observe(t, 1.0)
	assert_eq(Bus.get_value("present.tooltip.control"), "", "authentic mode: no tooltip")
	assert_false(tip.get_node("Tip").visible)


func test_tutorial_notes_wait_for_acknowledgment_then_controls_follow_bus() -> void:
	var a: Node = add_child_autofree(ASSIST.new())
	a.load(TUTORIAL)
	assert_eq(Bus.get_value("present.checklist.id"), "TUTORIAL-FIRST-RUN")
	assert_eq(Bus.get_value("present.checklist.step"), 1)
	assert_true(str(Bus.get_value("present.checklist.text")).begins_with("Welcome aboard"))
	assert_eq(Bus.get_value("present.checklist.next_control"), "", "a note points at no control")
	SimClock.advance(30.0)
	assert_eq(Bus.get_value("present.checklist.step"), 1, "notes remain until acknowledged")
	assert_true(a.acknowledge())
	assert_eq(Bus.get_value("present.checklist.step"), 2)
	assert_true(a.acknowledge())
	assert_true(a.acknowledge())
	assert_eq(Bus.get_value("present.checklist.step"), 4)
	assert_eq(Bus.get_value("present.checklist.next_control"), "MainBatt1")
	# MAIN BATT 1 OFF then ON, as the crew would do it.
	Bus.set_value("ctl.elec.main_batt_1", 0)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("present.checklist.step"), 5)
	Bus.set_value("ctl.elec.main_batt_1", 1)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("present.checklist.step"), 6)
	assert_true(str(Bus.get_value("present.checklist.text")).begins_with("Good."))


func test_tutorial_expect_steps_use_their_text() -> void:
	var a: Node = add_child_autofree(ASSIST.new())
	a.load(TUTORIAL)
	# Jump to the RATE CMD rate expectation.
	a.step = 11
	a._publish()
	assert_true(str(Bus.get_value("present.checklist.text")).begins_with("RATE CMD holds"))
	Bus.set_value("guid.rate.pitch", 0.5)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("present.checklist.step"), 13)
	Bus.set_value("guid.rate.pitch", 0.0)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("present.checklist.step"), 14)
	Bus.set_value("present.menu.visible", true)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("present.checklist.step"), 15)
