## PHYSICS.md validation target 5 (rate command) plus thruster-table
## consistency and attitude kinematics.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")

var _table: ThrusterTable
var _mass: MassProperties


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_table = ThrusterTable.load_default()
	_mass = MassProperties.load_default()


## Structural CG of a configuration at its reference propellant load.
func _cg(config: String) -> Vector3:
	var ref: Dictionary = _mass.data["configurations"][config]["reference"]
	return _mass.compute(config, ref["propellant_kg"])["cg"]


func test_table_loads_all_systems() -> void:
	# Historical families: 8 + 8 OAMS, 8 per RCS ring; roll is the differential
	# use of the yaw jets so each roll group has two jets per system.
	assert_eq(_table.thrusters.size(), 32)
	assert_eq(_table.group_in_system("pitch+", "OAMS").size(), 2)
	assert_eq(_table.group_in_system("roll+", "OAMS").size(), 2)
	assert_eq(_table.group_in_system("pitch+", "RCS_A").size(), 2)
	assert_eq(_table.group_in_system("roll-", "RCS_B").size(), 2)
	assert_almost_eq(_table.thrusters["oams_5"]["thrust"], 111.2, 0.1)
	assert_eq(_table.by_tca("OAMS", 11), "oams_11")
	assert_eq(_table.by_tca("RCS_B", 3), "rcsb_3")
	assert_eq(_table.thrusters["rcsb_3"]["ring"], "B")
	# Historical RCS command map (THRUSTER_VALIDATION.md §3): roll right = 3 + 7.
	assert_eq(_table.group_in_system("roll+", "RCS_A"), ["rcsa_3", "rcsa_7"])
	assert_eq(_table.group_in_system("roll-", "RCS_A"), ["rcsa_4", "rcsa_8"])
	assert_eq(_table.group_in_system("yaw+", "RCS_A"), ["rcsa_3", "rcsa_4"], "yaw right (+Z, nose right) = 3 + 4, NESC Table B.7")


func test_thrust_families_and_minimum_impulse() -> void:
	var lbf := {}
	for id in _table.thrusters:
		var t: Dictionary = _table.thrusters[id]
		var f := roundi(Units.n_to_lbf(t["thrust"]))
		lbf[t["system"] + ":" + str(f)] = lbf.get(t["system"] + ":" + str(f), 0) + 1
	assert_eq(lbf["OAMS:25"], 8)
	assert_eq(lbf["OAMS:100"], 6)
	assert_eq(lbf["OAMS:85"], 2)
	assert_eq(lbf["RCS_A:25"], 8)
	assert_eq(lbf["RCS_B:25"], 8)
	# Minimum impulse is stored in N·s and exposed as a valve time.
	assert_almost_eq(Units.n_to_lbf(_table.thrusters["oams_5"]["min_impulse_ns"]), 0.25, 1e-6)
	assert_almost_eq(_table.thrusters["oams_5"]["min_impulse"], 0.010, 1e-6)
	assert_almost_eq(Units.n_to_lbf(_table.thrusters["oams_11"]["min_impulse_ns"]), 21.3, 1e-6)
	assert_almost_eq(Units.n_to_lbf(_table.thrusters["oams_9"]["min_impulse_ns"]), 25.0, 1e-6)
	# TCA 11/12 are the canted 85 lbf pair: lateral components cancel.
	var f11 := _table.force("oams_11")
	var f12 := _table.force("oams_12")
	assert_almost_eq(Units.n_to_lbf(f11.x), -79.9, 0.05)
	assert_almost_eq((f11 + f12).y, 0.0, 1e-6)


func test_each_group_torque_is_pure_about_its_axis() -> void:
	var axis_of := {"roll": 0, "pitch": 1, "yaw": 2}
	for system in ["OAMS", "RCS_A", "RCS_B"]:
		var cg := _cg("orbit" if system == "OAMS" else "reentry")
		for axis in axis_of:
			for sign in ["+", "-"]:
				var tq := _table.group_torque(axis + sign, system, cg)
				var i: int = axis_of[axis]
				var expected_sign := 1.0 if sign == "+" else -1.0
				assert_gt(tq[i] * expected_sign, 0.0, "%s %s%s torque sign" % [system, axis, sign])
				assert_gt(absf(tq[i]) / tq.length(), 0.99, "%s %s%s is a pure couple" % [system, axis, sign])


func test_translation_groups_have_no_net_torque() -> void:
	# About the launch CG the axial pairs cancel to within the few-cm lateral
	# CG offset reported for Gemini IV (a single jet of the pair does not).
	var cg := _cg("launch")
	for g in ["trans_x+", "trans_x-"]:
		var ids := _table.group_in_system(g, "OAMS")
		var single := _table.torque(ids[0], cg).length()
		assert_lt(_table.group_torque(g, "OAMS", cg).length(), 0.1 * single, g)


