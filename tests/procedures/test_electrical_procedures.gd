## Source-aware electrical procedure tests (ROADMAP M3D).
## S/C-4 battery inventory and crew switching topology follow SEDR 300 Vol I
## Section V; resistance/load tuning remains an explicit simulator model.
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


func _squibs_on() -> void:
	# SQUIB BATTERIES 1/2: UMB/OFF/ON; No.3: OFF/ON.
	_sw("ctl.elec.squib_batt_1", 2)
	_sw("ctl.elec.squib_batt_2", 2)
	_sw("ctl.elec.squib_batt_3", 1)


func _adapter_on() -> void:
	for c in ["sect1_pwr", "sect1_cntl", "stack_1a", "stack_1b", "stack_1c",
			"sect2_pwr", "sect2_cntl", "stack_2a", "stack_2b", "stack_2c"]:
		_sw("ctl.elec." + c, 1)


func test_prelaunch_power_up_through_sc4_adapter_controls() -> void:
	_step()
	assert_almost_eq(Bus.get_value("elec.bus.main.volts"), 0.0, 1e-9)
	_adapter_on()
	_step()
	assert_gt(Bus.get_value("elec.bus.main.volts"), 27.0)
	assert_true(Bus.get_value("elec.ind.main"))
	_squibs_on()
	_step()
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_true(Bus.get_value("elec.bus.oams_squib_1.powered"))
	assert_true(Bus.get_value("elec.bus.oams_squib_2.powered"))
	assert_true(Bus.get_value("elec.load.sequencer.powered"))
	for l in ["instr", "att_ind", "suit_fan"]:
		assert_true(Bus.get_value("elec.load.%s.powered" % l), l)
	assert_false(Bus.get_value("elec.load.ace.powered"))
	_sw("ctl.ace.power", 1)
	_step()
	assert_true(Bus.get_value("elec.load.ace.powered"))
	assert_almost_eq(Bus.get_value("elec.bus.main.amps"), 4.0 + 1.5 + 2.0 + 3.0, 1e-6)


func test_adapter_stack_requires_section_power_control_and_its_stack_switch() -> void:
	Bus.set_value("seq.config", "orbit")
	_sw("ctl.elec.sect1_pwr", 1)
	_sw("ctl.elec.sect1_cntl", 1)
	_step()
	assert_false(Bus.get_value("elec.bus.main.powered"), "no stack selected")
	_sw("ctl.elec.stack_1a", 1)
	_step()
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_gt(Bus.get_value("elec.source.adapter_batt_1.amps"), 0.0)
	_sw("ctl.elec.sect1_cntl", 0)
	_step()
	assert_false(Bus.get_value("elec.bus.main.powered"), "section CNTL opens its stacks")


func test_pulled_breaker_kills_its_load_only() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.ace.power", 1)
	_step()
	assert_true(Bus.get_value("elec.load.ace.powered"))
	_sw("ctl.elec.cb.ace", false)
	_step()
	assert_false(Bus.get_value("elec.load.ace.powered"))
	assert_true(Bus.get_value("elec.load.instr.powered"))
	_sw("ctl.elec.cb.ace", true)
	_step()
	assert_true(Bus.get_value("elec.load.ace.powered"))


func test_bus_ties_feed_oams_squib_buses_not_common_control() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_step()
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_false(Bus.get_value("elec.bus.oams_squib_1.powered"))
	assert_false(Bus.get_value("elec.bus.common_control.powered"))
	_sw("ctl.elec.bus_tie_1", 1)
	_step()
	assert_true(Bus.get_value("elec.bus.oams_squib_1.powered"), "BUS-TIE 1 supplies squib bus 1 from Main")
	assert_almost_eq(Bus.get_value("elec.bus.oams_squib_1.volts"), Bus.get_value("elec.bus.main.volts"), 1e-9)
	assert_false(Bus.get_value("elec.bus.common_control.powered"), "FAM topology does not tie Main directly to CCB")
	assert_false(Bus.get_value("elec.bus.oams_squib_2.powered"), "second squib bus has its own tie")


