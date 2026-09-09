## M5B: comfort aids never touch truth and obey authentic mode; controls
## lock above the interactive time-acceleration limit; the checklist
## assist follows a procedure as the crew works it.
extends GutTest

const COMFORT := preload("res://src/presentation/comfort.gd")
const ASSIST := preload("res://src/mission/checklist_assist.gd")
const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func test_vignette_from_rates_and_authentic_mode() -> void:
	var c: Node3D = add_child_autofree(COMFORT.new())
	Bus.set_value("guid.rate.pitch", 12.5)   # halfway between 5 and 20
	c.update_from_bus()
	assert_almost_eq(Bus.get_value("present.comfort.vignette"), 0.5, 1e-6)
	Bus.set_value("guid.rate.pitch", 0.0)
	Bus.set_value("aero.q_dyn_pa", 15000.0)
	c.update_from_bus()
	assert_almost_eq(Bus.get_value("present.comfort.vignette"), 0.5, 1e-6)
	c.authentic = true
	c.horizon_aid = true
	c.update_from_bus()
	assert_almost_eq(Bus.get_value("present.comfort.vignette"), 0.0, 1e-9)
	assert_false(Bus.get_value("present.comfort.horizon"), "authentic mode disables every aid")
	c.authentic = false
	c.update_from_bus()
	assert_true(Bus.get_value("present.comfort.horizon"))
	assert_almost_eq(c.get_node("HorizonRing").global_transform.origin.length(), 0.0, 1e-6, "aids never move anything")


func test_controls_lock_above_interactive_rate() -> void:
	var sw: Node = add_child_autofree(TOGGLE.instantiate())
	sw.channel = "ctl.test"
	sw.set_position_index(0)
	SimClock.rate = 100.0
	assert_true(Bus.get_value("sys.controls_locked"))
	sw.actuate_far(1)
	assert_eq(Bus.get_value("ctl.test"), 0, "locked at 100x")
	SimClock.rate = 10.0
	assert_false(Bus.get_value("sys.controls_locked"))
	sw.actuate_far(1)
	assert_eq(Bus.get_value("ctl.test"), 1, "interactive at 10x")


func test_checklist_follows_procedure() -> void:
	var a: Node = add_child_autofree(ASSIST.new())
	a.load("res://assets/data/missions/gemini_4/procedures/prelaunch_power.json")
	assert_eq(Bus.get_value("present.checklist.step"), 1)
	assert_eq(Bus.get_value("present.checklist.next_control"), "MainBatt1")
	assert_true(str(Bus.get_value("present.checklist.text")).begins_with("MAIN BATT 1"))
	# Crew works the first three switches.
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.elec.main_batt_2", 1)
	Bus.set_value("ctl.elec.main_batt_3", 1)
	SimClock.advance(0.02)
	# Next is an expectation on bus voltage: not yet satisfied (no electrical system here).
	assert_eq(Bus.get_value("present.checklist.step"), 4)
	assert_eq(Bus.get_value("present.checklist.next_control"), "")
	assert_true(str(Bus.get_value("present.checklist.text")).begins_with("Verify"))
	Bus.set_value("elec.bus.main.volts", 28.0)
	Bus.set_value("elec.ind.main", true)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("present.checklist.next_control"), "SquibBatt1")
	assert_false(Bus.get_value("present.checklist.done"))
	a.enabled = false
	a._publish()
	assert_eq(Bus.get_value("present.checklist.next_control"), "", "assist off in authentic mode")
