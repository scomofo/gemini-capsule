## M4A: thruster ramp/tail-off and minimum impulse, propellant bookkeeping,
## mass/CG/inertia by configuration, and a regression per ACE mode.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")

var dyn: Dynamics
var ace


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	dyn = Dynamics.new()
	add_child_autofree(dyn)
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(dyn)
	ace = ACE.new()
	add_child_autofree(ace)
	Bus.set_value("elec.load.ace.powered", true)
	# Isolated actuator/ACE fixture: RCS is already activated; no sequencer runs.
	Bus.set_value("seq.rcs_activated", true)
	Bus.set_value("ctl.prop.rcs_a", 1)
	Bus.set_value("ctl.prop.rcs_b", 1)


func _thruster(id: String) -> Dictionary:
	return dyn.table.thrusters[id]


## Tests that drive thruster commands directly must silence the ACE, which
## otherwise rewrites every .cmd channel each tick.
func _no_ace() -> void:
	SimClock.remove_ticker(ace.tick)


# --- mass properties ---

func test_orbit_mass_and_cg_match_mission_report() -> void:
	# MR §3.3 launch gross: 7,879.05 lb, legacy CG (-1.29, -1.43, 105.32) in.
	assert_almost_eq(dyn.mass, Units.lbm_to_kg(7879.05), 1e-3)
	var expected := GeminiFrame.legacy_in_to_body_m(Vector3(1.29, -1.43, 105.32))   # MR row X -1.29 in, port-positive (mass_properties.json _lateral_note)
	assert_almost_eq(dyn.cg.x, expected.x, 1e-4)
	assert_almost_eq(dyn.cg.y, expected.y, 1e-4)
	assert_almost_eq(dyn.cg.z, expected.z, 1e-4)
	assert_almost_eq(dyn.cg.x, 2.6751, 1e-3, "105.32 in forward of the structural origin")


func test_configuration_changes_mass_cg_inertia_and_systems() -> void:
	var m0 := dyn.mass
	var i0 := dyn.attitude.inertia
	Bus.set_value("seq.config", "reentry")
	SimClock.advance(0.02)
	assert_eq(dyn.config, "reentry")
	assert_lt(dyn.mass, m0 - 1000.0)
	assert_lt(dyn.attitude.inertia.y, i0.y)
	# MR §3.3 re-entry (0.05 g) mass at the reference RCS load (13 + 13 kg); the
	# rings are still full here, so 4 kg heavier.
	assert_almost_eq(dyn.mass, Units.lbm_to_kg(4725.71) + 4.0, 1e-3, "MR §3.3 re-entry (0.05 g)")
	assert_gt(dyn.cg.x, 3.3, "re-entry module CG is forward of the retrograde CG")
	assert_almost_eq(dyn.cg.z, Units.inch_to_m(1.58), 1e-4, "offset toward the crew's feet trims for lift")
	assert_false(dyn.system_available("OAMS"))
	assert_true(dyn.system_available("RCS_A"))


func test_propellant_shifts_cg() -> void:
	var cg_full := dyn.cg.x
	dyn.propellant["OAMS"] = 0.0
	dyn.update_mass()
	assert_gt(dyn.cg.x, cg_full, "emptying the aft OAMS tank moves the CG forward")
	assert_almost_eq(dyn.mass, Units.lbm_to_kg(7879.05) - 190.0, 1e-3)


# --- thruster dynamics ---

func test_ramp_up_and_tail_off() -> void:
	_no_ace()
	Bus.set_value("prop.thruster.oams_5.cmd", true)
	SimClock.advance(0.02)
	var l1: float = dyn.level["oams_5"]
	assert_between(l1, 0.5, 0.95, "partial thrust after one 20 ms step")
	SimClock.advance(0.2)
	assert_almost_eq(dyn.level["oams_5"], 1.0, 1e-3)
	Bus.set_value("prop.thruster.oams_5.cmd", false)
	SimClock.advance(0.02)
	assert_between(dyn.level["oams_5"], 0.1, 0.6, "tail-off")
	SimClock.advance(0.3)
	assert_almost_eq(dyn.level["oams_5"], 0.0, 1e-9)
	assert_false(Bus.get_value("prop.thruster.oams_5.on"))