func test_voltage_sag_under_load_and_paralleling() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	for sw in ["ctl.ace.power", "ctl.elec.cabin_lights", "ctl.comp.on", "ctl.platform.on", "ctl.comms.uhf.on"]:
		_sw(sw, 1)
	_step()
	var v1: float = Bus.get_value("elec.bus.main.volts")
	var src: Dictionary = _elec.config["sources"][0]
	assert_eq(src["id"], "main_batt_1")
	assert_almost_eq(v1, float(src["volts_oc"]) - 25.0 * float(src["r_int_ohm"]), 1e-6)
	assert_false(Bus.get_value("elec.bus.main.undervolt"))
	_sw("ctl.elec.main_batt_2", 1)
	_sw("ctl.elec.main_batt_3", 1)
	_step()
	assert_gt(Bus.get_value("elec.bus.main.volts"), v1)


func test_battery_depletion_drops_voltage_then_bus() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_elec.charge_ah["main_batt_1"] = 4.5
	_step()
	assert_lt(Bus.get_value("elec.bus.main.volts"), 28.0)
	_elec.charge_ah["main_batt_1"] = 0.0
	_step()
	assert_almost_eq(Bus.get_value("elec.bus.main.volts"), 0.0, 1e-9)
	assert_false(Bus.get_value("elec.load.instr.powered"))


func test_sc4_meter_selector_and_main_battery_test_position() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_squibs_on()
	_sw("ctl.ace.power", 1)
	_sw("ctl.elec.meter_sel", 0)
	_step()
	assert_almost_eq(Bus.get_value("elec.meter.volts"), Bus.get_value("elec.bus.main.volts"), 1e-9)
	_sw("ctl.elec.meter_sel", 1)
	_step()
	assert_almost_eq(Bus.get_value("elec.meter.volts"), Bus.get_value("elec.bus.common_control.volts"), 1e-9)
	_sw("ctl.elec.meter_sel", 2)
	_step()
	assert_almost_eq(Bus.get_value("elec.meter.volts"), Bus.get_value("elec.bus.oams_squib_1.volts"), 1e-9)
	# FAM V 5-18: selector BT + one MAIN BATTERIES switch in TEST displays
	# that battery loaded voltage/current. Load resistance is explicitly estimated.
	_sw("ctl.elec.main_batt_1", 2)
	_sw("ctl.elec.meter_sel", 4)
	_step()
	assert_gt(Bus.get_value("elec.meter.volts"), 28.0)
	assert_almost_eq(float(Bus.get_value("elec.meter.amps")), 29.3 / 3.05, 1e-9)


func test_power_down() -> void:
	for i in range(1, 5):
		_sw("ctl.elec.main_batt_%d" % i, 1)
	_squibs_on()
	_sw("ctl.ace.power", 1)
	_sw("ctl.elec.cabin_lights", 1)
	_step()
	assert_true(Bus.get_value("elec.cabin_lights.on"))
	_sw("ctl.ace.power", 0)
	_sw("ctl.elec.cabin_lights", 0)
	_step()
	assert_false(Bus.get_value("elec.load.ace.powered"))
	for i in range(1, 5):
		_sw("ctl.elec.main_batt_%d" % i, 0)
	_sw("ctl.elec.squib_batt_1", 1) # OFF detent for UMB/OFF/ON
	_sw("ctl.elec.squib_batt_2", 1)
	_sw("ctl.elec.squib_batt_3", 0)
	_step()
	for l in _elec.load_ids():
		assert_false(Bus.get_value("elec.load.%s.powered" % l), l)
	assert_false(Bus.get_value("elec.ind.main"))
	assert_false(Bus.get_value("elec.ind.common_control"))


