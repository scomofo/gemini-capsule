## Incremental Velocity Indicator (Ivi system, ivi face, rockers): counters
## of velocity still to gain along the body axes.
extends GutTest

const Ivi := preload("res://src/systems/ivi.gd")
const FACE := preload("res://scenes/instruments/ivi.tscn")

var _ivi: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	Bus.set_value("elec.bus.main.volts", 28.0)
	_ivi = Ivi.new()
	add_child_autofree(_ivi)


func test_a_new_computer_solution_loads_the_fwd_counter_once() -> void:
	Bus.set_value("guid.comp.output_valid", true)
	Bus.set_value("guid.comp.sample_get_s", 1000.0)
	Bus.set_value("guid.comp.dv_perigee_mps", 10.0)
	_ivi.tick(0.0)
	assert_almost_eq(float(Bus.get_value("guid.ivi.fwd_fps")), 32.81, 0.01)
	Bus.set_value("guid.comp.dv_perigee_mps", 20.0)
	_ivi.tick(0.0)
	assert_almost_eq(float(Bus.get_value("guid.ivi.fwd_fps")), 32.81, 0.01, "same sample, no reload")


func test_thrust_counts_the_counters_down_through_zero() -> void:
	_ivi.counters_fps = Vector3(10.0, 0.0, 0.0)
	# 1 m/s^2 forward for 2 s is 6.56 ft/s.
	Bus.set_value("dyn.thrust_accel_body", Vector3(1.0, 0.0, 0.5))
	_ivi.tick(2.0)
	assert_almost_eq(float(Bus.get_value("guid.ivi.fwd_fps")), 10.0 - 6.5617, 0.001)
	assert_almost_eq(float(Bus.get_value("guid.ivi.down_fps")), -3.2808, 0.001, "thrusting down overshoots to UP")


func test_rockers_slew_while_held() -> void:
	Bus.set_value("ctl.ivi.right", -1)
	_ivi.tick(0.5)
	assert_almost_eq(float(Bus.get_value("guid.ivi.right_fps")), -5.0, 1e-6, "10 ft/s per second toward L")


func test_face_shows_magnitude_and_the_direction_lamp() -> void:
	var face: Node3D = FACE.instantiate()
	add_child_autofree(face)
	_ivi.counters_fps = Vector3(-123.4, 0.0, 7.0)
	_ivi.publish_state()
	assert_eq(face.counter_text("fwd"), "123")
	assert_true(face.lamp_on("AFT"))
	assert_false(face.lamp_on("FWD"))
	assert_true(face.lamp_on("DN"))
	assert_false(face.lamp_on("L") or face.lamp_on("R"), "no L/R to gain")
	Bus.set_value("elec.bus.main.volts", 0.0)
	_ivi.publish_state()
	assert_eq(face.counter_text("fwd"), "", "dark without main bus power")
