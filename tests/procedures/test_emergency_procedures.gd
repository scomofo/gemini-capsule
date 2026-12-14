extends GutTest

const PROCEDURE_DIR := "res://assets/data/missions/gemini_4/procedures/"


func _build() -> SimRuntime:
	var rt := SimRuntime.build(self, "", true)
	rt.attach_training(self)
	for node in [rt.dynamics, rt.sequencer, rt.cabin] + rt.systems.values() + rt.displays.values():
		autofree(node)
	return rt


func test_emergency_thruster_runaway_procedure() -> void:
	Bus.reset()
	SimClock.reset()
	var rt := _build()
	var proc := ProcedureRunner.load_json(PROCEDURE_DIR + "emergency_thruster_runaway.json")
	rt.sequencer.start(proc.get("start", "orbit_coast"), 10.0)
	var runner := ProcedureRunner.new(rt)
	var ok := runner.run(proc)
	if not ok:
		for f in runner.failures:
			gut.p("Failure: " + f)
	assert_true(ok, "emergency_thruster_runaway procedure passed")
	assert_gt(absf(float(Bus.get_value("guid.rate.yaw"))), 0.0)
	assert_eq(Bus.get_value("ctl.fault.uncommanded_torque_yaw"), 0.0)
	assert_almost_eq(rt.systems.flight_evaluation.snapshot().fault_response_times[0], 2.0, 0.001)


func test_emergency_bus_overload_procedure() -> void:
	Bus.reset()
	SimClock.reset()
	var rt := _build()
	var proc := ProcedureRunner.load_json(PROCEDURE_DIR + "emergency_bus_overload.json")
	rt.sequencer.start(proc.get("start", "orbit_coast"), 10.0)
	var runner := ProcedureRunner.new(rt)
	var ok := runner.run(proc)
	if not ok:
		for f in runner.failures:
			gut.p("Failure: " + f)
	assert_true(ok, "emergency_bus_overload procedure passed")
	assert_true(rt.controls.CbAce.closed)
	assert_true(Bus.get_value("elec.load.ace.powered"))
	assert_eq(Bus.get_value("ctl.elec.fault.ace.extra_amps"), 0.0)


func test_emergency_ecs_cabin_leak_procedure() -> void:
	Bus.reset()
	SimClock.reset()
	var rt := _build()
	var proc := ProcedureRunner.load_json(PROCEDURE_DIR + "emergency_ecs_cabin_leak.json")
	rt.sequencer.start(proc.get("start", "orbit_coast"), 10.0)
	var runner := ProcedureRunner.new(rt)
	var ok := runner.run(proc)
	if not ok:
		for f in runner.failures:
			gut.p("Failure: " + f)
	assert_true(ok, "emergency_ecs_cabin_leak procedure passed")
	assert_almost_eq(rt.systems.flight_evaluation.snapshot().min_cabin_pressure_psia, 4.82, 0.002)
	assert_eq(Bus.get_value("sim.faults.cabin_pressure_psia"), 5.0)
	assert_false(Bus.get_value("ecs.o2.high_rate_open"))