func test_sc4_elec_01_source_inventory_and_topology() -> void:
	var families := {}
	for s in _elec.config["sources"]:
		var f: String = s["family"]
		families[f] = families.get(f, 0) + 1
		var expect_ah: int = {"reentry_main": 45, "squib": 15, "adapter": 400}[f]
		assert_eq(int(s["capacity_ah"]), expect_ah, s["id"])
		assert_between(float(s["volts_oc"]), 28.8, 29.9, s["id"] + " open-circuit range")
	assert_eq(families, {"reentry_main": 4, "squib": 3, "adapter": 6})
	assert_false(families.has("fuel_cell"))
	assert_eq(_elec.config["buses"], ["main", "common_control", "oams_squib_1", "oams_squib_2"])
	assert_eq(_elec.config["sources"][4]["buses"], ["common_control", "oams_squib_1"], "squib 1 feeds CCB and OAMS squib 1")
	assert_eq(_elec.config["sources"][5]["buses"], ["common_control", "oams_squib_2"], "squib 2 feeds CCB and OAMS squib 2")
	assert_eq(_elec.config["ties"].size(), 2)
	assert_eq(_elec.config["ties"][0]["a"], "main")
	assert_eq(_elec.config["ties"][0]["b"], "oams_squib_1")
	var total := 0.0
	for s in _elec.config["sources"]:
		total += float(s["capacity_ah"])
	assert_almost_eq(total, 4 * 45.0 + 3 * 15.0 + 6 * 400.0, 1e-9)


func test_sc4_elec_02_adapter_batteries_leave_with_equipment_section() -> void:
	Bus.set_value("seq.config", "orbit")
	_adapter_on()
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
	assert_true(Bus.get_value("elec.bus.main.powered"))


func test_sc4_elec_03_squib_and_main_loads_stay_isolated_without_bus_tie() -> void:
	_squibs_on()
	_sw("ctl.ace.power", 1)
	_step()
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_true(Bus.get_value("elec.bus.oams_squib_1.powered"))
	assert_true(Bus.get_value("elec.bus.oams_squib_2.powered"))
	assert_false(Bus.get_value("elec.bus.main.powered"))
	assert_false(Bus.get_value("elec.load.ace.powered"))
	assert_almost_eq(Bus.get_value("elec.bus.common_control.amps"), 0.5, 1e-9)


func test_sc4_elec_05_adapter_capacity_brackets_reported_margin() -> void:
	Bus.set_value("seq.config", "orbit")
	_adapter_on()
	_sw("ctl.ace.power", 1)
	_sw("ctl.comms.uhf.on", 1)
	_step()
	var essential: float = Bus.get_value("elec.bus.main.amps")
	for sw in ["ctl.comp.on", "ctl.platform.on", "ctl.elec.cabin_lights"]:
		_sw(sw, 1)
	_step()
	var everything: float = Bus.get_value("elec.bus.main.amps")
	var avg_lo := (2400.0 - 400.0) / 97.9
	var avg_hi := (2400.0 - 300.0) / 97.9
	assert_lt(essential, avg_lo)
	assert_gt(everything, avg_hi)
	assert_gt(2400.0 - essential * 97.9, 400.0)


func test_ground_power_umb_selection_and_battery_conservation() -> void:
	Bus.set_value("mission.phase", "prelaunch")
	SimClock.get_seconds = -10.0
	_sw("ctl.ground.external_power", true)
	var before: Dictionary = _elec.charge_ah.duplicate()
	_elec.tick(1.0)
	for bus in ["main", "common_control", "oams_squib_1", "oams_squib_2"]:
		assert_true(Bus.get_value("elec.bus.%s.powered" % bus), bus)
	assert_gt(Bus.get_value("elec.external.amps"), 0.0)
	assert_eq(_elec.charge_ah, before, "AGE conserves disconnected batteries")
	_sw("ctl.elec.squib_batt_1", 1) # OFF
	_elec.tick(0.0)
	assert_false(Bus.get_value("elec.bus.oams_squib_1.powered"))
	assert_true(Bus.get_value("elec.bus.oams_squib_2.powered"))
	_sw("ctl.elec.squib_batt_1", 2) # ON uses battery, not AGE
	_elec.tick(0.0)
	assert_true(Bus.get_value("elec.bus.oams_squib_1.powered"))
	_sw("ctl.ground.external_power", false)
	_elec.tick(0.0)
	assert_false(Bus.get_value("elec.bus.main.powered"))
	assert_true(Bus.get_value("elec.bus.oams_squib_1.powered"))


