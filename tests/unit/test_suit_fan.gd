## The centre panel SUIT FAN switch (SEDR 300 III: NO. 1 / OFF / NO. 1 & 2)
## and the overhead SUIT FANS 1 and 2 breakers that feed the two fans.
extends GutTest

const ELECTRICAL := preload("res://src/systems/electrical.gd")
const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")

var _elec: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_elec = ELECTRICAL.new()
	add_child_autofree(_elec)
	for i in range(1, 5):
		Bus.set_value("ctl.elec.main_batt_%d" % i, 1)


func _fans() -> Array:
	_elec.tick(0.0)
	return [Bus.get_value("elec.load.suit_fan.powered"), Bus.get_value("elec.load.suit_fan_2.powered")]


func test_the_selector_runs_one_or_both_fans() -> void:
	assert_eq(_fans(), [true, false], "an unpublished switch reads NO. 1, the flight plan's normal position")
	Bus.set_value("ctl.ecs.suit_fan", 0)
	assert_eq(_fans(), [false, false], "OFF")
	Bus.set_value("ctl.ecs.suit_fan", 1)
	assert_eq(_fans(), [true, false], "NO. 1")
	Bus.set_value("ctl.ecs.suit_fan", 2)
	assert_eq(_fans(), [true, true], "NO. 1 & 2")


func test_each_fan_has_its_own_breaker_and_the_disconnect_stops_both() -> void:
	Bus.set_value("ctl.ecs.suit_fan", 2)
	Bus.set_value("ctl.elec.cb.suit_fan_2", false)
	assert_eq(_fans(), [true, false], "SUIT FANS 2 open")
	Bus.set_value("ctl.elec.cb.suit_fan_2", true)
	Bus.set_value("ecs.equipment_disconnect", true)
	assert_eq(_fans(), [false, false], "O2 HI RATE equipment disconnect removes power from both fans")


func test_the_switch_stands_on_the_upper_bank_without_a_floating_caption() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var built := CockpitLayout.load_default().build(cabin)
	var sel: Node3D = built["SuitFanSel"]
	assert_almost_eq(sel.position.z, 0.064, 1e-6, "z_mm stands it off on the projecting bank")
	assert_null(sel.get_parent().get_node_or_null("SuitFanSelLabel"), "the bank art carries the legend")
	assert_eq(Bus.get_value("ctl.ecs.suit_fan"), 1, "starts at NO. 1")
	assert_true(built.has("CbSuitFan2"))
