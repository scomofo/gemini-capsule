## Exercise the installed switches through the bus to the real lens material.
extends GutTest

func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _installed() -> Dictionary:
	var runtime := _runtime()
	var installed := runtime.controls.duplicate()
	installed["BtryPwr"] = runtime.cabin.panel_node("CentreInstrumentPanel").get_node("BtryPwr")
	installed["_runtime"] = runtime
	return installed


func _runtime() -> SimRuntime:
	var runtime := SimRuntime.build(self)
	autofree(runtime.cabin)
	autofree(runtime.dynamics)
	autofree(runtime.sequencer)
	for system in runtime.systems.values():
		autofree(system)
	return runtime


func _power_main(installed: Dictionary) -> void:
	installed["MainBatt1"].actuate(1)
	installed["_runtime"].systems["electrical"].tick(0.0)


func _material(control: Node3D) -> StandardMaterial3D:
	var face: MeshInstance3D = control.get_node("Cap/Mesh" if control is ControlBase else "Mesh")
	return face.material_override


func _legend(control: Node3D) -> Label3D:
	return control.get_node("Cap/FaceLegend" if control is ControlBase else "Mesh/FaceLegend")


func test_installed_brightness_switch_changes_both_lenses_without_changing_cues() -> void:
	var installed := _installed()
	_power_main(installed)
	var brightness: Node3D = installed["SeqLightsBright"]
	var cue_switch: Node3D = installed["IndRetroAtt"]
	var indicator: Node3D = installed["BtryPwr"]
	for control in [cue_switch, indicator]:
		assert_eq(control.power_channel, "elec.feed.seq_lights.powered", "normal feed passes through CB6-1")
		assert_eq(control.test_power_channel, "elec.bus.main.powered", "lamp test retains its separate direct main-bus path")
	assert_eq(brightness.labels, PackedStringArray(["DIM", "BRIGHT"]))
	assert_eq(brightness.position_index, 1, "the installed initial position is BRIGHT")
	Bus.set_value("seq.ind.ind_retro_att", 1)
	Bus.set_value("seq.ind.btry_pwr", 2)
	var switch_colour := _material(cue_switch).albedo_color
	var indicator_colour := _material(indicator).albedo_color
	var switch_legend := _legend(cue_switch).modulate
	var indicator_legend := _legend(indicator).modulate
	for control in [cue_switch, indicator]:
		assert_eq(_material(control).emission_energy_multiplier, 3.0)
	brightness.actuate(-1)
	assert_eq(Bus.get_value("ctl.seq.lights_bright"), 0, "physical DIM actuation reaches the command bus")
	for control in [cue_switch, indicator]:
		assert_eq(_material(control).emission_energy_multiplier, 0.75, "estimated DIM presentation is visibly lower")
	assert_eq(cue_switch.state, 1)
	assert_eq(indicator.state, 2)
	assert_eq(_material(cue_switch).albedo_color, switch_colour)
	assert_eq(_material(indicator).albedo_color, indicator_colour)
	assert_eq(_legend(cue_switch).modulate, switch_legend)
	assert_eq(_legend(indicator).modulate, indicator_legend)
	# A subsequent cue refresh must continue to use DIM.
	Bus.set_value("seq.ind.ind_retro_att", 2)
	Bus.set_value("seq.ind.btry_pwr", 1)
	for control in [cue_switch, indicator]:
		assert_eq(_material(control).emission_energy_multiplier, 0.75)
	brightness.actuate(1)
	assert_eq(Bus.get_value("ctl.seq.lights_bright"), 1)
	for control in [cue_switch, indicator]:
		assert_eq(_material(control).emission_energy_multiplier, 3.0)


