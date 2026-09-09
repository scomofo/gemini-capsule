## Checklist-derived electrical procedures (ROADMAP M3D). Steps are taken
## in checklist order through bus channels only; nothing references the
## electrical node directly except to force a battery state.
extends GutTest

const ELECTRICAL := preload("res://src/systems/electrical.gd")

var _elec: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_elec = ELECTRICAL.new()
	add_child_autofree(_elec)


func _step(sec: float = 0.1) -> void:
	SimClock.advance(sec)


func _sw(channel: String, v: Variant) -> void:
	Bus.set_value(channel, v)


func test_prelaunch_power_up() -> void:
	# Pad: all breakers closed by default, batteries OFF: buses dead.
	_step()
	assert_almost_eq(Bus.get_value("elec.bus.main.volts"), 0.0, 1e-9)
	assert_false(Bus.get_value("elec.ind.main"))
	# MAIN BATT 1, 2, 3 - ON
	_sw("ctl.elec.main_batt_1", 1); _sw("ctl.elec.main_batt_2", 1); _sw("ctl.elec.main_batt_3", 1)
	_step()
	assert_gt(Bus.get_value("elec.bus.main.volts"), 27.0)
	assert_true(Bus.get_value("elec.ind.main"))
	# SQUIB BATT 1, 2 - ON
	_sw("ctl.elec.squib_batt_1", 1); _sw("ctl.elec.squib_batt_2", 1)
	_step()
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_true(Bus.get_value("elec.load.sequencer.powered"))
	# Loads without switches are live once the bus is.
	for l in ["instr", "att_ind", "suit_fan"]:
		assert_true(Bus.get_value("elec.load.%s.powered" % l), l)
	# Switched loads wait for their switch.
	assert_false(Bus.get_value("elec.load.ace.powered"))
	_sw("ctl.ace.power", 1)
	_step()
	assert_true(Bus.get_value("elec.load.ace.powered"))
	# Bus current is the sum of connected loads.
	assert_almost_eq(Bus.get_value("elec.bus.main.amps"), 4.0 + 1.5 + 2.0 + 3.0, 1e-6)


func test_pulled_breaker_kills_its_load_only() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.ace.power", 1)
	_step()
	assert_true(Bus.get_value("elec.load.ace.powered"))
	_sw("ctl.elec.cb.ace", false)
	_step()
	assert_false(Bus.get_value("elec.load.ace.powered"), "ACE breaker pulled")
	assert_true(Bus.get_value("elec.load.instr.powered"), "other loads unaffected")
	_sw("ctl.elec.cb.ace", true)
	_step()
	assert_true(Bus.get_value("elec.load.ace.powered"))


func test_bus_tie_powers_main_from_squib_batteries() -> void:
	_sw("ctl.elec.squib_batt_1", 1)
	_step()
	assert_false(Bus.get_value("elec.bus.main.powered"))
	_sw("ctl.elec.bus_tie", 1)
	_step()
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_almost_eq(Bus.get_value("elec.bus.main.volts"), Bus.get_value("elec.bus.common_control.volts"), 1e-9)


func test_voltage_sag_under_load_and_paralleling() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	for sw in ["ctl.ace.power", "ctl.elec.cabin_lights", "ctl.comp.on", "ctl.platform.on", "ctl.comms.uhf.on"]:
		_sw(sw, 1)
	_step()
	var v1: float = Bus.get_value("elec.bus.main.volts")
	# 25 A through 0.05 ohm sags 1.25 V from 28.6.
	assert_almost_eq(v1, 28.6 - 25.0 * 0.05, 1e-6)
	assert_false(Bus.get_value("elec.bus.main.undervolt"))
	_sw("ctl.elec.main_batt_2", 1); _sw("ctl.elec.main_batt_3", 1)
	_step()
	assert_gt(Bus.get_value("elec.bus.main.volts"), v1, "paralleling batteries reduces sag")


func test_battery_depletion_drops_voltage_then_bus() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_elec.charge_ah["main_batt_1"] = 40.0   # 10% remaining
	_step()
	assert_lt(Bus.get_value("elec.bus.main.volts"), 28.0)
	_elec.charge_ah["main_batt_1"] = 0.0
	_step()
	assert_almost_eq(Bus.get_value("elec.bus.main.volts"), 0.0, 1e-9)
	assert_false(Bus.get_value("elec.load.instr.powered"))


func test_meter_selector() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.elec.squib_batt_1", 1)
	_sw("ctl.ace.power", 1)
	_sw("ctl.elec.meter_sel", 0)   # MAIN
	_step()
	assert_almost_eq(Bus.get_value("elec.meter.volts"), Bus.get_value("elec.bus.main.volts"), 1e-9)
	assert_almost_eq(Bus.get_value("elec.meter.amps"), Bus.get_value("elec.bus.main.amps"), 1e-9)
	_sw("ctl.elec.meter_sel", 1)   # CCB
	_step()
	assert_almost_eq(Bus.get_value("elec.meter.volts"), Bus.get_value("elec.bus.common_control.volts"), 1e-9)
	_sw("ctl.elec.meter_sel", 2)   # BATT 1
	_step()
	assert_almost_eq(Bus.get_value("elec.meter.amps"), Bus.get_value("elec.source.main_batt_1.amps"), 1e-9)
	assert_gt(Bus.get_value("elec.meter.amps"), 0.0)
	_sw("ctl.elec.meter_sel", 3)   # BATT 2 (off line)
	_step()
	assert_almost_eq(Bus.get_value("elec.meter.amps"), 0.0, 1e-9)


func test_power_down() -> void:
	for sw in ["ctl.elec.main_batt_1", "ctl.elec.main_batt_2", "ctl.elec.main_batt_3",
			"ctl.elec.squib_batt_1", "ctl.elec.squib_batt_2", "ctl.ace.power", "ctl.elec.cabin_lights"]:
		_sw(sw, 1)
	_step()
	assert_true(Bus.get_value("elec.cabin_lights.on"))
	# Checklist: loads off, then batteries off.
	_sw("ctl.ace.power", 0); _sw("ctl.elec.cabin_lights", 0)
	_step()
	assert_false(Bus.get_value("elec.load.ace.powered"))
	assert_almost_eq(Bus.get_value("elec.bus.main.amps"), 1.5 + 2.0 + 3.0, 1e-6)
	for sw in ["ctl.elec.main_batt_1", "ctl.elec.main_batt_2", "ctl.elec.main_batt_3",
			"ctl.elec.squib_batt_1", "ctl.elec.squib_batt_2"]:
		_sw(sw, 0)
	_step()
	for l in _elec.load_ids():
		assert_false(Bus.get_value("elec.load.%s.powered" % l), l)
	assert_false(Bus.get_value("elec.ind.main"))
	assert_false(Bus.get_value("elec.ind.common_control"))
