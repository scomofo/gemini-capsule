## M3A: every control and instrument family has deterministic state, a bus
## binding, and the desktop/XR actuation contract.
extends GutTest

const TOGGLE := preload("res://scenes/controls/toggle_switch.tscn")
const ROTARY := preload("res://scenes/controls/rotary_switch.tscn")
const PUSHBUTTON := preload("res://scenes/controls/pushbutton.tscn")
const BREAKER := preload("res://scenes/controls/circuit_breaker.tscn")
const GAUGE := preload("res://scenes/instruments/gauge_round.tscn")
const NUMERIC := preload("res://scenes/instruments/numeric_display.tscn")
const FLAG := preload("res://scenes/instruments/flag_indicator.tscn")
const LAMP := preload("res://scenes/instruments/lamp.tscn")


func before_each() -> void:
	Bus.reset()


func _add(scene: PackedScene, props: Dictionary) -> Node:
	var n := scene.instantiate()
	for k in props:
		n.set(k, props[k])
	add_child_autofree(n)
	return n


# --- toggles ---

func test_guarded_toggle_needs_guard_lifted_first() -> void:
	var sw := _add(TOGGLE, {"channel": "t", "guarded": true})
	assert_false(sw.guard_open)
	sw.actuate(1)
	assert_true(sw.guard_open, "first push lifts the guard")
	assert_eq(Bus.get_value("t"), 0, "lever did not move")
	sw.actuate(1)
	assert_eq(Bus.get_value("t"), 1)
	sw.actuate(-1)
	assert_eq(Bus.get_value("t"), 0)
	sw.actuate(-1)
	assert_false(sw.guard_open, "pushing down at 0 closes the guard")
	assert_almost_eq(sw.get_node("Guard").rotation.x, 0.0, 1e-6)


func test_guard_closes_over_a_momentary_switch_centre() -> void:
	var sw := _add(TOGGLE, {"channel": "g", "positions": 3, "labels": PackedStringArray(["RGS", "-", "IGS"]),
		"values": PackedInt32Array([1, 0, 2]), "initial_position": 1, "momentary_positions": PackedInt32Array([0]),
		"rest_position": 1, "guarded": true, "guard_close_position": 1})
	assert_eq(Bus.get_value("g"), 0)
	sw.actuate(1)
	assert_true(sw.guard_open)
	sw.actuate(1)
	assert_eq(Bus.get_value("g"), 2, "IGS")
	sw.actuate(0)
	assert_eq(Bus.get_value("g"), 1, "cycling on from IGS reaches momentary RGS")
	sw.release()
	assert_eq(Bus.get_value("g"), 0, "RGS springs back to the centre")
	sw.actuate(-1)
	assert_false(sw.guard_open, "pushing down at the centre closes the guard")


func test_channel_guard_is_fixed_geometry() -> void:
	var sw := _add(TOGGLE, {"channel": "c", "channel_guard": true})
	assert_not_null(sw.get_node_or_null("ChannelGuard/Left"))
	assert_not_null(sw.get_node_or_null("ChannelGuard/Bridge"))
	sw.actuate(1)
	assert_eq(Bus.get_value("c"), 1, "the channel guard does not block the lever")


func test_lever_lock_needs_pull_then_move() -> void:
	var sw := _add(TOGGLE, {"channel": "t", "lever_lock": true})
	sw.actuate(1)
	assert_eq(Bus.get_value("t"), 0, "first actuation only unlocks")
	assert_true(sw.is_unlocked())
	sw.actuate(1)
	assert_eq(Bus.get_value("t"), 1)
	assert_false(sw.is_unlocked(), "re-locks after moving")


func test_momentary_toggle_springs_back_on_release() -> void:
	var sw := _add(TOGGLE, {"channel": "t", "positions": 3, "initial_position": 1,
		"rest_position": 1, "momentary_positions": PackedInt32Array([2])})
	sw.actuate(1)
	assert_eq(Bus.get_value("t"), 2)
	sw.release()
	assert_eq(Bus.get_value("t"), 1, "momentary position returns to rest")
	sw.actuate(-1)
	sw.release()
	assert_eq(Bus.get_value("t"), 0, "non-momentary position holds")


func test_far_field_click_releases_after_hold() -> void:
	var sw := _add(TOGGLE, {"channel": "t", "positions": 2, "rest_position": 0,
		"momentary_positions": PackedInt32Array([1]), "far_hold_s": 0.05})
	sw.actuate_far(1)
	assert_eq(Bus.get_value("t"), 1)
	await wait_seconds(0.2)
	assert_eq(Bus.get_value("t"), 0)


func test_touch_direction_defaults_to_vertical_crossing() -> void:
	var sw := _add(TOGGLE, {})
	assert_eq(sw._touch_direction(Vector3(0, 1, 0)), 1)
	assert_eq(sw._touch_direction(Vector3(0, -1, 0)), -1)