func test_installed_lamp_test_bypasses_dim_and_dark_state_stays_dark() -> void:
	var installed := _installed()
	_power_main(installed)
	var brightness: Node3D = installed["SeqLightsBright"]
	var lamp_test: Node3D = installed["SeqLightsTest"]
	var lights := [installed["IndRetroAtt"], installed["BtryPwr"]]
	Bus.set_value("seq.ind.ind_retro_att", 0)
	Bus.set_value("seq.ind.btry_pwr", 0)
	brightness.actuate(-1)
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 0.0, "DIM does not energize a dark lamp")
		assert_eq(_legend(light).modulate, CabinMaterials.lettering_colour())
	lamp_test.actuate(1)
	assert_eq(Bus.get_value("ctl.seq.lights_test"), 0, "physical AMBER test selected (lever up, as drawn)")
	for light in lights:
		assert_eq(light.state, 0, "test does not rewrite the sequence state")
		assert_eq(_material(light).emission, light.amber_colour)
		assert_eq(_material(light).emission_energy_multiplier, 3.0, "test power bypasses the DIM resistor")
	brightness.actuate(1)
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 3.0, "BRIGHT selection leaves test output unchanged")
	lamp_test.actuate(-1)
	lamp_test.actuate(-1)
	assert_eq(Bus.get_value("ctl.seq.lights_test"), 2)
	for light in lights:
		assert_eq(_material(light).emission, light.green_colour)
		assert_eq(_material(light).emission_energy_multiplier, 3.0)
	brightness.actuate(-1)
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 3.0, "the green test also bypasses DIM")
	lamp_test.actuate(1)
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 0.0, "OFF test restores the underlying dark condition")
		assert_eq(_legend(light).modulate, CabinMaterials.lettering_colour())
	brightness.actuate(1)
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 0.0, "BRIGHT also cannot energize a dark lamp")


func test_checkpoint_restore_republishes_dim_to_existing_materials_and_physical_control() -> void:
	var runtime := _runtime()
	runtime.sequencer.start("orbit_coast")
	var brightness: Node3D = runtime.controls["SeqLightsBright"]
	var sequence: Node = runtime.systems["sequence_control"]
	var cue_switch: Node3D = runtime.controls["IndRetroAtt"]
	var indicator: Node3D = runtime.cabin.panel_node("CentreInstrumentPanel").get_node("BtryPwr")
	brightness.actuate(-1)
	for i in range(1, 5):
		runtime.controls["MainBatt%d" % i].actuate(1)
	runtime.systems["electrical"].tick(0.0)
	runtime.controls["SquibBatt3"].actuate(1)
	runtime.systems["electrical"].tick(0.0)
	sequence.latched["ind_retro_att"] = true
	sequence.publish_state()
	var saved := runtime.snapshot()
	brightness.actuate(1)
	sequence.latched["ind_retro_att"] = false
	sequence.publish_state()
	assert_eq(_material(indicator).emission_energy_multiplier, 3.0)
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_eq(brightness.position_index, 0)
	assert_eq(Bus.get_value("ctl.seq.lights_bright"), 0)
	for light in [cue_switch, indicator]:
		assert_eq(light.state, 2, "source-owned confirmation survives restore")
		assert_eq(_material(light).emission_energy_multiplier, 0.75, "existing subscribers show restored DIM")
	brightness.actuate(1)
	for light in [cue_switch, indicator]:
		assert_eq(_material(light).emission_energy_multiplier, 3.0, "restored physical control remains live")


func test_installed_main_battery_controls_gate_normal_and_test_light_without_erasing_cues() -> void:
	var installed := _installed()
	var runtime: SimRuntime = installed["_runtime"]
	var brightness: Node3D = installed["SeqLightsBright"]
	var lamp_test: Node3D = installed["SeqLightsTest"]
	var lights := [installed["IndRetroAtt"], installed["BtryPwr"]]
	Bus.set_value("seq.ind.ind_retro_att", 1)
	Bus.set_value("seq.ind.btry_pwr", 2)
	assert_false(Bus.get_value("elec.bus.main.powered", false))
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 0.0, "stored cues cannot illuminate an unpowered lens")
		assert_eq(_legend(light).modulate, CabinMaterials.lettering_colour())
	lamp_test.actuate(1)
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 0.0, "lamp testing cannot create power")
	brightness.actuate(-1)
	_power_main(installed)
	assert_true(Bus.get_value("elec.bus.main.powered"))
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 3.0, "the active test appears when physical battery power returns")
		assert_eq(_material(light).emission, light.amber_colour)
	lamp_test.actuate(-1)
	assert_eq(lights[0].state, 1)
	assert_eq(lights[1].state, 2)
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 0.75, "normal DIM indication returns after the test")
	installed["MainBatt1"].actuate(-1)
	runtime.systems["electrical"].tick(0.0)
	assert_false(Bus.get_value("elec.bus.main.powered"))
	brightness.actuate(1)
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 0.0, "brightness cannot override loss of supply")
	_power_main(installed)
	for light in lights:
		assert_eq(_material(light).emission_energy_multiplier, 3.0, "cue state is retained across supply loss")
	assert_eq(lights[0].state, 1)
	assert_eq(lights[1].state, 2)


