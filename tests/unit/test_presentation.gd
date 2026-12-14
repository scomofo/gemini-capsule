## M5A: the audio director and cabin presentation react to bus state and
## never write truth. Headless: sounds are counted, not played.
extends GutTest

const AUDIO := preload("res://src/presentation/audio_director.gd")
const PRESENT := preload("res://src/presentation/cabin_presentation.gd")
const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func test_old_flight_ignores_the_replacement_controls_before_queue_free() -> void:
	var old: Node = autofree(AUDIO.new())
	add_child(old)
	remove_child(old)
	Bus.reset()
	var current: Node = add_child_autofree(AUDIO.new())
	Bus.set_value("ctl.elec.main_batt_1", 1)
	assert_true(old.counts.is_empty())
	assert_eq(current.counts.get("click", 0), 1)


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
	pres._process(0.0)
	assert_eq(pres._plasma_lights.size(), 2)
	for i in pres._plasma_lights.size():
		var lamp: SpotLight3D = pres._plasma_lights[i]
		var window: Node3D = pres._windows[i]
		assert_gt(lamp.light_energy, 0.0)
		assert_true(lamp.visible)
		assert_almost_eq(lamp.global_basis.z.dot(window.global_basis.y), 1.0, 1e-5, "inward spill")
		assert_lt(lamp.global_position.distance_to(window.global_position), 0.03)
	var glass := cabin.get_node("HatchL/Plate/Window") as MeshInstance3D
	var pane := glass.material_override as ShaderMaterial
	assert_not_null(pane, "the installed pane uses the dielectric window shader")
	if pane == null:
		return
	assert_eq(pane.get_shader_parameter("plasma_amount"), 1.5, "retain the high heating range")
	Bus.set_value("aero.plasma", 3.0)
	assert_eq(pane.get_shader_parameter("plasma_amount"), 3.0)
	Bus.set_value("aero.plasma", 0.0)
	assert_eq(pane.get_shader_parameter("plasma_amount"), 0.0)
	for lamp in pres._plasma_lights:
		assert_eq(lamp.light_energy, 0.0)
		assert_false(lamp.visible)
	Bus.set_value("prop.thruster.rcsa_5.on", true)
	assert_true(Bus.get_value("present.thruster_flicker"))
	# Presentation never wrote truth channels.
	for c in Bus.channels():
		assert_false(c.begins_with("dyn.") or c.begins_with("guid.") or c.begins_with("elec.bus"), c)


func test_checkpoint_discards_the_previous_interior_cubemap() -> void:
	var pres := PRESENT.new()
	add_child_autofree(pres)
	var old := pres._probe
	pres.reset_reflections()
	assert_false(old.is_inside_tree())
	assert_true(old.is_queued_for_deletion())
	assert_ne(pres._probe, old)
	assert_true(pres._probe.is_inside_tree())
	assert_eq(pres._probe.update_mode, ReflectionProbe.UPDATE_ONCE)


func test_hot_state_before_panes_are_collected_and_on_seek() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	Bus.set_value("aero.plasma", 2.25)
	var pres := PRESENT.new()
	pres.cabin_path = cabin.get_path()
	add_child_autofree(pres)
	await get_tree().process_frame
	SimClock.get_seconds = 1322.5
	pres._process(0.0)
	for side in ["HatchL", "HatchR"]:
		var mat: ShaderMaterial = cabin.get_node(side + "/Plate/Window").material_override
		assert_eq(mat.get_shader_parameter("plasma_amount"), 2.25)
		var phase: float = mat.get_shader_parameter("flow_phase")
		pres._process(0.1)
		assert_eq(mat.get_shader_parameter("flow_phase"), phase, "stationary clock")
		SimClock.get_seconds += 1.0
		pres._process(0.0)
		assert_ne(mat.get_shader_parameter("flow_phase"), phase)
		SimClock.get_seconds -= 1.0
		pres._process(0.0)
		assert_eq(mat.get_shader_parameter("flow_phase"), phase, "same phase after seek")


func test_static_fittings_match_their_panel_and_leave_levers_live() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var controls := CockpitLayout.load_default().build(cabin)
	var control: Node3D = controls["MainBatt1"]
	var fitting := control.get_node("Flange") as MeshInstance3D
	var before := fitting.global_transform
	var pres := PRESENT.new()
	pres.cabin_path = cabin.get_path()
	add_child_autofree(pres)
	await get_tree().process_frame
	var batch := control.get_parent().get_node_or_null("FlangeInstances") as MultiMeshInstance3D
	assert_not_null(batch)
	if batch == null:
		return
	assert_false(fitting.visible)
	assert_true(batch.multimesh.mesh == fitting.mesh)
	# Dummy rendering returns identity on every GPU instance readback.
	# Check the actual CPU transform submitted to the panel-local multimesh.
	assert_gt(batch.multimesh.instance_count, 2)
	assert_true((batch.global_transform * PRESENT._panel_local(fitting)).is_equal_approx(before))
	var lever: Node3D = control.get_node("Lever")
	var old := lever.transform
	control.set_position_index(2)
	assert_true(lever.is_visible_in_tree())
	assert_false(lever.transform.is_equal_approx(old))
