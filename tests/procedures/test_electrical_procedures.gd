## Source-aware electrical procedure tests (ROADMAP M3D).
## S/C-4 battery inventory and crew switching topology follow SEDR 300 Vol I
## Section V; resistance/load tuning remains an explicit simulator model.
extends GutTest

const ELECTRICAL := preload("res://src/systems/electrical.gd")
## Main-bus current with no crew action: ATT IND 1.5, instrument lighting 1.6
## plus attitude-indicator lighting 0.4, suit fan 1 3.0 and the cabin fan
## 1.5 A (all estimated). The common-control sequencer adds 0.5 A.
const BASE_MAIN_AMPS := 8.0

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
	for l in ["instr", "att_ind_light", "att_ind", "suit_fan", "cabin_fan"]:
		assert_true(Bus.get_value("elec.load.%s.powered" % l), l)
	assert_false(Bus.get_value("elec.load.ace.powered"))
	_sw("ctl.ctlpwr.oams", 1)
	_step()
	assert_true(Bus.get_value("elec.load.ace.powered"))
	# Instrument lighting is 1.6 A plus the 0.4 A attitude-indicator lighting;
	# the cabin fan (1.5 A) runs with the suit fan (3.0 A).
	assert_almost_eq(Bus.get_value("elec.bus.main.amps"), 4.0 + 1.5 + 1.6 + 0.4 + 3.0 + 1.5, 1e-6)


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
	_sw("ctl.ctlpwr.oams", 1)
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
	for sw in ["ctl.ctlpwr.oams", "ctl.elec.cabin_lights", "ctl.comp.on", "ctl.platform.mode", "ctl.comms.uhf.on"]:
		_sw(sw, 1)
	_step()
	var v1: float = Bus.get_value("elec.bus.main.volts")
	var src: Dictionary = _elec.config["sources"][0]
	assert_eq(src["id"], "main_batt_1")
	assert_almost_eq(v1, float(src["volts_oc"]) - (25.0 + 1.5) * float(src["r_int_ohm"]), 1e-6, "25 A plus the 1.5 A cabin fan")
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
	_sw("ctl.ctlpwr.oams", 1)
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


func test_sc4_voltmeter_and_ammeter_have_separate_selectors() -> void:
	# SEDR 300 V 5-7: on S/C 3 and 4 the voltmeter and ammeter each have
	# their own selector. The ammeter stays on BT while the voltmeter moves.
	_sw("ctl.elec.main_batt_1", 2)
	_squibs_on()
	_sw("ctl.elec.meter_sel", 1)
	_sw("ctl.elec.amp_sel", 4)
	_step()
	assert_almost_eq(Bus.get_value("elec.meter.volts"), Bus.get_value("elec.bus.common_control.volts"), 1e-9,
		"voltmeter follows its own selector")
	assert_almost_eq(float(Bus.get_value("elec.meter.amps")), float(Bus.get_value("elec.test.amps")), 1e-9,
		"ammeter stays on BT")


func test_power_down() -> void:
	for i in range(1, 5):
		_sw("ctl.elec.main_batt_%d" % i, 1)
	_squibs_on()
	_sw("ctl.ctlpwr.oams", 1)
	_sw("ctl.elec.cabin_lights", 1)
	_step()
	assert_true(Bus.get_value("elec.cabin_lights.on"))
	_sw("ctl.ctlpwr.oams", 0)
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
	_sw("ctl.ctlpwr.oams", 1)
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
	_sw("ctl.ctlpwr.oams", 1)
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
	_sw("ctl.ctlpwr.oams", 1)
	_sw("ctl.comms.uhf.on", 1)
	_step()
	var essential: float = Bus.get_value("elec.bus.main.amps")
	for sw in ["ctl.comp.on", "ctl.platform.mode", "ctl.elec.cabin_lights"]:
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
	assert_almost_eq(float(Bus.get_value("elec.bus.main.volts")), 29.3 - BASE_MAIN_AMPS * 0.03 / 5.0, 1e-9)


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
	_sw("ctl.ctlpwr.oams", 1)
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


