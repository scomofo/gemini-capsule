## The pedestal PLATFORM selector (SEDR 300 Fig. 3-5 sheet 3): OFF, CAGE,
## SEF, ORB RATE, BEF, CAGE, FREE choose the platform reference guidance
## publishes for PLATFORM mode and the FDI needles.
extends GutTest

const Guidance := preload("res://src/systems/guidance.gd")
const ROTARY := preload("res://scenes/controls/rotary_switch.tscn")

var _g: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_g = Guidance.new()
	add_child_autofree(_g)
	Bus.set_value("elec.load.platform.powered", true)
	Bus.set_value("guid.att.lvlh", Quaternion.IDENTITY)
	_set_orbit(0.0)


## Circular equatorial orbit state at [param deg] along track.
func _set_orbit(deg: float) -> void:
	var a := deg_to_rad(deg)
	var r := 6.7e6
	var v := 7700.0
	Bus.set_value("dyn.r_eci_m", [r * cos(a), r * sin(a), 0.0])
	Bus.set_value("dyn.v_eci_mps", [-v * sin(a), v * cos(a), 0.0])


func _mode(m: int) -> void:
	Bus.set_value("ctl.platform.mode", m)
	_g.tick(0.02)


func _target_angle_deg(to: Quaternion) -> float:
	var t: Quaternion = Bus.get_value("guid.platform.target")
	return rad_to_deg(t.angle_to(to))


func test_off_and_cage_give_no_reference() -> void:
	_mode(Guidance.Platform.OFF)
	# OFF is the electrical switch; guidance sees the load unpowered.
	Bus.set_value("elec.load.platform.powered", false)
	_g.tick(0.02)
	assert_false(Bus.get_value("guid.platform.valid"))
	Bus.set_value("elec.load.platform.powered", true)
	_mode(Guidance.Platform.CAGE)
	assert_false(Bus.get_value("guid.platform.valid"), "caged gimbals give no attitude reference")
	assert_null(Bus.get_value("guid.platform.target"))


func test_sef_and_orb_rate_hold_lvlh_and_bef_the_retro_attitude() -> void:
	_mode(Guidance.Platform.SEF)
	assert_true(Bus.get_value("guid.platform.valid"))
	assert_almost_eq(_target_angle_deg(Quaternion.IDENTITY), 0.0, 1e-4)
	_mode(Guidance.Platform.ORB_RATE)
	assert_almost_eq(_target_angle_deg(Quaternion.IDENTITY), 0.0, 1e-4)
	_mode(Guidance.Platform.BEF)
	assert_almost_eq(_target_angle_deg(_g.retro_attitude()), 0.0, 1e-4)


func test_retro_bias_moves_the_reference_to_retro_attitude() -> void:
	Bus.set_value("seq.retro_bias_selected", true)
	_mode(Guidance.Platform.SEF)
	assert_almost_eq(_target_angle_deg(_g.retro_attitude()), 0.0, 1e-4,
		"IND RETRO ATT nulls the needles at retro attitude (SEDR 300 p. 4-53)")


func test_free_holds_the_reference_in_inertial_space() -> void:
	_mode(Guidance.Platform.FREE)
	assert_almost_eq(_target_angle_deg(Quaternion.IDENTITY), 0.0, 1e-4, "starts where it was")
	_set_orbit(10.0)
	_g.tick(0.02)
	assert_almost_eq(_target_angle_deg(Quaternion.IDENTITY), 10.0, 1e-3,
		"the local vertical turns 10 deg away from the inertially held reference")
	var saved: Dictionary = _g.snapshot()
	assert_true(saved.has("free_reference"))
	_mode(Guidance.Platform.SEF)
	assert_false(_g.snapshot().has("free_reference"), "leaving FREE drops the held reference")
	Bus.set_value("ctl.platform.mode", Guidance.Platform.FREE)
	_g.restore(saved)
	_g.publish_state()
	assert_almost_eq(_target_angle_deg(Quaternion.IDENTITY), 10.0, 1e-3, "the held reference survives a restore")


func test_the_selector_publishes_the_drawn_detents() -> void:
	var knob: Node3D = ROTARY.instantiate()
	knob.channel = "ctl.test.platform"
	knob.positions = 7
	knob.labels = PackedStringArray(["OFF", "CAGE", "SEF", "ORB RATE", "BEF", "CAGE", "FREE"])
	knob.values = PackedInt32Array([0, 1, 2, 3, 4, 1, 5])
	knob.detent_deg = 45.0
	knob.start_angle_deg = -135.0
	add_child_autofree(knob)
	knob.set_position_index(3)
	assert_eq(Bus.get_value("ctl.test.platform"), Guidance.Platform.ORB_RATE)
	assert_almost_eq(knob.knob_angle_deg(), 0.0, 1e-6, "ORB RATE at the top")
	knob.set_position_index(5)
	assert_eq(Bus.get_value("ctl.test.platform"), Guidance.Platform.CAGE, "both CAGE detents cage")
