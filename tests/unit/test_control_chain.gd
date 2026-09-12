## M1 acceptance: toggle switch -> electrical bus -> lamp, end to end through
## the signal bus with no direct references between the three.
extends GutTest

const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")
const LAMP := preload("res://scenes/instruments/lamp.tscn")
const ELECTRICAL := preload("res://src/systems/electrical.gd")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func test_toggle_publishes_position() -> void:
	var sw := TOGGLE.instantiate()
	sw.channel = "ctl.test.sw"
	add_child_autofree(sw)
	assert_eq(Bus.get_value("ctl.test.sw"), 0)
	sw.actuate(1)
	assert_eq(Bus.get_value("ctl.test.sw"), 1)
	sw.actuate(1)
	assert_eq(Bus.get_value("ctl.test.sw"), 1, "clamps at top position")
	sw.actuate(-1)
	assert_eq(Bus.get_value("ctl.test.sw"), 0)
	sw.actuate(0)
	assert_eq(Bus.get_value("ctl.test.sw"), 1, "far-field click cycles")
	assert_almost_eq(sw.get_node("Lever").rotation.x, deg_to_rad(-sw.throw_deg), 1e-6)


func test_switch_to_bus_to_lamp() -> void:
	add_child_autofree(ELECTRICAL.new())
	var sw := TOGGLE.instantiate()
	sw.channel = "ctl.elec.main_batt_1"
	add_child_autofree(sw)
	var lamp := LAMP.instantiate()
	lamp.channel = "elec.ind.main"
	add_child_autofree(lamp)

	SimClock.advance(0.1)
	assert_almost_eq(Bus.get_value("elec.bus.main.volts"), 0.0, 1e-9)
	assert_false(lamp.lit)

	sw.actuate(1)
	SimClock.advance(0.1)
	assert_gt(Bus.get_value("elec.bus.main.volts"), 27.0)
	assert_true(lamp.lit)

	sw.actuate(-1)
	SimClock.advance(0.1)
	assert_false(lamp.lit)


func test_bus_tie_feeds_dead_bus() -> void:
	# Both values here are source-backed positions, not booleans. SQUIB BATT is
	# a three-position switch, UMB|OFF|ON, so ON is 2 and the 1 this test used
	# to send is OFF - it was asserting a dead bus stayed dead. The single
	# ctl.elec.bus_tie became bus_tie_1 and bus_tie_2 when the squib buses were
	# split, so the old channel now reaches nothing at all.
	add_child_autofree(ELECTRICAL.new())
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	SimClock.advance(0.1)
	assert_false(Bus.get_value("elec.ind.main"), "squib bus alone does not feed main")
	Bus.set_value("ctl.elec.bus_tie_1", 1)
	SimClock.advance(0.1)
	assert_true(Bus.get_value("elec.ind.main"), "tie 1 joins oams_squib_1 to main")


func test_cabin_lights_need_bus_power() -> void:
	add_child_autofree(ELECTRICAL.new())
	Bus.set_value("ctl.elec.cabin_lights", 1)
	SimClock.advance(0.1)
	assert_false(Bus.get_value("elec.cabin_lights.on"))
	Bus.set_value("ctl.elec.main_batt_1", 1)
	SimClock.advance(0.1)
	assert_true(Bus.get_value("elec.cabin_lights.on"))


func test_lamp_threshold_on_numeric_channel() -> void:
	var lamp := LAMP.instantiate()
	lamp.channel = "x"
	lamp.threshold = 20.0
	add_child_autofree(lamp)
	Bus.set_value("x", 5.0)
	assert_false(lamp.lit)
	Bus.set_value("x", 28.0)
	assert_true(lamp.lit)