# --- rotary ---

func test_rotary_steps_and_clamps() -> void:
	var r := _add(ROTARY, {"channel": "r", "positions": 4, "detent_deg": 30.0, "start_angle_deg": -45.0})
	assert_eq(Bus.get_value("r"), 0)
	assert_almost_eq(r.knob_angle_deg(), -45.0, 1e-4)
	r.actuate(1)
	r.actuate(1)
	assert_eq(Bus.get_value("r"), 2)
	assert_almost_eq(r.knob_angle_deg(), 15.0, 1e-4)
	r.actuate(1); r.actuate(1); r.actuate(1)
	assert_eq(Bus.get_value("r"), 3, "clamps at the CW stop")
	r.actuate(0)
	assert_eq(Bus.get_value("r"), 0, "far-field click wraps")
	assert_eq(r._touch_direction(Vector3(1, 0, 0)), 1, "finger left-to-right is clockwise")
	assert_eq(r._touch_direction(Vector3(-1, 0, 0)), -1)


# --- pushbutton ---

func test_momentary_pushbutton() -> void:
	var b := _add(PUSHBUTTON, {"channel": "b"})
	assert_false(Bus.get_value("b"))
	b.press()
	assert_true(Bus.get_value("b"))
	assert_lt(b.get_node("Cap").position.z, 0.009)
	b.release()
	assert_false(Bus.get_value("b"))
	assert_eq(b._touch_direction(Vector3(0, 0, -1)), -1, "pushing into the panel presses")
	assert_eq(b._touch_direction(Vector3(0, 1, 0)), 0, "brushing across does nothing")


func test_guarded_pushbutton_needs_its_cover_lifted_first() -> void:
	var b := _add(PUSHBUTTON, {"channel": "b", "guarded": true})
	assert_false(b.guard_open)
	b.press()
	assert_false(Bus.get_value("b"), "no press through the closed cover")
	b.release()
	b.actuate(-1)
	assert_true(b.guard_open, "the first actuation lifts the cover")
	assert_false(Bus.get_value("b"), "lifting the cover presses nothing")
	b.release()
	assert_gt(b.get_node("Guard/Hinge").rotation.x, 1.0, "cover swung up about its hinge")
	b.actuate(0)
	assert_true(Bus.get_value("b"), "a press registers with the cover up")
	b.release()
	assert_false(Bus.get_value("b"))
	assert_true(b.guard_open, "the cover stays up after a press")
	b.actuate(1)
	assert_false(b.guard_open, "wheel-up / a sideways flick closes it")
	assert_almost_eq(b.get_node("Guard/Hinge").rotation.x, 0.0, 1e-6)
	assert_eq(b._touch_direction(Vector3(0, 1, 0)), 1, "a crossing along the face flips the cover")
	assert_eq(b._touch_direction(Vector3(0, 0, -1)), -1)


func test_pushbutton_cover_hinge_sides() -> void:
	var left := _add(PUSHBUTTON, {"channel": "l", "guarded": true, "guard_hinge": "left"})
	var top := _add(PUSHBUTTON, {"channel": "t", "guarded": true, "guard_hinge": "top"})
	var plain := _add(PUSHBUTTON, {"channel": "p"})
	var hinge_l: Vector3 = left.get_node("Guard/Hinge").global_position - left.global_position
	var hinge_t: Vector3 = top.get_node("Guard/Hinge").global_position - top.global_position
	assert_lt(hinge_l.x, -0.01, "hinged on the left")
	assert_gt(hinge_t.y, 0.009, "hinged above")
	assert_null(plain.get_node_or_null("Guard"), "no cover unless guarded")


func test_latching_pushbutton_and_lamp() -> void:
	var b := _add(PUSHBUTTON, {"channel": "b", "latching": true, "lamp_channel": "l"})
	b.press(); b.release()
	assert_true(Bus.get_value("b"))
	b.press(); b.release()
	assert_false(Bus.get_value("b"))
	Bus.set_value("l", true)
	assert_gt(b._lamp_mat.emission_energy_multiplier, 0.0)


# --- breaker ---

func test_circuit_breaker_push_pull() -> void:
	var cb := _add(BREAKER, {"channel": "cb"})
	assert_true(Bus.get_value("cb"), "default closed")
	cb.actuate(1)
	assert_false(Bus.get_value("cb"), "pull opens")
	assert_almost_eq(cb.get_node("Stem").position.z, 0.010, 1e-6)
	cb.actuate(-1)
	assert_true(Bus.get_value("cb"), "push closes")
	cb.actuate(0)
	assert_false(Bus.get_value("cb"), "click toggles")
	assert_eq(cb._touch_direction(Vector3(0, 0, -1)), -1)
	assert_eq(cb._touch_direction(Vector3(0, 0, 1)), 0, "drawing the finger back out never opens it (the push-pull breaker's no-brush rule)")


