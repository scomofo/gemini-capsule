extends GutTest

const FLIGHT_EVALUATION := preload("res://src/mission/flight_evaluation.gd")

var _eval: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_eval = FLIGHT_EVALUATION.new()
	add_child_autofree(_eval)


func test_initial_state_defaults_to_perfect_score() -> void:
	assert_almost_eq(float(Bus.get_value("sim.eval.score")), 100.0, 1e-3)
	assert_eq(str(Bus.get_value("sim.eval.rating")), "S - Elite Command Pilot")


func test_attitude_rate_error_reduces_score() -> void:
	Bus.set_value("ace.active", true)
	Bus.set_value("guid.rate.pitch", 2.0)
	Bus.set_value("guid.rate.yaw", 2.0)
	Bus.set_value("guid.rate.roll", 1.0)
	for i in 10:
		_eval.call("tick", 1.0)
	assert_true(float(Bus.get_value("sim.eval.score")) < 100.0, "rate error penalty applied")


func test_safety_violations_accumulate_and_affect_grade() -> void:
	Bus.set_value("dyn.accel_g", 12.0) # > 8.5 g limit
	_eval.call("tick", 1.0)
	assert_eq(int(Bus.get_value("sim.eval.safety_violations")), 1)
	assert_true(float(Bus.get_value("sim.eval.score")) <= 85.0)


func test_snapshot_and_restore_preserves_eval_metrics() -> void:
	Bus.set_value("ace.active", true)
	Bus.set_value("guid.rate.pitch", 1.5)
	_eval.call("tick", 5.0)
	var snap: Dictionary = _eval.call("snapshot")

	var eval2: Node = FLIGHT_EVALUATION.new()
	add_child_autofree(eval2)
	eval2.call("restore", snap)

	assert_almost_eq(float(eval2.call("calculate_score")), float(_eval.call("calculate_score")), 1e-3)
	assert_eq(str(eval2.call("calculate_rating")), str(_eval.call("calculate_rating")))


func test_coast_and_fine_steps_use_the_same_time_weight_and_both_rcs_rings() -> void:
	Bus.set_value("ace.active", true)
	Bus.set_value("prop.rcs_a.qty_kg", 15.0)
	Bus.set_value("prop.rcs_b.qty_kg", 15.0)
	Bus.set_value("guid.rate.yaw", 2.0)
	_eval.tick(SimClock.COAST_DT)
	Bus.set_value("guid.rate.yaw", 0.0)
	Bus.set_value("prop.rcs_a.qty_kg", 13.0)
	Bus.set_value("prop.rcs_b.qty_kg", 12.0)
	SimClock.advance(SimClock.COAST_DT)
	assert_almost_eq(_eval.get_avg_att_error(), 1.0, 1e-6)
	assert_almost_eq(_eval.get_total_propellant_used(), 5.0, 1e-6)