func test_gemini_iv_tca_9_10_torque_case() -> void:
	# THR-SC4-01 (THRUSTER_VALIDATION.md §4): at the launch CG, TCA 10 alone
	# makes ~340 ft·lbf of pitch and the pitch-down pair 1/2 ~334 ft·lbf the
	# other way, leaving ~+6 ft·lbf. The moment arms in the table are derived
	# from this case, so this is a consistency check of the derivation.
	var cg := _cg("launch")
	var ftlbf := 1.0 / (Units.LBF_IN_N * Units.ft_to_m(1.0))
	var t10 := _table.torque("oams_10", cg).y * ftlbf
	var t12 := _table.group_torque("pitch-", "OAMS", cg).y * ftlbf
	# The report's figures are approximate; the reported 1.43 in lateral CG
	# offset alone moves a 3.4 ft arm by 4%.
	assert_almost_eq(absf(t10), 340.0, 15.0)
	assert_almost_eq(absf(t12), 334.0, 15.0)
	assert_lt(t10 * t12, 0.0, "the pitch pair opposes TCA 10")
	assert_almost_eq(absf(t10 + t12), 6.0, 10.0)


func test_attitude_free_rotation_keeps_unit_quaternion() -> void:
	var a := Attitude.new()
	a.omega = Vector3(0.1, 0.2, -0.05)
	for _i in range(500):
		a.step(0.02)
	assert_almost_eq(a.q.length(), 1.0, 1e-5)
	# Constant rate about a principal axis rotates by omega*t.
	var b := Attitude.new()
	b.omega = Vector3(0.0, deg_to_rad(10.0), 0.0)
	for _i in range(50):
		b.step(0.02)
	assert_almost_eq(rad_to_deg(b.q.get_angle()), 10.0, 1e-3)


func _make_vehicle() -> Array:
	var dyn := Dynamics.new()
	add_child_autofree(dyn)
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(dyn)
	var ace := ACE.new()
	add_child_autofree(ace)
	Bus.set_value("elec.load.ace.powered", true)
	# Isolated control-law fixture starts with physically activated RCS rings.
	Bus.set_value("seq.rcs_activated", true)
	Bus.set_value("ctl.prop.rcs_a", 1)
	Bus.set_value("ctl.prop.rcs_b", 1)
	Bus.set_value("ctl.ace.mode", ACE.Mode.RATE_CMD)
	return [dyn, ace]


func test_rate_command_reaches_and_holds_one_deg_per_s() -> void:
	# Target 5: commanded pitch rate reached and held within the deadband.
	var v := _make_vehicle()
	var dyn: Dynamics = v[0]
	var ace = v[1]
	Bus.set_value("ctl.hand_controller.pitch", 1.0 / ace.max_rate_deg_s.y)  # 1 deg/s
	SimClock.advance(15.0)
	var rate: float = Bus.get_value("guid.rate.pitch")
	gut.p("pitch rate after 15 s: %.3f deg/s" % rate)
	assert_almost_eq(rate, 1.0, ace.rate_deadband_deg_s + 0.05)
	# Hold: no drift, other axes quiet.
	SimClock.advance(20.0)
	assert_almost_eq(Bus.get_value("guid.rate.pitch"), 1.0, ace.rate_deadband_deg_s + 0.05)
	# Cross-axis coupling from the reported lateral CG offset stays inside
	# the deadband, so rate command leaves it alone (THRUSTER_VALIDATION.md §4).
	assert_almost_eq(Bus.get_value("guid.rate.yaw"), 0.0, ace.rate_deadband_deg_s)
	assert_almost_eq(Bus.get_value("guid.rate.roll"), 0.0, ace.rate_deadband_deg_s)
	# Propellant was consumed, and the vehicle has actually rotated.
	assert_lt(dyn.prop_oams, 190.0)
	assert_gt(rad_to_deg(dyn.attitude_lvlh().get_angle()), 20.0)
	# Release the stick: rate command drives the rate back to zero.
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	SimClock.advance(15.0)
	assert_almost_eq(Bus.get_value("guid.rate.pitch"), 0.0, ace.rate_deadband_deg_s + 0.05)