func test_ground_disconnect_boundary_and_flight_inhibition() -> void:
	Bus.set_value("mission.phase", "prelaunch")
	_sw("ctl.ground.external_power", true)
	for get_s in [-2.901, -2.9, 0.0]:
		SimClock.get_seconds = get_s
		_elec.tick(0.0)
		assert_eq(Bus.get_value("elec.external.connected"), get_s < -2.9)
		assert_eq(Bus.get_value("elec.bus.main.powered"), get_s < -2.9)
	SimClock.get_seconds = -10.0
	Bus.set_value("mission.phase", "orbit_coast")
	_elec.tick(0.0)
	assert_false(Bus.get_value("elec.external.connected"), "flight cannot reconnect AGE")
	assert_eq(Bus.get_value("elec.external.amps"), 0.0)


func test_adapter_diodes_block_reverse_current_and_conserve_network_current() -> void:
	_adapter_on()
	_elec.charge_ah["adapter_batt_1"] = 40.0
	_elec.tick(1.0)
	assert_almost_eq(Bus.get_value("elec.source.adapter_batt_1.amps"), 0.0, 1e-9)
	assert_eq(_elec.charge_ah["adapter_batt_1"], 40.0)
	var total := 0.0
	for i in range(2, 7):
		total += float(Bus.get_value("elec.source.adapter_batt_%d.amps" % i))
	assert_almost_eq(total, float(Bus.get_value("elec.bus.main.amps")), 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.bus.main.volts")), 29.3 - 6.5 * 0.03 / 5.0, 1e-9)


func test_squib_common_control_diodes_isolate_weak_battery() -> void:
	_squibs_on()
	_elec.charge_ah["squib_batt_1"] = 1.5
	_elec.tick(1.0)
	assert_almost_eq(Bus.get_value("elec.source.squib_batt_1.amps"), 0.0, 1e-9)
	assert_eq(_elec.charge_ah["squib_batt_1"], 1.5)
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_false(Bus.get_value("elec.bus.oams_squib_1.powered"), "unprotected separate output retains weak voltage")
	assert_almost_eq(float(Bus.get_value("elec.source.squib_batt_2.amps")) + float(Bus.get_value("elec.source.squib_batt_3.amps")), 0.5, 1e-9)


func test_reverse_current_does_not_recharge_primary_main_battery() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.elec.main_batt_2", 1)
	_elec.charge_ah["main_batt_1"] = 4.5
	_elec.tick(1.0)
	assert_lt(Bus.get_value("elec.source.main_batt_1.amps"), 0.0, "no invented main-battery diode")
	assert_eq(_elec.charge_ah["main_batt_1"], 4.5, "reverse current cannot create usable capacity")


func test_tied_external_outputs_are_counted_once_and_off_keeps_bus_tie_path() -> void:
	Bus.set_value("mission.phase", "prelaunch")
	SimClock.get_seconds = -10.0
	_sw("ctl.ground.external_power", true)
	_elec.tick(0.0)
	var voltage: float = Bus.get_value("elec.bus.main.volts")
	var amps: float = Bus.get_value("elec.external.amps")
	_sw("ctl.elec.bus_tie_1", 1)
	_sw("ctl.elec.bus_tie_2", 1)
	_elec.tick(0.0)
	assert_almost_eq(float(Bus.get_value("elec.bus.main.volts")), voltage, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.external.amps")), amps, 1e-9)
	_sw("ctl.elec.squib_batt_1", 1)
	_elec.tick(0.0)
	assert_true(Bus.get_value("elec.bus.oams_squib_1.powered"), "OFF removes UMB feed, not the separate bus tie")
	_sw("ctl.elec.bus_tie_1", 0)
	_elec.tick(0.0)
	assert_false(Bus.get_value("elec.bus.oams_squib_1.powered"))


func test_battery_test_load_consumes_charge_without_powering_main_bus() -> void:
	_sw("ctl.elec.main_batt_1", 2)
	_sw("ctl.elec.meter_sel", 4)
	var charge: float = _elec.charge_ah["main_batt_1"]
	_elec.tick(3.6)
	var amps := 29.3 / 3.05
	assert_almost_eq(float(Bus.get_value("elec.test.amps")), amps, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.meter.volts")), amps * 3.0, 1e-9)
	assert_almost_eq(float(_elec.charge_ah["main_batt_1"]), charge - amps * 0.001, 1e-9)
	assert_false(Bus.get_value("elec.bus.main.powered"))
	assert_almost_eq(float(Bus.get_value("elec.source.main_batt_1.amps")), amps, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.test.watts")), amps * amps * 3.0, 1e-9)
	_sw("ctl.elec.meter_sel", 0)
	_elec.tick(0.0)
	assert_almost_eq(float(Bus.get_value("elec.test.amps")), amps, 1e-9, "selector does not switch the load")
	assert_eq(Bus.get_value("elec.meter.volts"), 0.0)
	_sw("ctl.elec.main_batt_1", 0)
	_elec.tick(0.0)
	assert_eq(Bus.get_value("elec.test.amps"), 0.0)
	assert_eq(Bus.get_value("elec.test.selected"), [])


func test_multiple_test_contacts_share_one_resistor() -> void:
	_sw("ctl.elec.main_batt_1", 2)
	_sw("ctl.elec.main_batt_2", 2)
	_elec.tick(0.0)
	var amps := 29.3 / 3.025
	assert_almost_eq(float(Bus.get_value("elec.test.amps")), amps, 1e-9)
	for id in ["main_batt_1", "main_batt_2"]:
		assert_almost_eq(float(Bus.get_value("elec.source.%s.amps" % id)), amps / 2.0, 1e-9)
	assert_eq(Bus.get_value("elec.test.selected"), ["main_batt_1", "main_batt_2"])
	assert_false(Bus.get_value("elec.bus.main.powered"))


func test_test_load_is_independent_of_flight_loads_and_depletion_clears_readout() -> void:
	_sw("ctl.elec.main_batt_1", 2)
	_sw("ctl.elec.main_batt_2", 1)
	_sw("ctl.elec.meter_sel", 4)
	_elec.tick(0.0)
	var amps: float = Bus.get_value("elec.test.amps")
	_sw("ctl.ace.power", 1)
	_elec.tick(0.0)
	assert_almost_eq(float(Bus.get_value("elec.test.amps")), amps, 1e-9)
	assert_true(Bus.get_value("elec.bus.main.powered"))
	_elec.charge_ah["main_batt_1"] = 4.5
	_elec.tick(0.0)
	assert_lt(float(Bus.get_value("elec.test.amps")), amps)
	_elec.charge_ah["main_batt_1"] = 0.0
	_elec.tick(0.0)
	assert_eq(Bus.get_value("elec.meter.amps"), 0.0)
	assert_eq(Bus.get_value("elec.meter.volts"), 0.0)
	assert_true(Bus.get_value("elec.bus.main.powered"))


func test_invalid_test_load_is_flagged_and_does_not_drain_charge() -> void:
	_sw("ctl.elec.main_batt_1", 2)
	_sw("ctl.elec.meter_sel", 4)
	var charge: Dictionary = _elec.charge_ah.duplicate()
	for resistance in [0.0, -1.0, INF, NAN]:
		_elec.config["battery_test"]["load_ohm"] = resistance
		_elec.tick(1.0)
		assert_false(Bus.get_value("elec.test.model_valid"))
		assert_eq(Bus.get_value("elec.meter.amps"), 0.0)
		assert_eq(_elec.charge_ah, charge)