func test_minimum_impulse_command_delivers_the_sourced_impulse() -> void:
	# A 10 ms valve command (duty 0.5 of one 20 ms step) integrates, through
	# the ramp-up and the derived tail-off, to the sourced 0.25 lbf·s.
	_no_ace()
	var t := _thruster("oams_5")
	Bus.set_value("prop.thruster.oams_5.cmd", true)
	Bus.set_value("prop.thruster.oams_5.duty", t["min_impulse"] / SimClock.FIXED_DT)
	var impulse := 0.0
	SimClock.advance(SimClock.FIXED_DT)
	impulse += dyn.level["oams_5"] * t["thrust"] * SimClock.FIXED_DT
	Bus.set_value("prop.thruster.oams_5.cmd", false)
	Bus.set_value("prop.thruster.oams_5.duty", 0.0)
	for _i in range(15):
		SimClock.advance(SimClock.FIXED_DT)
		impulse += dyn.level["oams_5"] * t["thrust"] * SimClock.FIXED_DT
	gut.p("minimum impulse delivered: %.3f lbf·s (sourced %.2f)" % [Units.n_to_lbf(impulse), Units.n_to_lbf(t["min_impulse_ns"])])
	assert_almost_eq(impulse / t["min_impulse_ns"], 1.0, 0.15)


func test_propellant_use_matches_mass_flow() -> void:
	_no_ace()
	var t := _thruster("oams_5")
	var q0: float = dyn.propellant["OAMS"]
	Bus.set_value("prop.thruster.oams_5.cmd", true)
	SimClock.advance(10.0)
	var expected := Units.mass_flow(t["thrust"], t["isp"]) * 10.0
	var used: float = q0 - dyn.propellant["OAMS"]
	# Within 1% (the ramp-up costs a few milliseconds of flow).
	assert_almost_eq(used / expected, 1.0, 0.01)
	assert_almost_eq(dyn.mass, Units.lbm_to_kg(7879.05) - used, 1e-6, "vehicle mass tracks propellant")


func test_empty_tank_stops_thruster_and_pressure() -> void:
	_no_ace()
	dyn.propellant["RCS_A"] = 0.0
	Bus.set_value("prop.thruster.rcsa_5.cmd", true)
	SimClock.advance(0.5)
	assert_almost_eq(dyn.level["rcsa_5"], 0.0, 1e-9)
	assert_almost_eq(Bus.get_value("prop.rcs_a.press_pa"), 0.0, 1e-9)
	assert_gt(Bus.get_value("prop.oams.press_pa"), 1e6)


func test_unavailable_system_cannot_fire() -> void:
	_no_ace()
	Bus.set_value("seq.config", "reentry")
	Bus.set_value("prop.thruster.oams_5.cmd", true)
	SimClock.advance(0.5)
	assert_almost_eq(dyn.level["oams_5"], 0.0, 1e-9)


# --- ACE modes ---

func test_direct_mode_acceleration_matches_torque_over_inertia() -> void:
	Bus.set_value("ctl.ace.mode", ACE.Mode.DIRECT)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(2.0)
	var tq: Vector3 = dyn.table.group_torque("pitch+", "OAMS", dyn.cg)
	var alpha := rad_to_deg(tq.y / dyn.attitude.inertia.y)
	var rate: float = Bus.get_value("guid.rate.pitch")
	# ~12 ms of ramp lost out of 2 s.
	assert_almost_eq(rate / (alpha * 2.0), 1.0, 0.02)


