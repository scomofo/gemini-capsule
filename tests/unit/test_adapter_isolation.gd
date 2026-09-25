## Real separation controls must remove adapter services before structure.
extends GutTest

var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = SimRuntime.build(self)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	autofree(rt.cabin)
	for node in rt.systems.values():
		autofree(node)
	rt.sequencer.start("orbit_coast")
	for id in ["Sect1Pwr", "Sect1Cntl", "Sect2Pwr", "Sect2Cntl",
			"Stack1A", "Stack1B", "Stack1C", "Stack2A", "Stack2B", "Stack2C", "CtlPwrOams"]:
		rt.controls[id].set_position_index(1)
	rt.controls["SquibBatt1"].set_position_index(2)
	rt.controls["RetroPowerArm"].set_position_index(1)
	rt.controls["AttControl"].set_position_index(rt.controls["AttControl"].position_of_value(0)) # DIRECT
	SimClock.advance(0.06)
	assert_eq(rt.sequencer.phase, "retro_prep")
	assert_true(Bus.get_value("elec.bus.main.powered"), "adapter alone powers MAIN")


func _press(id: String) -> void:
	rt.controls[id].press()
	SimClock.advance(0.02)
	rt.controls[id].release()
	SimClock.advance(0.02)


func _check_installed_cut(id: String, event: String) -> void:
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(0.04)
	assert_gt(rt.dynamics.last_torque.length(), 0.01, "ACE was firing OAMS")
	Bus.set_value("ctl.elec.meter_sel", 5)
	rt.systems.electrical.tick(0.0)
	assert_gt(float(Bus.get_value("elec.meter.volts")), 20.0)
	# Mission stage consumes the accepted command on the following tick.
	rt.controls[id].press()
	SimClock.advance(0.02)
	rt.controls[id].release()
	assert_false(Bus.get_value("mission.event." + event, false))
	var fuel := rt.dynamics.prop_oams
	var mass := rt.dynamics.mass
	var charge: Dictionary = rt.systems.electrical.charge_ah.duplicate()
	SimClock.advance(0.02)
	assert_true(Bus.get_value("mission.event." + event))
	assert_false(Bus.get_value("elec.adapter.interface_connected"))
	assert_false(Bus.get_value("elec.bus.main.powered"), "powered adapter switches cannot bridge the cut")
	if event == "sep_elec":
		assert_eq(float(Bus.get_value("elec.meter.volts")), 0.0, "cabin cannot meter across severed wiring")
	else:
		assert_gt(float(Bus.get_value("elec.meter.volts")), 20.0, "retain existing sense model until upper-wire cut")
	assert_eq(rt.dynamics.config, "orbit", "no structural separation yet")
	assert_almost_eq(rt.dynamics.mass, mass, 1e-8, "cutting wires does not jettison mass")
	assert_almost_eq(rt.dynamics.prop_oams, fuel, 1e-12)
	assert_eq(rt.dynamics.last_force_body, Vector3.ZERO)
	assert_eq(rt.dynamics.last_torque, Vector3.ZERO)
	assert_false(Bus.get_value("prop.oams.available"))
	assert_eq(Bus.get_value("ace.systems"), "")
	for n in range(1, 7):
		var battery := "adapter_batt_%d" % n
		assert_eq(float(Bus.get_value("elec.source.%s.amps" % battery)), 0.0)
		assert_almost_eq(float(rt.systems.electrical.charge_ah[battery]), float(charge[battery]), 1e-12)
	# Cabin batteries and squib feeds remain usable, but cannot reconnect OAMS.
	rt.controls["MainBatt1"].set_position_index(1)
	SimClock.advance(0.04)
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_true(Bus.get_value("elec.bus.oams_squib_1.powered"))
	assert_eq(rt.dynamics.last_force_body, Vector3.ZERO)
	assert_eq(rt.dynamics.last_torque, Vector3.ZERO)
	assert_eq(rt.dynamics.prop_oams, fuel)
	assert_true(rt.controls.CbOamsTca1.closed, "pyro action does not pull the breaker")
	assert_eq(rt.controls.Sect1Pwr.position_index, 1, "source switch remains ON")


func test_sep_oams_lines_opens_hot_wires_and_stops_adapter_services() -> void:
	_check_installed_cut("SepOamsLine", "sep_oams_line")
	assert_false(Bus.get_value("mission.event.sep_elec", false), "separate upper-wire action remains pending")
	_press("SepElec")
	assert_eq(float(Bus.get_value("elec.meter.volts")), 0.0, "subsequent upper-wire cut removes battery measurement")


func test_sep_elect_can_cut_services_without_prior_lines_or_structural_separation() -> void:
	_check_installed_cut("SepElec", "sep_elec")
	assert_false(Bus.get_value("mission.event.sep_oams_line", false), "wire cut does not invent a propellant-line event")