func test_synthetic_overload_trips_only_its_branch_and_accounts_one_step() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.ctlpwr.oams", 1)
	_sw("ctl.elec.protection_enabled", true)
	_sw("ctl.elec.fault.ace.extra_amps", 10.0)
	var charge: float = _elec.charge_ah["main_batt_1"]
	_elec.tick(0.02)
	assert_false(Bus.get_value("ctl.elec.cb.ace"))
	assert_false(Bus.get_value("elec.load.ace.powered"))
	assert_true(Bus.get_value("elec.load.instr.powered"))
	assert_eq(Bus.get_value("elec.load.ace.demand_amps"), 0.0)
	assert_almost_eq(float(_elec.charge_ah["main_batt_1"]), charge - (BASE_MAIN_AMPS + 14.0) * 0.02 / 3600.0, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.source.main_batt_1.amps")), BASE_MAIN_AMPS, 1e-9)


func test_overload_fault_requires_opt_in_protection_and_energized_branch() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.ctlpwr.oams", 1)
	_elec.tick(0.0)
	var normal: float = Bus.get_value("elec.bus.main.volts")
	_sw("ctl.elec.fault.ace.extra_amps", 10.0)
	_elec.tick(0.02)
	assert_true(_elec._closed("ctl.elec.cb.ace"), "no protection by default")
	assert_lt(float(Bus.get_value("elec.bus.main.volts")), normal)
	_sw("ctl.elec.protection_enabled", true)
	_sw("ctl.ctlpwr.oams", 0)
	_elec.tick(0.02)
	assert_true(_elec._closed("ctl.elec.cb.ace"), "switched-off branch does not trip")
	_sw("ctl.ctlpwr.oams", 1)
	_sw("ctl.elec.main_batt_1", 0)
	_elec.tick(0.02)
	assert_true(_elec._closed("ctl.elec.cb.ace"), "unenergized branch does not trip")


func test_trip_moves_handle_and_persistent_fault_retrips_after_reset() -> void:
	var breaker = preload("res://scenes/controls/circuit_breaker.tscn").instantiate()
	breaker.channel = "ctl.elec.cb.ace"
	add_child_autofree(breaker)
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.ctlpwr.oams", 1)
	_sw("ctl.elec.protection_enabled", true)
	_sw("ctl.elec.fault.ace.extra_amps", 10.0)
	_elec.tick(0.02)
	assert_false(breaker.closed)
	assert_almost_eq(breaker.get_node("Stem").position.z, 0.010, 1e-6)
	breaker.set_closed(true)
	_elec.tick(0.0)
	assert_true(breaker.closed, "publication must not consume a pending trip")
	_elec.tick(0.02)
	assert_false(breaker.closed, "persistent fault trips again on a real step")
	_sw("ctl.elec.fault.ace.extra_amps", 0.0)
	_elec.tick(0.02)
	assert_false(breaker.closed, "clearing the fault does not auto-close")
	breaker.set_closed(true)
	_elec.tick(0.02)
	assert_true(breaker.closed)
	assert_true(Bus.get_value("elec.load.ace.powered"))


func test_threshold_boundary_and_unspecified_rating_remain_closed() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.ctlpwr.oams", 1)
	_sw("ctl.elec.protection_enabled", true)
	_sw("ctl.elec.fault.ace.extra_amps", 3.5) # 4 + 3.5 = fixture rating
	_elec.tick(0.02)
	assert_true(_elec._closed("ctl.elec.cb.ace"))
	_elec.config["protection"]["ratings_amps"].erase("ace")
	_sw("ctl.elec.fault.ace.extra_amps", 10.0)
	_elec.tick(0.02)
	assert_true(_elec._closed("ctl.elec.cb.ace"), "unknown rating is not fabricated")


func test_unpowered_bus_reports_demand_but_no_delivered_current() -> void:
	_sw("ctl.elec.meter_sel", 0)
	_elec.tick(0.0)
	assert_eq(Bus.get_value("elec.bus.main.amps"), 0.0)
	assert_eq(Bus.get_value("elec.meter.amps"), 0.0)
	assert_almost_eq(float(Bus.get_value("elec.bus.main.demand_amps")), BASE_MAIN_AMPS, 1e-9)
	assert_eq(Bus.get_value("elec.load.instr.amps"), 0.0)
	assert_almost_eq(float(Bus.get_value("elec.load.instr.demand_amps")), 1.6, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.load.att_ind_light.demand_amps")), 0.4, 1e-9)


func test_collapsed_bus_conserves_current_and_charge() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.ctlpwr.oams", 1)
	_sw("ctl.elec.fault.ace.extra_amps", 100.0)
	_elec.config["sources"][0]["r_int_ohm"] = 1.0 # synthetic weak source
	var charge: float = _elec.charge_ah["main_batt_1"]
	_elec.tick(0.02)
	assert_eq(Bus.get_value("elec.bus.main.volts"), 0.0)
	assert_almost_eq(float(Bus.get_value("elec.bus.main.amps")), 29.3, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.bus.main.demand_amps")), 104.0 + BASE_MAIN_AMPS, 1e-9)
	var total := 0.0
	for load in _elec.config["loads"]:
		if load["bus"] == "main":
			total += float(Bus.get_value("elec.load.%s.amps" % load["id"]))
	assert_almost_eq(total, float(Bus.get_value("elec.source.main_batt_1.amps")), 1e-9)
	assert_almost_eq(float(_elec.charge_ah["main_batt_1"]), charge - 29.3 * 0.02 / 3600.0, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.load.ace.amps")), 104.0 * 29.3 / (104.0 + BASE_MAIN_AMPS), 1e-9)
	assert_false(Bus.get_value("elec.load.ace.powered"), "current at collapse does not imply operating voltage")


func test_collapse_trip_uses_delivered_current_then_bus_recovers() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.ctlpwr.oams", 1)
	_sw("ctl.elec.protection_enabled", true)
	_sw("ctl.elec.fault.ace.extra_amps", 100.0)
	# 0.8 ohm: weak enough to collapse under the fault, strong enough that the
	# 8 A base load recovers above the 22 V minimum once ACE trips.
	_elec.config["sources"][0]["r_int_ohm"] = 0.8
	_elec.tick(0.02)
	assert_false(Bus.get_value("ctl.elec.cb.ace"))
	assert_eq(Bus.get_value("elec.load.ace.amps"), 0.0)
	assert_true(Bus.get_value("elec.load.instr.powered"))
	assert_almost_eq(float(Bus.get_value("elec.bus.main.volts")), 29.3 - BASE_MAIN_AMPS * 0.8, 1e-9)
	# Demand alone cannot trip a branch whose source supplies less than rating.
	_sw("ctl.elec.cb.ace", true)
	_elec.config["sources"][0]["r_int_ohm"] = 10.0
	_elec.tick(0.02)
	assert_true(_elec._closed("ctl.elec.cb.ace"))
	assert_lt(float(Bus.get_value("elec.load.ace.amps")), 7.5)


func test_tied_buses_count_delivered_current_once() -> void:
	_sw("ctl.elec.main_batt_1", 1)
	_sw("ctl.elec.bus_tie_1", 1)
	_sw("ctl.elec.bus_tie_2", 1)
	_elec.tick(0.0)
	var indicated := 0.0
	for bus in ["main", "oams_squib_1", "oams_squib_2"]:
		indicated += float(Bus.get_value("elec.bus.%s.amps" % bus))
	assert_almost_eq(indicated, float(Bus.get_value("elec.source.main_batt_1.amps")), 1e-9)
	assert_almost_eq(indicated, BASE_MAIN_AMPS, 1e-9)


func _squib_test_load(amps: float) -> void:
	_elec.config["loads"].append({"id": "squib_fixture", "bus": "oams_squib_1",
		"breaker": "ctl.elec.cb.squib_fixture", "switch": "", "amps": amps})
	_sw("ctl.elec.squib_batt_1", 2)
	_sw("ctl.elec.squib_batt_2", 1)
	_sw("ctl.elec.squib_batt_3", 0)


func test_one_squib_battery_has_one_shared_internal_resistance() -> void:
	_squib_test_load(10.0)
	var charge: float = _elec.charge_ah["squib_batt_1"]
	_elec.tick(0.02)
	assert_true(Bus.get_value("elec.network.valid"))
	for bus in ["oams_squib_1", "common_control"]:
		assert_almost_eq(float(Bus.get_value("elec.bus.%s.volts" % bus)), 29.3 - 10.5 * 0.08, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.source.squib_batt_1.amps")), 10.5, 1e-9)
	assert_almost_eq(float(_elec.charge_ah["squib_batt_1"]), charge - 10.5 * 0.02 / 3600.0, 1e-9)
	_sw("ctl.elec.cb.squib_fixture", false)
	_elec.tick(0.0)
	assert_almost_eq(float(Bus.get_value("elec.bus.common_control.volts")), 29.3 - 0.5 * 0.08, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.bus.oams_squib_1.volts")), 29.3 - 0.5 * 0.08, 1e-9)


func test_common_control_diode_blocks_backfeed_into_loaded_squib_bus() -> void:
	_squib_test_load(10.0)
	_sw("ctl.elec.squib_batt_3", 1)
	_elec.tick(0.0)
	assert_true(Bus.get_value("elec.network.valid"))
	assert_almost_eq(float(Bus.get_value("elec.bus.oams_squib_1.volts")), 28.5, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.bus.common_control.volts")), 29.26, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.source.squib_batt_1.amps")), 10.0, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.source.squib_batt_3.amps")), 0.5, 1e-9)
	_sw("ctl.elec.squib_batt_1", 1)
	_elec.tick(0.0)
	assert_eq(Bus.get_value("elec.bus.oams_squib_1.volts"), 0.0)
	assert_true(Bus.get_value("elec.bus.common_control.powered"))


func test_bus_ties_do_not_duplicate_shared_source_conductance() -> void:
	_sw("ctl.elec.squib_batt_1", 2)
	_sw("ctl.elec.squib_batt_2", 2)
	_sw("ctl.elec.bus_tie_1", 1)
	_sw("ctl.elec.bus_tie_2", 1)
	_elec.tick(0.0)
	assert_true(Bus.get_value("elec.network.valid"))
	for bus in _elec.config["buses"]:
		assert_almost_eq(float(Bus.get_value("elec.bus.%s.volts" % bus)), 29.3 - (BASE_MAIN_AMPS + 0.5) * 0.04, 1e-9)
	for id in ["squib_batt_1", "squib_batt_2"]:
		assert_almost_eq(float(Bus.get_value("elec.source.%s.amps" % id)), (BASE_MAIN_AMPS + 0.5) / 2.0, 1e-9)


func test_shared_source_collapse_conserves_total_available_current() -> void:
	_squib_test_load(400.0)
	_elec.tick(0.0)
	assert_true(Bus.get_value("elec.network.valid"))
	assert_eq(Bus.get_value("elec.bus.common_control.volts"), 0.0)
	assert_eq(Bus.get_value("elec.bus.oams_squib_1.volts"), 0.0)
	var delivered := float(Bus.get_value("elec.load.sequencer.amps")) + float(Bus.get_value("elec.load.squib_fixture.amps"))
	assert_almost_eq(delivered, 29.3 / 0.08, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.source.squib_batt_1.amps")), delivered, 1e-9)


func test_empty_squib_keeps_selected_terminal_path_without_supplying_or_absorbing() -> void:
	for number in [1, 2]:
		_sw("ctl.elec.squib_batt_%d" % number, 2)
		_elec.charge_ah["squib_batt_%d" % number] = 0.0
	_sw("ctl.elec.main_batt_1", 1)
	for mask in range(4):
		_sw("ctl.elec.bus_tie_1", 1 if mask & 1 else 0)
		_sw("ctl.elec.bus_tie_2", 1 if mask & 2 else 0)
		_elec.tick(0.0)
		assert_true(Bus.get_value("elec.network.valid"))
		assert_eq(Bus.get_value("elec.bus.common_control.powered"), mask != 0)
		assert_almost_eq(float(Bus.get_value("elec.source.main_batt_1.amps")), BASE_MAIN_AMPS + 0.5 if mask != 0 else BASE_MAIN_AMPS, 1e-8)
		for number in [1, 2]:
			assert_eq(Bus.get_value("elec.source.squib_batt_%d.amps" % number), 0.0)
			assert_eq(_elec.charge_ah["squib_batt_%d" % number], 0.0)
	# OFF removes the selected paths even while the bus ties remain closed.
	_sw("ctl.elec.squib_batt_1", 1)
	_sw("ctl.elec.squib_batt_2", 1)
	_elec.tick(0.0)
	assert_false(Bus.get_value("elec.bus.common_control.powered"))


func test_empty_sources_cannot_energize_any_bus_or_backfeed_from_common_control() -> void:
	_squibs_on()
	for source in _elec.config["sources"]:
		_elec.charge_ah[source.id] = 0.0
	_elec.tick(0.1)
	assert_true(Bus.get_value("elec.network.valid"))
	for bus in _elec.config["buses"]:
		assert_eq(Bus.get_value("elec.bus.%s.volts" % bus), 0.0)
	_elec.charge_ah["squib_batt_3"] = 15.0
	_elec.tick(0.1)
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	for number in [1, 2]:
		assert_eq(Bus.get_value("elec.bus.oams_squib_%d.volts" % number), 0.0)
		assert_eq(_elec.charge_ah["squib_batt_%d" % number], 0.0)


func test_squib_switch_and_tie_matrix_conserves_network_current() -> void:
	_squib_test_load(8.0)
	_sw("ctl.elec.main_batt_1", 1)
	for mask in range(32):
		_sw("ctl.elec.squib_batt_1", 2 if mask & 1 else 1)
		_sw("ctl.elec.squib_batt_2", 2 if mask & 2 else 1)
		_sw("ctl.elec.squib_batt_3", 1 if mask & 4 else 0)
		_sw("ctl.elec.bus_tie_1", 1 if mask & 8 else 0)
		_sw("ctl.elec.bus_tie_2", 1 if mask & 16 else 0)
		_elec.tick(0.0)
		assert_true(Bus.get_value("elec.network.valid"), "switch mask %d" % mask)
		var supplied := 0.0
		var delivered := 0.0
		for source in _elec.config["sources"]:
			supplied += float(Bus.get_value("elec.source.%s.amps" % source["id"]))
		for load in _elec.config["loads"]:
			delivered += float(Bus.get_value("elec.load.%s.amps" % load["id"]))
		assert_almost_eq(supplied, delivered, 1e-8, "switch mask %d" % mask)
		if mask & 1:
			assert_almost_eq(float(Bus.get_value("elec.bus.oams_squib_1.volts")), 29.3 - 0.08 * float(Bus.get_value("elec.source.squib_batt_1.amps")), 1e-8)