func test_pulse_mode_minimum_impulse_bit() -> void:
	Bus.set_value("ctl.ace.mode", ACE.Mode.PULSE)
	Bus.set_value("ctl.hand_controller.roll", 1.0)
	SimClock.advance(1.0)
	var rate: float = Bus.get_value("guid.rate.roll")
	var tq: Vector3 = dyn.table.group_torque("roll+", "OAMS", dyn.cg)
	var t_min: float = _thruster("oams_3")["min_impulse"]
	# The sourced 0.25 lbf·s minimum impulse is a 10 ms valve time, below the
	# 20 ms step: the ACE publishes the valve-open fraction of the step and
	# Dynamics integrates it (PHYSICS.md §3.2), with the tail-off constant
	# derived so that this command delivers the sourced impulse.
	var ideal := rad_to_deg(tq.x * t_min / dyn.attitude.inertia.x)
	assert_gt(rate, 0.0)
	assert_almost_eq(rate / ideal, 1.0, 0.15, "minimum impulse bit delivered within 15 %")
	SimClock.advance(1.0)
	assert_almost_eq(Bus.get_value("guid.rate.roll"), rate, 1e-9, "no re-fire while held")


func test_rate_command_settles_near_command_with_hysteresis() -> void:
	Bus.set_value("ctl.ace.mode", ACE.Mode.RATE_CMD)
	Bus.set_value("ctl.hand_controller.pitch", 1.0 / ace.max_rate_deg_s.y)  # 1 deg/s
	SimClock.advance(20.0)
	var rate: float = Bus.get_value("guid.rate.pitch")
	gut.p("rate command: %.3f deg/s for 1.0 commanded" % rate)
	assert_almost_eq(rate, 1.0, ace.rate_deadband_deg_s * ace.hysteresis + 0.05)


func test_reentry_rate_command_uses_rcs_with_wider_deadband() -> void:
	Bus.set_value("ctl.ctlpwr.oams", 1)   # ignored in re-entry modes
	Bus.set_value("ctl.ace.mode", ACE.Mode.REENTRY_RATE_CMD)
	Bus.set_value("ctl.hand_controller.yaw", 0.5)
	SimClock.advance(3.0)
	assert_eq(Bus.get_value("ace.systems"), "RCS_A,RCS_B")
	assert_true(Bus.get_value("prop.thruster.rcsa_3.on") or Bus.get_value("guid.rate.yaw") > 1.0)
	assert_almost_eq(dyn.propellant["OAMS"], 190.0, 1e-9, "OAMS untouched")
	SimClock.advance(20.0)
	assert_almost_eq(Bus.get_value("guid.rate.yaw"), 5.0, ace.reentry_rate_deadband_deg_s + 0.05)


func test_reentry_mode_holds_commanded_bank() -> void:
	Bus.set_value("seq.config", "reentry")
	Bus.set_value("elec.load.platform.powered", true) # isolated powered-reference fixture
	Bus.set_value("ctl.ace.mode", ACE.Mode.REENTRY)
	Bus.set_value("guid.bank_cmd_valid", true) # isolated fixture for guidance's stand-in law
	Bus.set_value("guid.bank_cmd_deg", 60.0)
	SimClock.advance(40.0)
	var bank: float = Bus.get_value("guid.bank_deg")
	gut.p("bank after 40 s: %.2f deg" % bank)
	assert_almost_eq(bank, 60.0, 3.0)
	assert_almost_eq(Bus.get_value("guid.rate.pitch"), 0.0, ace.reentry_rate_deadband_deg_s + 0.05)
	Bus.set_value("guid.bank_cmd_deg", -60.0)
	SimClock.advance(40.0)
	assert_almost_eq(Bus.get_value("guid.bank_deg"), -60.0, 3.0)


func test_both_rcs_rings_double_authority() -> void:
	Bus.set_value("ctl.ctlpwr.oams", 0); Bus.set_value("ctl.ctlpwr.rcs_a", 1); Bus.set_value("ctl.ctlpwr.rcs_b", 1)
	Bus.set_value("ctl.ace.mode", ACE.Mode.DIRECT)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(2.0)
	var both: float = Bus.get_value("guid.rate.pitch")
	before_each()
	Bus.set_value("ctl.ctlpwr.oams", 0); Bus.set_value("ctl.ctlpwr.rcs_a", 1); Bus.set_value("ctl.ctlpwr.rcs_b", 1)
	Bus.set_value("ctl.prop.rcs_b", 0)
	Bus.set_value("ctl.ace.mode", ACE.Mode.DIRECT)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(2.0)
	var one: float = Bus.get_value("guid.rate.pitch")
	assert_almost_eq(both / one, 2.0, 0.1)
