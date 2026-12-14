## Load both generations of checkpoints over a live flight, as F9 does.
extends GutTest

const RETRO_PREP := "res://assets/data/missions/gemini_4/checkpoints/retro_prep.json"
const OVERLOAD := "ctl.elec.fault.ace.extra_amps"

var main: Node
var faults: Node
var evaluation: Node
var path: String


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	main = preload("res://scenes/main.tscn").instantiate()
	main.start_phase = "orbit_coast"
	add_child_autofree(main)
	faults = main._runtime.systems.fault_injection
	evaluation = main._runtime.systems.flight_evaluation
	path = "user://training-restore-%s.json" % Time.get_ticks_usec()
	SimClock.advance(0.5)


func after_each() -> void:
	for suffix in ["", ".tmp", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func test_legacy_checkpoint_resets_active_faults_and_score() -> void:
	faults.inject_fault("electrical_bus_overload", {"extra_amps": 23.0})
	faults.inject_fault("ecs_cabin_leak", {"leak_psi_s": 1.0})
	SimClock.advance(2.5)
	assert_eq(Bus.get_value(OVERLOAD), 23.0)
	assert_lt(Bus.get_value("sim.eval.score"), 100.0, "the prior flight incurred a safety penalty")
	assert_true(main._load_flight(RETRO_PREP))
	assert_eq(Bus.get_value("mission.phase"), "retro_prep")
	assert_eq(Bus.get_value("sim.faults.count"), 0)
	assert_eq(Bus.get_value("sim.faults.active"), PackedStringArray())
	assert_false(faults.is_fault_active("electrical_bus_overload"))
	assert_eq(Bus.get_value(OVERLOAD, 0.0), 0.0)
	assert_eq(Bus.get_value("sim.faults.cabin_pressure_psia"), 5.0)
	assert_eq(evaluation.snapshot().total_time_s, 0.0)
	assert_eq(evaluation.snapshot().active_faults, {})
	assert_eq(evaluation.snapshot().fault_response_times, [])
	assert_eq(Bus.get_value("sim.eval.safety_violations"), 0)
	assert_eq(Bus.get_value("sim.eval.score"), 100.0)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value(OVERLOAD, 0.0), 0.0, "the prior fault must not be reasserted")


func test_current_checkpoint_resumes_faults_without_replaying_onsets() -> void:
	faults.inject_fault("electrical_bus_overload", {"extra_amps": 23.0})
	faults.inject_fault("ecs_cabin_leak", {"leak_psi_s": 0.08})
	SimClock.advance(2.0)
	var pressure := float(Bus.get_value("sim.faults.cabin_pressure_psia"))
	assert_lt(pressure, 5.0)
	assert_true(main._runtime.save_checkpoint(path), main._runtime.last_checkpoint_error)
	faults.clear_all_faults()
	SimClock.advance(1.0)
	watch_signals(faults)
	assert_true(main._load_flight(path))
	assert_signal_not_emitted(faults, "fault_injected")
	assert_signal_not_emitted(faults, "fault_cleared")
	assert_eq(Bus.get_value("sim.faults.count"), 2)
	assert_eq(Bus.get_value(OVERLOAD), 23.0)
	assert_almost_eq(float(Bus.get_value("sim.faults.cabin_pressure_psia")), pressure, 1e-9)
	assert_eq(evaluation.snapshot().fault_response_times, [])
	SimClock.advance(0.5)
	faults.clear_fault("electrical_bus_overload")
	var responses: Array = evaluation.snapshot().fault_response_times
	assert_eq(responses.size(), 1)
	assert_almost_eq(float(responses[0]), 2.5, 1e-9, "response starts at the original injection")
