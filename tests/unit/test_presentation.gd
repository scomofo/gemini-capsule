## M5A: the audio director and cabin presentation react to bus state and
## never write truth. Headless: sounds are counted, not played.
extends GutTest

const AUDIO := preload("res://src/presentation/audio_director.gd")
const PRESENT := preload("res://src/presentation/cabin_presentation.gd")
const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func test_switch_kinds_and_button_release_silent() -> void:
	var a: Node = add_child_autofree(AUDIO.new())
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.elec.cb.ace", false)
	Bus.set_value("ctl.ace.mode", 2)
	Bus.set_value("ctl.seq.drogue", true)
	Bus.set_value("ctl.seq.drogue", false)
	Bus.set_value("ctl.hand_controller.pitch", 0.5)
	var c: Dictionary = Bus.get_value("audio.events")
	assert_eq(c.get("click", 0), 1)
	assert_eq(c.get("breaker", 0), 1)
	assert_eq(c.get("rotary", 0), 1)
	assert_eq(c.get("button", 0), 1, "press counted, release silent")
	assert_false(c.has("thump"))
	assert_false(a.enabled, "headless: no playback")


func test_thruster_thump_on_rising_edge_only() -> void:
	add_child_autofree(AUDIO.new())
	Bus.set_value("prop.thruster.oams_5.on", true)
	Bus.set_value("prop.thruster.oams_5.on", true)
	Bus.set_value("prop.thruster.oams_5.on", false)
	Bus.set_value("prop.thruster.oams_5.on", true)
	assert_eq(Bus.get_value("audio.events").get("thump", 0), 2)


func test_events_capcom_and_rumble() -> void:
	var a: Node = add_child_autofree(AUDIO.new())
	Bus.set_value("mission.event.drogue", true)
	Bus.set_value("mission.event.drogue", true)
	Bus.set_value("mission.event.splashdown", true)
	Bus.set_value("comms.capcom.text", "Go for orbit.")
	Bus.set_value("comms.capcom.text", "Go for orbit.")
	Bus.set_value("comms.capcom.text", "Retro one.")
	var c: Dictionary = Bus.get_value("audio.events")
	assert_eq(c.get("shock", 0), 1)
	assert_eq(c.get("splash", 0), 1)
	assert_eq(c.get("quindar", 0), 2)
	Bus.set_value("mission.phase", "launch")
	Bus.set_value("dyn.accel_g", 3.0)
	a._process(0.016)
	assert_almost_eq(Bus.get_value("audio.rumble_gain"), 0.75, 1e-6)
	Bus.set_value("mission.phase", "orbit_coast")
	Bus.set_value("dyn.accel_g", 0.0)
	Bus.set_value("aero.q_dyn_pa", 10000.0)
	a._process(0.016)
	assert_almost_eq(Bus.get_value("audio.rumble_gain"), 0.5, 1e-6)


func test_cabin_presentation_reads_plasma_and_backlight() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var pres := PRESENT.new()
	pres.cabin_path = cabin.get_path()
	add_child_autofree(pres)
	await get_tree().process_frame
	Bus.set_value("elec.load.instr.powered", true)
	assert_true(Bus.get_value("present.backlight"))
	Bus.set_value("aero.plasma", 1.5)
	assert_almost_eq(Bus.get_value("present.plasma"), 1.5, 1e-9)
	assert_gt(pres._plasma_light.light_energy, 0.0)
	var glass := cabin.get_node("HatchL/Plate/Window") as MeshInstance3D
	var pane := glass.material_override as ShaderMaterial
	assert_not_null(pane, "the installed pane uses the dielectric window shader")
	if pane == null:
		return
	assert_eq(pane.get_shader_parameter("plasma_amount"), 1.0, "the shader clamps the glow")
	Bus.set_value("aero.plasma", 0.0)
	assert_eq(pane.get_shader_parameter("plasma_amount"), 0.0)
	assert_eq(pres._plasma_light.light_energy, 0.0)
	Bus.set_value("prop.thruster.rcsa_5.on", true)
	assert_true(Bus.get_value("present.thruster_flicker"))
	# Presentation never wrote truth channels.
	for c in Bus.channels():
		assert_false(c.begins_with("dyn.") or c.begins_with("guid.") or c.begins_with("elec.bus"), c)
