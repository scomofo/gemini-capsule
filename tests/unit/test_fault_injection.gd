extends GutTest

const FAULT_INJECTION := preload("res://src/systems/fault_injection.gd")
const FLIGHT_EVALUATION := preload("res://src/mission/flight_evaluation.gd")

var _faults: Node
var _eval: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_eval = FLIGHT_EVALUATION.new()
	add_child_autofree(_eval)
	_faults = FAULT_INJECTION.new()
	_faults.set("flight_evaluation", _eval)
	add_child_autofree(_faults)


func test_fault_injection_and_clearance() -> void:
	assert_false(bool(_faults.call("is_fault_active", "oams_thruster_runaway")))
	_faults.call("inject_fault", "oams_thruster_runaway", {"yaw_nm": 150.0})
	assert_true(bool(_faults.call("is_fault_active", "oams_thruster_runaway")))
	assert_eq(int(Bus.get_value("sim.faults.count")), 1)

	assert_almost_eq(float(Bus.get_value("ctl.fault.uncommanded_torque_yaw")), 150.0, 1e-3)

	_faults.call("clear_fault", "oams_thruster_runaway")
	assert_false(bool(_faults.call("is_fault_active", "oams_thruster_runaway")))
	assert_eq(int(Bus.get_value("sim.faults.count")), 0)
	assert_almost_eq(float(Bus.get_value("ctl.fault.uncommanded_torque_yaw")), 0.0, 1e-3)


func test_electrical_overload_fault() -> void:
	_faults.call("inject_fault", "electrical_bus_overload", {"extra_amps": 30.0})
	assert_almost_eq(float(Bus.get_value("ctl.elec.fault.ace.extra_amps")), 30.0, 1e-3)
	_faults.call("clear_fault", "electrical_bus_overload")
	assert_almost_eq(float(Bus.get_value("ctl.elec.fault.ace.extra_amps")), 0.0, 1e-3)


func test_snapshot_and_restore() -> void:
	_faults.call("inject_fault", "ecs_cabin_leak", {"leak_psi_s": 0.05})
	var snap: Dictionary = _faults.call("snapshot")

	var faults2: Node = FAULT_INJECTION.new()
	add_child_autofree(faults2)
	faults2.call("restore", snap)

	assert_true(bool(faults2.call("is_fault_active", "ecs_cabin_leak")))


func test_invalid_drills_are_rejected_without_starting_the_timer() -> void:
	assert_false(_faults.inject_fault("unknown"))
	assert_false(_faults.inject_fault("ecs_cabin_leak", {"leak_psi_s": -1.0}))
	assert_false(_faults.inject_fault("oams_thruster_runaway", {"yaw_nm": INF}))
	assert_eq(Bus.get_value("sim.faults.count"), 0)
	assert_eq(_eval.snapshot().active_faults, {})


func test_runaway_prevents_coarse_steps_even_with_no_commanded_thrust() -> void:
	var dyn := Dynamics.new()
	add_child_autofree(dyn)
	Mission.load_default().start_in_orbit(dyn)
	SimClock.rate = 100.0
	SimClock.advance(0.02)
	assert_eq(SimClock.step_dt(), SimClock.COAST_DT)
	assert_true(_faults.inject_fault("oams_thruster_runaway"))
	SimClock.advance(0.02)
	assert_eq(SimClock.step_dt(), SimClock.FIXED_DT)
	assert_false(_faults.inject_fault("oams_thruster_runaway"), "duplicate injection cannot restart timing")
	_faults.clear_fault("oams_thruster_runaway")
	SimClock.advance(0.02)
	assert_eq(SimClock.step_dt(), SimClock.COAST_DT)