func test_green_only_indicator_ignores_amber_test_without_erasing_normal_green() -> void:
	var indicator: Node3D = preload("res://scenes/instruments/telelight_indicator.tscn").instantiate()
	indicator.channel = "test.sep_indication"
	indicator.label = "SEP SPCFT"
	indicator.amber_test_enabled = false
	indicator.power_channel = "test.normal_feed"
	indicator.test_power_channel = "test.test_feed"
	add_child_autofree(indicator)
	Bus.set_value("test.normal_feed", true)
	Bus.set_value("test.test_feed", true)
	Bus.set_value("ctl.seq.lights_bright", 0)
	Bus.set_value("ctl.seq.lights_test", 0)
	assert_eq(_material(indicator).emission_energy_multiplier, 0.0, "green-only lamp has no amber-test bulb")
	Bus.set_value("test.sep_indication", 2)
	assert_eq(_material(indicator).emission, indicator.green_colour)
	assert_eq(_material(indicator).emission_energy_multiplier, 0.75, "AMBER test does not hide a powered normal green indication")
	Bus.set_value("ctl.seq.lights_test", 2)
	assert_eq(_material(indicator).emission_energy_multiplier, 3.0, "RED & GREEN test uses the independent full-output feed")
	Bus.set_value("test.test_feed", false)
	assert_eq(_material(indicator).emission_energy_multiplier, 0.75, "an unavailable test feed does not kill the normal feed")
	Bus.set_value("test.normal_feed", false)
	assert_eq(_material(indicator).emission_energy_multiplier, 0.0)
	assert_eq(indicator.state, 2, "supply loss does not change physical separation truth")
	Bus.set_value("test.test_feed", true)
	assert_eq(_material(indicator).emission_energy_multiplier, 3.0, "independent test power works with normal supply absent")


func test_installed_sep_spcft_keeps_push_action_and_green_only_test_behavior() -> void:
	var installed := _installed()
	assert_true(installed.has("SepSpcft"), "the source-backed SEP SPCFT switch is installed")
	if not installed.has("SepSpcft"):
		return
	_power_main(installed)
	var separation: Node3D = installed["SepSpcft"]
	var brightness: Node3D = installed["SeqLightsBright"]
	var lamp_test: Node3D = installed["SeqLightsTest"]
	assert_true(separation is ControlBase, "SEP SPCFT retains its integral push switch")
	assert_false(separation.amber_test_enabled, "the installed green-only face has no AMBER-test illumination")
	assert_eq(separation.power_channel, "elec.feed.seq_lights.powered")
	assert_eq(separation.test_power_channel, "elec.bus.main.powered")
	Bus.set_value(separation.state_channel, 0)
	brightness.actuate(-1)
	lamp_test.actuate(1)
	assert_eq(_material(separation).emission_energy_multiplier, 0.0)
	watch_signals(separation)
	separation.press()
	assert_true(Bus.get_value(separation.channel), "crew action reaches its separate command channel")
	assert_signal_emit_count(separation, "activated", 1)
	assert_eq(separation.state, 0, "pressing alone cannot fabricate the separation confirmation")
	separation.release()
	assert_false(Bus.get_value(separation.channel))
	Bus.set_value(separation.state_channel, 2)
	assert_eq(_material(separation).emission, separation.green_colour)
	assert_eq(_material(separation).emission_energy_multiplier, 0.75, "AMBER test preserves an existing normal green")
	lamp_test.actuate(-1)
	lamp_test.actuate(-1)
	assert_eq(_material(separation).emission_energy_multiplier, 3.0, "RED & GREEN test bypasses DIM")
	installed["MainBatt1"].actuate(-1)
	installed["_runtime"].systems["electrical"].tick(0.0)
	assert_eq(_material(separation).emission_energy_multiplier, 0.0, "installed test still needs electrical power")
	assert_eq(separation.state, 2, "supply loss preserves the separation state")
	_power_main(installed)
	assert_eq(_material(separation).emission_energy_multiplier, 3.0)
	lamp_test.actuate(1)
	assert_eq(_material(separation).emission_energy_multiplier, 0.75, "normal DIM resumes after testing")


