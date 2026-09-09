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


func _thruster(id: String) -> Dictionary:
	return dyn.table.thrusters[id]


## Tests that drive thruster commands directly must silence the ACE, which
## otherwise rewrites every .cmd channel each tick.
func _no_ace() -> void:
	SimClock.remove_ticker(ace.tick)


# --- mass properties ---

func test_orbit_mass_matches_press_kit() -> void:
	assert_almost_eq(dyn.mass, 3574.0, 1.0)
	assert_lt(dyn.cg.x, 0.0, "adapter propellant pulls the CG aft")


func test_configuration_changes_mass_cg_inertia_and_systems() -> void:
	var m0 := dyn.mass
	var i0 := dyn.attitude.inertia
	Bus.set_value("seq.config", "reentry")
	SimClock.advance(0.02)
	assert_eq(dyn.config, "reentry")
	assert_lt(dyn.mass, m0 - 1000.0)
	assert_lt(dyn.attitude.inertia.y, i0.y)
	assert_gt(dyn.cg.x, 0.5, "re-entry module CG is forward of the adapter interface")
	assert_lt(dyn.cg.z, 0.0, "deliberate offset for re-entry lift")
	assert_false(dyn.system_available("OAMS"))
	assert_true(dyn.system_available("RCS_A"))


func test_propellant_shifts_cg() -> void:
	var cg_full := dyn.cg.x
	dyn.propellant["OAMS"] = 0.0
	dyn.update_mass()
	assert_gt(dyn.cg.x, cg_full, "emptying the aft OAMS tank moves the CG forward")
	assert_almost_eq(dyn.mass, 3574.0 - 190.0, 1.0)


# --- thruster dynamics ---

func test_ramp_up_and_tail_off() -> void:
	_no_ace()
	Bus.set_value("prop.thruster.oams_pitch_up.cmd", true)
	SimClock.advance(0.02)
	var l1: float = dyn.level["oams_pitch_up"]
	assert_between(l1, 0.5, 0.95, "partial thrust after one 20 ms step")
	SimClock.advance(0.2)
	assert_almost_eq(dyn.level["oams_pitch_up"], 1.0, 1e-3)
	Bus.set_value("prop.thruster.oams_pitch_up.cmd", false)
	SimClock.advance(0.02)
	assert_between(dyn.level["oams_pitch_up"], 0.1, 0.6, "tail-off")
	SimClock.advance(0.3)
	assert_almost_eq(dyn.level["oams_pitch_up"], 0.0, 1e-9)
	assert_false(Bus.get_value("prop.thruster.oams_pitch_up.on"))


func test_propellant_use_matches_mass_flow() -> void:
	_no_ace()
	var t := _thruster("oams_pitch_up")
	var q0: float = dyn.propellant["OAMS"]
	Bus.set_value("prop.thruster.oams_pitch_up.cmd", true)
	SimClock.advance(10.0)
	var expected := Units.mass_flow(t["thrust"], t["isp"]) * 10.0
	var used: float = q0 - dyn.propellant["OAMS"]
	# Within 1% (the ramp-up costs a few milliseconds of flow).
	assert_almost_eq(used / expected, 1.0, 0.01)
	assert_almost_eq(dyn.mass, 3574.0 - used, 1e-6, "vehicle mass tracks propellant")


func test_empty_tank_stops_thruster_and_pressure() -> void:
	_no_ace()
	dyn.propellant["RCS_A"] = 0.0
	Bus.set_value("prop.thruster.rcsa_pitch_up.cmd", true)
	SimClock.advance(0.5)
	assert_almost_eq(dyn.level["rcsa_pitch_up"], 0.0, 1e-9)
	assert_almost_eq(Bus.get_value("prop.rcs_a.press_pa"), 0.0, 1e-9)
	assert_gt(Bus.get_value("prop.oams.press_pa"), 1e6)


func test_unavailable_system_cannot_fire() -> void:
	_no_ace()
	Bus.set_value("seq.config", "reentry")
	Bus.set_value("prop.thruster.oams_pitch_up.cmd", true)
	SimClock.advance(0.5)
	assert_almost_eq(dyn.level["oams_pitch_up"], 0.0, 1e-9)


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
	var t_min: float = _thruster("oams_roll_cw_a")["min_impulse"]
	var ideal := rad_to_deg(tq.x * t_min / dyn.attitude.inertia.x)
	assert_gt(rate, 0.0)
	# Ramp and tail-off make the delivered impulse differ from the ideal square pulse; same order.
	assert_between(rate / ideal, 0.6, 1.6)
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
	Bus.set_value("ctl.ace.system", "OAMS")   # ignored in re-entry modes
	Bus.set_value("ctl.ace.mode", ACE.Mode.REENTRY_RATE_CMD)
	Bus.set_value("ctl.hand_controller.yaw", 0.5)
	SimClock.advance(3.0)
	assert_eq(Bus.get_value("ace.systems"), "RCS_A,RCS_B")
	assert_true(Bus.get_value("prop.thruster.rcsa_yaw_left.on") or Bus.get_value("guid.rate.yaw") > 1.0)
	assert_almost_eq(dyn.propellant["OAMS"], 190.0, 1e-9, "OAMS untouched")
	SimClock.advance(20.0)
	assert_almost_eq(Bus.get_value("guid.rate.yaw"), 5.0, ace.reentry_rate_deadband_deg_s + 0.05)


func test_reentry_mode_holds_commanded_bank() -> void:
	Bus.set_value("seq.config", "reentry")
	Bus.set_value("ctl.ace.mode", ACE.Mode.REENTRY)
	Bus.set_value("guid.bank_cmd_deg", 60.0)
	SimClock.advance(40.0)
	var bank: float = Bus.get_value("guid.roll_deg")
	gut.p("bank after 40 s: %.2f deg" % bank)
	assert_almost_eq(bank, 60.0, 3.0)
	assert_almost_eq(Bus.get_value("guid.rate.pitch"), 0.0, ace.reentry_rate_deadband_deg_s + 0.05)
	Bus.set_value("guid.bank_cmd_deg", -60.0)
	SimClock.advance(40.0)
	assert_almost_eq(Bus.get_value("guid.roll_deg"), -60.0, 3.0)


func test_both_rcs_rings_double_authority() -> void:
	Bus.set_value("ctl.ace.system", "RCS")
	Bus.set_value("ctl.ace.mode", ACE.Mode.DIRECT)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(2.0)
	var both: float = Bus.get_value("guid.rate.pitch")
	before_each()
	Bus.set_value("ctl.ace.system", "RCS")
	Bus.set_value("ctl.prop.rcs_b", 0)
	Bus.set_value("ctl.ace.mode", ACE.Mode.DIRECT)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(2.0)
	var one: float = Bus.get_value("guid.rate.pitch")
	assert_almost_eq(both / one, 2.0, 0.1)
