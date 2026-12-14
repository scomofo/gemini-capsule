## Exercise the visible checklist with the same controls used by the crew.
## None of these tests runs ProcedureRunner or advances a step by hand.
extends GutTest

var main: Node
var assist: Node
var guide: Node
var evaluation: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	main = preload("res://scenes/main.tscn").instantiate()
	main.start_phase = "orbit_coast"
	add_child_autofree(main)
	guide = main._guide
	assist = guide.assist
	evaluation = main._runtime.systems.flight_evaluation
	SimClock.advance(0.5)


func _select(id: String) -> void:
	var path: String = main.PROCEDURE_DIR + "emergency_" + id + ".json"
	guide.select_index(main.CHECKLISTS.find(path))
	SimClock.advance(0.1)
	assert_eq(assist.path, path)
	assert_eq(assist.current().get("action"), "inject_fault")
	assert_eq(Bus.get_value("sim.faults.count"), 0, "browsing cannot inject a fault")
	assert_true(guide._continue.visible)
	assert_string_contains(guide._continue.text, "Start drill")


func _finish() -> void:
	SimClock.advance(0.1)
	assert_eq(assist.status(), "complete", assist.step_text())
	assert_eq(Bus.get_value("sim.faults.count"), 0)
	assert_eq(evaluation.snapshot().fault_response_times.size(), 1)


func test_runaway_requires_explicit_start_and_crew_response() -> void:
	_select("thruster_runaway")
	guide.toggle()
	main._continue_checklist()
	assert_eq(Bus.get_value("sim.faults.count"), 0, "hidden wrist action cannot start a drill")
	guide.toggle()
	SimClock.paused = true
	main._continue_checklist()
	assert_eq(Bus.get_value("sim.faults.count"), 0)
	SimClock.paused = false
	guide._continue.pressed.emit()
	assert_eq(Bus.get_value("sim.faults.count"), 1)
	assert_eq(Bus.get_value("ctl.fault.uncommanded_torque_yaw"), 150.0)
	SimClock.advance(0.02)
	assert_gt(absf(float(Bus.get_value("guid.rate.yaw"))), 0.0)
	assert_false(main._runtime.dynamics.coast_ok())
	SimClock.advance(2.0)
	assert_eq(assist.current().get("target"), "AttControl")
	main._continue_checklist()
	assert_eq(Bus.get_value("sim.faults.count"), 1, "Continue cannot fly a physical step")
	var control = main._controls["AttControl"]
	control.set_position_index(control.labels.find("DIRECT"))
	SimClock.advance(0.02)
	assert_eq(assist.current().get("action"), "clear_fault")
	main._continue_checklist()
	assert_eq(Bus.get_value("ctl.fault.uncommanded_torque_yaw"), 0.0)
	control.set_position_index(control.labels.find("RATE CMD"))
	_finish()


func test_overload_trips_and_requires_a_real_breaker_reset() -> void:
	_select("bus_overload")
	main._menu.guide_continue.call()
	SimClock.advance(0.1)
	assert_false(main._controls.CbAce.closed)
	assert_false(Bus.get_value("elec.load.ace.powered"))
	assert_false(Bus.get_value("elec.protection.enabled"), "other loads keep normal settings")
	guide.restart()
	SimClock.advance(0.1)
	assert_eq(assist.current().get("action"), "clear_fault", "reopening can resume a tripped drill")
	guide._continue.pressed.emit()
	assert_false(main._controls.CbAce.closed)
	main._controls.CbAce.set_closed(true)
	_finish()
	assert_true(Bus.get_value("elec.load.ace.powered"))


func test_leak_gauge_and_real_oxygen_valve_controls() -> void:
	_select("ecs_cabin_leak")
	guide._continue.pressed.emit()
	SimClock.advance(2.0)
	assert_almost_eq(float(Bus.get_value("sim.faults.cabin_pressure_psia")), 4.84, 1e-6)
	assert_string_contains(guide._state.text, "Training pressure")
	assert_eq(assist.current().get("target"), "O2HiRate")
	main._controls.O2HiRate.press()
	SimClock.advance(0.1)
	main._controls.O2HiRate.release()
	assert_true(Bus.get_value("ecs.o2.high_rate_open"))
	main._continue_checklist()
	assert_eq(Bus.get_value("sim.faults.cabin_pressure_psia"), 5.0)
	assert_eq(assist.current().get("target"), "O2Recock")
	main._controls.O2Recock.pull()
	SimClock.advance(0.1)
	main._controls.O2Recock.release()
	_finish()
	assert_false(Bus.get_value("ecs.o2.high_rate_open"))


func test_scoring_tracks_the_simulation_clock_including_pause_and_10x() -> void:
	var faults: Node = main._runtime.systems.fault_injection
	evaluation.reset()
	var before := SimClock.get_seconds
	SimClock.paused = true
	faults.inject_fault("electrical_bus_overload")
	for i in 200:
		SimClock.frame(0.1)
		main._process(0.1)
	faults.clear_fault("electrical_bus_overload")
	assert_eq(SimClock.get_seconds, before)
	assert_eq(evaluation.snapshot().fault_response_times, [0.0])
	assert_eq(evaluation.calculate_score(), 100.0)
	SimClock.paused = false
	SimClock.rate = 10.0
	for i in 10:
		SimClock.frame(0.1)
		main._process(0.1)
	assert_almost_eq(SimClock.get_seconds - before, 10.0, 1e-8)
	assert_almost_eq(float(evaluation.snapshot().total_time_s), 10.0, 1e-8)
