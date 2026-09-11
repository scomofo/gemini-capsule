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
	# 25 A through the (tuned) 0.05 ohm sags 1.25 V from the open-circuit value.
	var src: Dictionary = _elec.config["sources"][0]
	assert_eq(src["id"], "main_batt_1")
	assert_almost_eq(v1, float(src["volts_oc"]) - 25.0 * float(src["r_int_ohm"]), 1e-6)
	assert_false(Bus.get_value("elec.bus.main.undervolt"))
	_sw("ctl.elec.main_batt_2", 1); _sw("ctl.elec.main_batt_3", 1)
	_step()
	assert_gt(Bus.get_value("elec.bus.main.volts"), v1, "paralleling batteries reduces sag")


func test_battery_depletion_drops_voltage_then_bus() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_elec.charge_ah["main_batt_1"] = 4.5   # 10% of 45 Ah remaining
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


# --- SC-4 source inventory (SC4_ELECTRICAL_EVIDENCE.md flight-derived targets) ---

func test_sc4_elec_01_source_inventory() -> void:
	# 4 x 45 Ah re-entry main, 3 x 15 Ah squib, 6 x 400 Ah adapter; no fuel cell.
	var families := {}
	for s in _elec.config["sources"]:
		var f: String = s["family"]
		families[f] = families.get(f, 0) + 1
		var expect_ah: int = {"reentry_main": 45, "squib": 15, "adapter": 400}[f]
		assert_eq(int(s["capacity_ah"]), expect_ah, s["id"])
		assert_between(float(s["volts_oc"]), 28.8, 29.9, s["id"] + " open-circuit range")
		assert_eq(s["bus"], "common_control" if f == "squib" else "main", s["id"])
	assert_eq(families, {"reentry_main": 4, "squib": 3, "adapter": 6})
	assert_false(families.has("fuel_cell"))
	var total := 0.0
	for s in _elec.config["sources"]:
		total += float(s["capacity_ah"])
	assert_almost_eq(total, 4 * 45.0 + 3 * 15.0 + 6 * 400.0, 1e-9)


func test_sc4_elec_02_adapter_batteries_leave_with_the_equipment_section() -> void:
	# In orbit the adapter batteries carry the Main Bus with the re-entry
	# batteries off line; after equipment-section separation they are gone
	# and the re-entry batteries must carry the remaining load.
	Bus.set_value("seq.config", "orbit")
	for i in range(1, 7):
		_sw("ctl.elec.adapter_batt_%d" % i, 1)
	_sw("ctl.ace.power", 1)
	_step()
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_gt(Bus.get_value("elec.source.adapter_batt_1.amps"), 0.0)
	assert_almost_eq(Bus.get_value("elec.source.main_batt_1.amps"), 0.0, 1e-9)
	Bus.set_value("seq.config", "retro")
	_step()
	assert_false(Bus.get_value("elec.bus.main.powered"), "adapter source gone, mains still off")
	assert_almost_eq(Bus.get_value("elec.source.adapter_batt_1.amps"), 0.0, 1e-9)
	for i in range(1, 5):
		_sw("ctl.elec.main_batt_%d" % i, 1)
	_step()
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_true(Bus.get_value("elec.load.ace.powered"))
	assert_gt(Bus.get_value("elec.source.main_batt_4.amps"), 0.0)
	Bus.set_value("seq.config", "reentry")
	_step()
	assert_true(Bus.get_value("elec.bus.main.powered"), "re-entry batteries carry re-entry and recovery")


func test_sc4_elec_03_squib_bus_isolated_from_main_loads() -> void:
	for i in range(1, 4):
		_sw("ctl.elec.squib_batt_%d" % i, 1)
	_sw("ctl.ace.power", 1)
	_step()
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_false(Bus.get_value("elec.bus.main.powered"), "no tie: squib batteries do not feed main loads")
	assert_false(Bus.get_value("elec.load.ace.powered"))
	assert_almost_eq(Bus.get_value("elec.bus.common_control.amps"), 0.5, 1e-9, "only the sequencer")


func test_sc4_elec_05_adapter_capacity_brackets_the_reported_margin() -> void:
	# 6 x 400 Ah less the mission report's 300-400 Ah remaining margin implies
	# a 20.4-21.5 A average main-bus load over 97.9 h. The tuned loads are
	# only plausible if that average lies between the essential (unswitched +
	# ACE + UHF) load and the everything-on load; the model must also carry
	# the essential load for the full mission without depleting.
	Bus.set_value("seq.config", "orbit")
	for i in range(1, 7):
		_sw("ctl.elec.adapter_batt_%d" % i, 1)
	_sw("ctl.ace.power", 1); _sw("ctl.comms.uhf.on", 1)
	_step()
	var essential: float = Bus.get_value("elec.bus.main.amps")
	for sw in ["ctl.comp.on", "ctl.platform.on", "ctl.elec.cabin_lights"]:
		_sw(sw, 1)
	_step()
	var everything: float = Bus.get_value("elec.bus.main.amps")
	var avg_lo := (2400.0 - 400.0) / 97.9
	var avg_hi := (2400.0 - 300.0) / 97.9
	assert_lt(essential, avg_lo, "essential load below the implied average")
	assert_gt(everything, avg_hi, "everything-on load above the implied average")
	assert_gt(2400.0 - essential * 97.9, 400.0, "essential profile never depletes the adapter batteries")