func test_all_sixteen_direct_requests_and_stored_levels_are_isolated_but_rcs_is_retained() -> void:
	_press("RcsActivate")
	assert_true(Bus.get_value("seq.rcs_activated", false), "activate the separate RCS feed before checking that it survives")
	for id in rt.dynamics.table.thrusters:
		if rt.dynamics.table.thrusters[id]["system"] == "OAMS":
			Bus.set_value("prop.thruster.%s.cmd" % id, true)
			Bus.set_value("prop.thruster.%s.duty" % id, 1.0)
			rt.dynamics.level[id] = 1.0
	var fuel := rt.dynamics.prop_oams
	rt.sequencer.inject_event("sep_oams_line")
	rt.dynamics.tick(0.02)
	assert_eq(rt.dynamics.last_force_body, Vector3.ZERO)
	assert_eq(rt.dynamics.last_torque, Vector3.ZERO)
	assert_eq(rt.dynamics.prop_oams, fuel)
	for id in rt.dynamics.table.thrusters:
		if rt.dynamics.table.thrusters[id]["system"] == "OAMS":
			assert_eq(rt.dynamics.level[id], 0.0, id)
			assert_false(Bus.get_value("prop.thruster.%s.on" % id), id)
	var rcs_id: String = rt.dynamics.table.by_tca("RCS_A", 1)
	Bus.set_value("prop.thruster.%s.cmd" % rcs_id, true)
	Bus.set_value("prop.thruster.%s.duty" % rcs_id, 1.0)
	var rcs_fuel := rt.dynamics.prop_rcs_a
	rt.dynamics.tick(0.02)
	assert_gt(rt.dynamics.last_force_body.length(), 0.01)
	assert_lt(rt.dynamics.prop_rcs_a, rcs_fuel)
	assert_eq(rt.dynamics.prop_oams, fuel)


func test_arm_and_power_reject_press_and_held_command_does_not_fire_later() -> void:
	rt.controls.RetroPowerArm.set_position_index(0)
	rt.controls.SepElec.press()
	SimClock.advance(0.04)
	rt.controls.RetroPowerArm.set_position_index(1)
	SimClock.advance(0.04)
	assert_true(Bus.get_value("elec.adapter.interface_connected"))
	rt.controls.SepElec.release()
	SimClock.advance(0.02)
	rt.controls.SquibBatt1.set_position_index(1)
	SimClock.advance(0.02)
	_press("SepElec")
	assert_true(Bus.get_value("elec.adapter.interface_connected"))
	rt.controls.SquibBatt1.set_position_index(2)
	SimClock.advance(0.02)
	_press("SepElec")
	assert_false(Bus.get_value("elec.adapter.interface_connected"))


func test_pending_accepted_command_survives_restore_then_cuts_once() -> void:
	rt.controls.SepElec.press()
	SimClock.advance(0.02)
	var pending: Dictionary = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	assert_false(Bus.get_value("mission.event.sep_elec", false))
	assert_true(rt.restore(pending), rt.last_checkpoint_error)
	assert_true(Bus.get_value("elec.adapter.interface_connected"))
	SimClock.advance(0.02)
	var fired_at := float(Bus.get_value("mission.event_get.sep_elec"))
	assert_false(Bus.get_value("elec.adapter.interface_connected"))
	SimClock.advance(0.06)
	assert_eq(float(Bus.get_value("mission.event_get.sep_elec")), fired_at)


func test_consumed_cut_restores_from_mission_history_without_bus_flags_or_extra_charge() -> void:
	_press("SepOamsLine")
	var saved: Dictionary = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	# Exercise a sparse v7 snapshot: fired-event history is authoritative.
	for event in ["sep_oams_line", "sep_elec", "sep_equip"]:
		saved.bus.erase("mission.event." + event)
		saved.bus.erase("mission.event_get." + event)
	var id: String = rt.dynamics.table.by_tca("OAMS", 1)
	saved.dynamics.level[id] = 1.0 # old v7 actuator residue must not bypass the cut
	saved.systems.ace.pulse_timer[id] = 0.02
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_false(Bus.get_value("elec.adapter.interface_connected"))
	assert_false(Bus.get_value("elec.bus.main.powered"))
	assert_false(Bus.get_value("prop.oams.available"))
	assert_eq(rt.dynamics.level[id], 0.0)
	assert_false(Bus.get_value("prop.thruster.%s.cmd" % id))
	assert_false(Bus.get_value("prop.thruster.%s.on" % id))
	assert_eq(rt.systems.electrical.charge_ah, saved.systems.electrical.charge_ah)
	rt.controls.Sect1Pwr.set_position_index(0)
	rt.controls.Sect1Pwr.set_position_index(1)
	rt.controls.CbOamsTca1.set_closed(false)
	rt.controls.CbOamsTca1.set_closed(true)
	SimClock.advance(0.04)
	assert_false(Bus.get_value("elec.adapter.interface_connected"), "switch cycling cannot mend a pyrotechnic cut")


func test_structural_separation_retains_service_loss_and_removes_adapter_mass() -> void:
	_press("RcsActivate")
	assert_true(Bus.get_value("seq.rcs_activated", false))
	var mass := rt.dynamics.mass
	_press("SepElec")
	assert_almost_eq(rt.dynamics.mass, mass, 1e-8)
	_press("SepAdapt")
	assert_eq(rt.dynamics.config, "retro")
	assert_lt(rt.dynamics.mass, mass - 100.0)
	assert_false(rt.dynamics.system_available("OAMS"))
	assert_true(rt.dynamics.system_available("RCS_A"))
	assert_true(rt.dynamics.system_available("RETRO"))
	assert_false(Bus.get_value("elec.adapter.interface_connected"))


func test_restore_before_cut_reconnects_services_and_keeps_later_cut_replayable() -> void:
	var before := rt.snapshot()
	_press("SepElec")
	assert_false(Bus.get_value("elec.adapter.interface_connected"))
	assert_true(rt.restore(before), rt.last_checkpoint_error)
	assert_true(Bus.get_value("elec.adapter.interface_connected"))
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_true(rt.dynamics.system_available("OAMS"))
	_press("SepElec")
	assert_false(Bus.get_value("elec.adapter.interface_connected"))