func test_open_breaker_kills_cabin_lights() -> void:
	SimClock.reset()
	var elec := preload("res://src/systems/electrical.gd").new()
	add_child_autofree(elec)
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.elec.cabin_lights", 1)
	SimClock.advance(0.1)
	assert_true(Bus.get_value("elec.cabin_lights.on"))
	Bus.set_value("ctl.elec.cb.cabin_lights", false)
	SimClock.advance(0.1)
	assert_false(Bus.get_value("elec.cabin_lights.on"))


# --- gauge ---

func test_gauge_linear_mapping_and_units() -> void:
	var g := _add(GAUGE, {"channel": "v", "converter": "pa_to_psi", "min_value": 0.0, "max_value": 15.0,
		"min_angle_deg": -120.0, "max_angle_deg": 120.0})
	Bus.set_value("v", Units.psi_to_pa(7.5))
	assert_almost_eq(g.value, 7.5, 1e-9)
	assert_almost_eq(g.angle_for(7.5), 0.0, 1e-9)
	assert_almost_eq(rad_to_deg(g.get_node("Needle").rotation.z), 0.0, 1e-6)
	Bus.set_value("v", Units.psi_to_pa(15.0))
	assert_almost_eq(rad_to_deg(g.get_node("Needle").rotation.z), -120.0, 1e-4)
	Bus.set_value("v", Units.psi_to_pa(99.0))
	assert_almost_eq(g.angle_for(g.value), 120.0, 1e-9, "clamps at full scale")


func test_gauge_nonlinear_calibration_and_power() -> void:
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.5, 0.8))
	curve.add_point(Vector2(1, 1))
	var g := _add(GAUGE, {"channel": "v", "min_value": 0.0, "max_value": 10.0,
		"min_angle_deg": 0.0, "max_angle_deg": 100.0, "calibration": curve, "power_channel": "p"})
	Bus.set_value("v", 5.0)
	assert_almost_eq(g.angle_for(5.0), 80.0, 0.5)
	var middle: Vector3 = g.get_node("Numerals/N5").position
	assert_almost_eq(rad_to_deg(atan2(middle.x, middle.y)), 80.0, 0.5, "printed scale follows the non-linear calibration")
	assert_gt(middle.z, 0.0075, "scale clears the dial face")
	assert_eq(g.get_node("Numerals/N5").text, "5", "numeral uses display units")
	Bus.set_value("p", 0.0)
	assert_almost_eq(g.angle_for(5.0), 0.0, 1e-9, "unpowered parks at min")
	assert_almost_eq(g.scale_angle_for(5.0), 80.0, 0.5, "power loss does not park the scale")
	assert_eq(g.get_node("Numerals/N5").position, middle, "printed scale stays fixed")
	Bus.set_value("p", 28.0)
	assert_almost_eq(g.angle_for(5.0), 80.0, 0.5)


func test_gauge_second_needle() -> void:
	var g := _add(GAUGE, {"channel": "a", "channel2": "b", "min_value": 0.0, "max_value": 1.0,
		"min_angle_deg": 0.0, "max_angle_deg": 90.0})
	assert_true(g.get_node("Needle2").visible)
	Bus.set_value("b", 0.5)
	assert_almost_eq(rad_to_deg(g.get_node("Needle2").rotation.z), -45.0, 1e-4)


# --- numeric display and flag ---

func test_numeric_display_format_units_and_power() -> void:
	var d := _add(NUMERIC, {"channel": "alt", "converter": "m_to_nmi", "format": "%03.0f", "power_channel": "p"})
	Bus.set_value("alt", Units.nmi_to_m(87.4))
	assert_eq(d.text(), "087")
	assert_eq(d.get_node("Label").text, "087")
	Bus.set_value("p", 5.0)
	assert_eq(d.text(), "-----")


func test_flag_indicator_inverted() -> void:
	var f := _add(FLAG, {"channel": "elec.bus.main.volts", "inverted": true, "threshold": 20.0})
	Bus.set_value("elec.bus.main.volts", 0.0)
	assert_true(f.shown, "OFF flag shows when unpowered")
	Bus.set_value("elec.bus.main.volts", 28.0)
	assert_false(f.shown)


func test_lamp_press_to_test() -> void:
	var l := _add(LAMP, {"channel": "x"})
	assert_false(l.lit)
	Bus.set_value("sys.lamp_test", true)
	assert_true(l.lit)
	Bus.set_value("sys.lamp_test", false)
	assert_false(l.lit)
	Bus.set_value("x", true)
	Bus.set_value("sys.lamp_test", true)
	Bus.set_value("sys.lamp_test", false)
	assert_true(l.lit, "source state survives the test")
