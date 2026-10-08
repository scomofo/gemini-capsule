extends GutTest

const PROCEDURE_DIR := "res://assets/data/missions/gemini_4/procedures/"
const FAULT_INJECTION := preload("res://src/systems/fault_injection.gd")
const FLIGHT_EVALUATION := preload("res://src/mission/flight_evaluation.gd")


func _build() -> SimRuntime:
	var rt := SimRuntime.build(self, "", true)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	if rt.cabin:
		autofree(rt.cabin)
	for k in rt.systems:
		autofree(rt.systems[k])

	var fi: Node = FAULT_INJECTION.new()
	fi.name = "FaultInjection"
	add_child(fi)
	autofree(fi)
	rt.systems["fault_injection"] = fi

	var fe: Node = FLIGHT_EVALUATION.new()
	fe.name = "FlightEvaluation"
	add_child(fe)
	autofree(fe)
	rt.systems["flight_evaluation"] = fe
	fi.set("flight_evaluation", fe)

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