func test_direct_mode_fires_while_deflected() -> void:
	var v := _make_vehicle()
	Bus.set_value("ctl.ace.mode", ACE.Mode.DIRECT)
	Bus.set_value("ctl.hand_controller.yaw", 1.0)
	SimClock.advance(2.0)
	assert_true(Bus.get_value("prop.thruster.oams_7.on"))
	assert_gt(Bus.get_value("guid.rate.yaw"), 0.5)
	Bus.set_value("ctl.hand_controller.yaw", 0.0)
	SimClock.advance(0.1)
	assert_false(Bus.get_value("prop.thruster.oams_7.on"))


func test_pulse_mode_fires_one_impulse_per_deflection() -> void:
	var v := _make_vehicle()
	var dyn: Dynamics = v[0]
	Bus.set_value("ctl.ace.mode", ACE.Mode.PULSE)
	Bus.set_value("ctl.hand_controller.roll", 1.0)
	SimClock.advance(2.0)
	var rate1: float = Bus.get_value("guid.rate.roll")
	assert_gt(rate1, 0.0)
	SimClock.advance(2.0)
	assert_almost_eq(Bus.get_value("guid.rate.roll"), rate1, 1e-6, "held stick does not re-fire")
	Bus.set_value("ctl.hand_controller.roll", 0.0)
	SimClock.advance(0.5)
	Bus.set_value("ctl.hand_controller.roll", 1.0)
	SimClock.advance(1.0)
	assert_gt(Bus.get_value("guid.rate.roll"), rate1, "second deflection fires again")


func test_ace_needs_power() -> void:
	_make_vehicle()
	Bus.set_value("elec.load.ace.powered", false)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(2.0)
	assert_false(Bus.get_value("ace.active"))
	assert_almost_eq(Bus.get_value("guid.rate.pitch"), 0.0, 1e-9)


func test_rcs_select_uses_rcs_thrusters() -> void:
	_make_vehicle()
	Bus.set_value("ctl.ctlpwr.oams", 0); Bus.set_value("ctl.ctlpwr.rcs_a", 1); Bus.set_value("ctl.ctlpwr.rcs_b", 1)
	Bus.set_value("ctl.prop.rcs_b", 0)
	Bus.set_value("ctl.ace.mode", ACE.Mode.DIRECT)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(1.0)
	assert_true(Bus.get_value("prop.thruster.rcsa_5.on"))
	assert_false(Bus.get_value("prop.thruster.rcsb_5.on"))
	assert_false(Bus.get_value("prop.thruster.oams_5.on"))


func test_lvlh_alignment_puts_nose_along_track_and_feet_at_nadir() -> void:
	var dyn := Dynamics.new()
	add_child_autofree(dyn)
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(dyn)
	var b := dyn.attitude.eci_from_body()
	var vhat := dyn.orbit.v.to_v3().normalized()
	var nadir := -dyn.orbit.r.to_v3().normalized()
	assert_gt(b.x.dot(vhat), 0.99)
	assert_gt(b.z.dot(nadir), 0.99)
	assert_almost_eq(rad_to_deg(dyn.attitude_lvlh().get_angle()), 0.0, 0.01)


func test_platform_hold_on_both_rcs_rings_does_not_chatter() -> void:
	# The light re-entry module with both RCS rings: a whole-step pulse plus
	# tail-off would exceed the 0.2 deg/s deadband and lock the rate loop into
	# a chatter that empties the rings (THRUSTER_VALIDATION.md §8). With the
	# sub-step switch-off the hold settles and uses almost nothing.
	var v := _make_vehicle()
	var dyn: Dynamics = v[0]
	Bus.set_value("seq.config", "reentry")
	Bus.set_value("ctl.ctlpwr.oams", 0); Bus.set_value("ctl.ctlpwr.rcs_a", 1); Bus.set_value("ctl.ctlpwr.rcs_b", 1)
	Bus.set_value("elec.load.platform.powered", true) # isolated powered-reference fixture
	Bus.set_value("ctl.ace.mode", ACE.Mode.PLATFORM)
	Bus.set_value("guid.platform.target", Quaternion.IDENTITY)
	# Kick the loop the way a retrofire transient would.
	dyn.attitude.omega = Vector3(0.0, deg_to_rad(0.6), deg_to_rad(-0.6))
	SimClock.advance(20.0)
	var a0: float = dyn.propellant["RCS_A"]
	SimClock.advance(60.0)
	var used: float = a0 - dyn.propellant["RCS_A"]
	gut.p("platform hold on RCS_A used %.3f kg in 60 s" % used)
	# A chattering hold burns about 4 kg per ring per minute; the quiet
	# limit cycle a few tenths at most.
	assert_lt(used, 0.5, "no pulse chatter")
	assert_lt(absf(Bus.get_value("guid.rate.pitch")), 0.3)
	assert_lt(absf(Bus.get_value("guid.rate.yaw")), 0.3)
