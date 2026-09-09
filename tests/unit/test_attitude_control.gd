## PHYSICS.md validation target 5 (rate command) plus thruster-table
## consistency and attitude kinematics.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")

var _table: ThrusterTable


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_table = ThrusterTable.load_default()


func test_table_loads_all_systems() -> void:
	assert_eq(_table.group_in_system("pitch+", "OAMS").size(), 1)
	assert_eq(_table.group_in_system("roll+", "OAMS").size(), 2)
	assert_eq(_table.group_in_system("pitch+", "RCS_A").size(), 1)
	assert_eq(_table.group_in_system("roll-", "RCS_B").size(), 2)
	assert_almost_eq(_table.thrusters["oams_pitch_up"]["thrust"], 111.2, 0.1)


func test_each_group_torque_is_pure_about_its_axis() -> void:
	var axis_of := {"roll": 0, "pitch": 1, "yaw": 2}
	for system in ["OAMS", "RCS_A", "RCS_B"]:
		for axis in axis_of:
			for sign in ["+", "-"]:
				var tq := _table.group_torque(axis + sign, system)
				var i: int = axis_of[axis]
				var expected_sign := 1.0 if sign == "+" else -1.0
				assert_gt(tq[i] * expected_sign, 0.0, "%s %s%s torque sign" % [system, axis, sign])
				assert_gt(absf(tq[i]) / tq.length(), 0.99, "%s %s%s is a pure couple" % [system, axis, sign])


func test_translation_groups_have_no_net_torque() -> void:
	for g in ["trans_x+", "trans_x-"]:
		assert_lt(_table.group_torque(g, "OAMS").length(), 1.0, g)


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
	assert_almost_eq(Bus.get_value("guid.rate.yaw"), 0.0, 0.05)
	assert_almost_eq(Bus.get_value("guid.rate.roll"), 0.0, 0.05)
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
	assert_true(Bus.get_value("prop.thruster.oams_yaw_left.on"))
	assert_gt(Bus.get_value("guid.rate.yaw"), 0.5)
	Bus.set_value("ctl.hand_controller.yaw", 0.0)
	SimClock.advance(0.1)
	assert_false(Bus.get_value("prop.thruster.oams_yaw_left.on"))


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
	Bus.set_value("ctl.ace.system", "RCS")
	Bus.set_value("ctl.prop.rcs_b", 0)
	Bus.set_value("ctl.ace.mode", ACE.Mode.DIRECT)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(1.0)
	assert_true(Bus.get_value("prop.thruster.rcsa_pitch_up.on"))
	assert_false(Bus.get_value("prop.thruster.rcsb_pitch_up.on"))
	assert_false(Bus.get_value("prop.thruster.oams_pitch_up.on"))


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