func _insertion_runtime(armed: bool) -> SimRuntime:
	var runtime := _runtime()
	runtime.sequencer.start("insertion")
	runtime.controls["MainBatt1"].actuate(1)
	runtime.controls["SquibBatt1"].actuate(1)
	runtime.controls["SquibBatt1"].actuate(1)
	if armed:
		runtime.controls["BoostInsertArm"].actuate(1)
	runtime.systems["electrical"].tick(0.0)
	runtime.systems["sequence_control"].tick(0.0)
	return runtime


func test_restored_pressed_sep_can_release_and_cancel_the_unconsumed_edge() -> void:
	var runtime := _insertion_runtime(true)
	var separation: Node3D = runtime.controls["SepSpcft"]
	var sequence: Node = runtime.systems["sequence_control"]
	var rest_z: float = separation.get_node("Cap").position.z
	watch_signals(separation)
	separation.press()
	var saved := runtime.snapshot()
	separation.release()
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_true(separation.value)
	assert_true(separation.pressed, "restored value also restores the mechanical pressed state")
	assert_true(Bus.get_value(separation.channel))
	assert_almost_eq(separation.get_node("Cap").position.z, rest_z - 0.003, 0.000001)
	assert_signal_emit_count(separation, "activated", 1, "restoring is not another crew press")
	assert_false(sequence.snapshot()["previous_inputs"][separation.channel], "pending edge remains pending")
	separation.release()
	assert_false(separation.pressed)
	assert_false(separation.value)
	assert_false(Bus.get_value(separation.channel), "release after restore cannot leave the command stuck high")
	assert_almost_eq(separation.get_node("Cap").position.z, rest_z, 0.000001)
	sequence.tick(0.0)
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "release before sampling cancels the pending physical press")
	assert_eq(separation.state, 0, "restoring the switch does not invent a separation indication")


func test_restoring_released_sep_raises_a_currently_pressed_cap_without_activation() -> void:
	var runtime := _insertion_runtime(true)
	var separation: Node3D = runtime.controls["SepSpcft"]
	var rest_z: float = separation.get_node("Cap").position.z
	var saved := runtime.snapshot()
	watch_signals(separation)
	separation.press()
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_false(separation.value)
	assert_false(separation.pressed)
	assert_false(Bus.get_value(separation.channel))
	assert_almost_eq(separation.get_node("Cap").position.z, rest_z, 0.000001)
	assert_signal_emit_count(separation, "activated", 1)
	runtime.systems["sequence_control"].tick(0.0)
	assert_false(Bus.get_value("seq.cmd.sep_spcft"))
	separation.press()
	assert_signal_emit_count(separation, "activated", 2, "a new physical press still works after released-state restore")
	separation.release()
	assert_false(Bus.get_value(separation.channel))


func test_restored_fresh_sep_edge_is_sampled_once_while_the_cap_remains_pressed() -> void:
	var runtime := _insertion_runtime(true)
	var separation: Node3D = runtime.controls["SepSpcft"]
	var sequence: Node = runtime.systems["sequence_control"]
	watch_signals(separation)
	separation.press()
	var saved := runtime.snapshot()
	assert_false(saved["systems"]["sequence_control"]["previous_inputs"][separation.channel])
	separation.release()
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_true(separation.pressed)
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "restore does not itself consume the saved pending edge")
	sequence.tick(0.0)
	assert_true(Bus.get_value("seq.cmd.sep_spcft"), "the next system sample accepts the preserved fresh press")
	assert_true(sequence.snapshot()["previous_inputs"][separation.channel])
	assert_signal_emit_count(separation, "activated", 1)
	separation.release()
	assert_false(Bus.get_value(separation.channel))


func test_restored_consumed_rejected_hold_does_not_become_a_press_when_armed() -> void:
	var runtime := _insertion_runtime(false)
	var separation: Node3D = runtime.controls["SepSpcft"]
	var sequence: Node = runtime.systems["sequence_control"]
	separation.press()
	sequence.tick(0.0)
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "SAFE rejects the sampled press")
	var saved := runtime.snapshot()
	assert_true(saved["systems"]["sequence_control"]["previous_inputs"][separation.channel])
	separation.release()
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_true(separation.pressed)
	runtime.controls["BoostInsertArm"].actuate(1)
	sequence.tick(0.0)
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "arming a restored held cap must not manufacture another edge")
	separation.release()
	sequence.tick(0.0)
	separation.press()
	sequence.tick(0.0)
	assert_true(Bus.get_value("seq.cmd.sep_spcft"), "a real release and new press is accepted")
	separation.release()
	assert_false(Bus.get_value(separation.channel))
