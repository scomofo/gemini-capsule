## The entry scene on the desktop rig, headless: every control from
## controls.csv is built in front of the eye point, a direct orbit start is a
## powered spacecraft (main bus live, cabin lights on, ACE up), and the pad
## start stays cold.
extends GutTest

const MAIN := preload("res://scenes/main.tscn")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _boot(phase: String) -> Node:
	var main = MAIN.instantiate()
	main.start_phase = phase
	add_child_autofree(main)
	SimClock.advance(0.5)
	return main


func test_orbit_start_is_powered_with_controls_in_reach() -> void:
	var main = _boot("orbit_coast")
	assert_eq(Bus.get_value("player.rig"), "desktop", "no runtime here: desktop rig")
	var cam: Camera3D = main.get_node("PlayerAnchor").get_child(0).get_node("Camera3D")
	assert_gt(main._controls.size(), 40, "controls built from controls.csv")
	var near := 0
	for c in main._controls.values():
		if c.global_position.distance_to(cam.global_position) < 1.2:
			near += 1
	assert_eq(near, main._controls.size(), "every control within reach of the eye point")
	assert_gt(Bus.get_value("elec.bus.main.volts", 0.0), 20.0, "main bus live on a direct orbit start")
	assert_true(Bus.get_value("elec.cabin_lights.on", false), "cabin lights on")
	assert_true(main.get_node("CabinLight").visible, "cabin light follows the bus")
	assert_true(Bus.get_value("ace.active", false), "ACE powered")
	assert_eq(main._controls["AttControl"].position_index, 2, "RATE CMD selected")


func test_pad_start_is_cold() -> void:
	var main = _boot("prelaunch")
	assert_eq(Bus.get_value("mission.phase"), "prelaunch")
	assert_almost_eq(Bus.get_value("elec.bus.main.volts", 0.0), 0.0, 1e-6, "no batteries on the bus until the crew switches them")
	assert_false(main.get_node("CabinLight").visible)
