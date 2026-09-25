## RCS activation is a permanent supply-path action owned by SequenceControl.
## Exercise installed controls and real supplies; do not imply valve timing.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _runtime() -> SimRuntime:
	var runtime := SimRuntime.build(self)
	autofree(runtime.cabin)
	autofree(runtime.dynamics)
	autofree(runtime.sequencer)
	for system in runtime.systems.values():
		autofree(system)
	runtime.sequencer.start("orbit_coast")
	return runtime


func _power_activation(runtime: SimRuntime) -> void:
	runtime.controls["MainBatt1"].position_index = 2
	runtime.controls["SquibBatt1"].position_index = 2
	runtime.controls["RetroPowerArm"].position_index = 1
	SimClock.advance(0.02)


func _press(runtime: SimRuntime, id: String = "RcsActivate") -> void:
	runtime.controls[id].press()
	SimClock.advance(0.02)
	runtime.controls[id].release()
	SimClock.advance(0.02)


func _activate(runtime: SimRuntime) -> void:
	_power_activation(runtime)
	_press(runtime)
	assert_true(Bus.get_value("seq.rcs_activated"), "installed powered RCS press opens the supply paths")


func _rcs_ids(dynamics: Dynamics) -> Array[String]:
	var ids: Array[String] = []
	for id in dynamics.table.thrusters:
		if dynamics.table.thrusters[id]["system"] in ["RCS_A", "RCS_B"]:
			ids.append(id)
	return ids


func _clear_jets(dynamics: Dynamics) -> void:
	for id in dynamics.table.thrusters:
		Bus.set_value("prop.thruster.%s.cmd" % id, false)
		Bus.set_value("prop.thruster.%s.duty" % id, 1.0)
		dynamics.level[id] = 0.0


func _configure_ace(runtime: SimRuntime, mode: int = 0) -> void:
	runtime.controls["MainBatt1"].position_index = 2
	runtime.controls["CtlPwrOams"].position_index = 0
	runtime.controls["CtlPwrRcsA"].position_index = 2
	runtime.controls["CtlPwrRcsB"].position_index = 2
	runtime.controls["AttControl"].position_index = runtime.controls["AttControl"].position_of_value(mode)
	SimClock.advance(0.02)


func _checkpoint(runtime: SimRuntime) -> Dictionary:
	return SimRuntime.from_json(SimRuntime.to_json(runtime.snapshot()))


func test_missing_or_false_activation_blocks_every_direct_rcs_command_and_saved_valve_level() -> void:
	var dynamics: Dynamics = add_child_autofree(Dynamics.new())
	Mission.load_default().start_in_orbit(dynamics)
	var ace: Node = add_child_autofree(ACE.new())
	Bus.set_value("ctl.ctlpwr.oams", 0); Bus.set_value("ctl.ctlpwr.rcs_a", 1); Bus.set_value("ctl.ctlpwr.rcs_b", 1)
	Bus.set_value("ctl.prop.rcs_a", 1)
	Bus.set_value("ctl.prop.rcs_b", 1)
	assert_false(Bus.has_channel("seq.rcs_activated"), "bare/headless owner has no activation writer")
	var ids := _rcs_ids(dynamics)
	assert_eq(ids.size(), 16)
	var failures: Array[String] = []
	for explicit_false in [false, true]:
		if explicit_false:
			Bus.set_value("seq.rcs_activated", false)
		assert_false(dynamics.system_available("RCS_A"))
		assert_false(dynamics.system_available("RCS_B"))
		assert_eq(ace.active_systems(0), [], "DIRECT cannot select an unopened RCS path")
		assert_eq(ace.active_systems(4), [], "automatic RE-ENT cannot bypass the same supply state")
		for id in ids:
			_clear_jets(dynamics)
			var fuel := dynamics.propellant.duplicate()
			dynamics.level[id] = 0.8
			Bus.set_value("prop.thruster.%s.cmd" % id, true)
			dynamics.tick(0.02)
			if dynamics.last_force_body.length() > 0.000001 or dynamics.last_torque.length() > 0.000001 \
					or dynamics.propellant != fuel or dynamics.level[id] != 0.0 \
					or bool(Bus.get_value("prop.thruster.%s.on" % id, true)) \
					or float(Bus.get_value("prop.thruster.%s.level" % id, 1.0)) != 0.0:
				failures.append("%s leaked thrust/fuel/indication with activation missing-or-false=%s" % [id, explicit_false])
	assert_eq(failures, [] as Array[String], "all sixteen actuator paths reject stale levels and direct requests")


func test_main_power_and_ring_selection_do_not_replace_powered_armed_activation() -> void:
	var runtime := _runtime()
	_configure_ace(runtime)
	Bus.set_value("ctl.hand_controller.pitch", 0.7)
	SimClock.advance(0.02)
	assert_true(Bus.get_value("ace.active"))
	assert_eq(Bus.get_value("ace.systems"), "")
	assert_false(Bus.get_value("prop.rcs_a.available"))
	assert_false(Bus.get_value("prop.rcs_b.available"))
	assert_eq(runtime.dynamics.prop_rcs_a, 15.0)
	assert_eq(runtime.dynamics.prop_rcs_b, 15.0)
	_press(runtime)
	assert_false(Bus.get_value("seq.rcs_activated"), "MAIN and selected rings do not supply the activation firing path")
	runtime.controls["RetroPowerArm"].position_index = 1
	SimClock.advance(0.02)
	_press(runtime)
	assert_false(Bus.get_value("seq.rcs_activated"), "ARM without its source feeds cannot activate")
	runtime.controls["SquibBatt3"].position_index = 1
	SimClock.advance(0.02)
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_false(Bus.get_value("elec.bus.oams_squib_1.powered"))
	assert_false(Bus.get_value("elec.bus.oams_squib_2.powered"))
	_press(runtime)
	assert_false(Bus.get_value("seq.rcs_activated"), "Common Control alone cannot supply the activation squibs")
	runtime.controls["RetroPowerArm"].position_index = 0
	runtime.controls["SquibBatt1"].position_index = 2
	SimClock.advance(0.02)
	_press(runtime)
	assert_false(Bus.get_value("seq.rcs_activated"), "SAFE still rejects a fresh press with live sources")
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	_power_activation(runtime)
	assert_lt(SimClock.get_seconds, float(runtime.mission.data["retrofire_get_s"]) - 300.0)
	assert_eq(Bus.get_value("seq.ind.rcs"), 0, "TR-5 cue has not appeared")
	_press(runtime)
	assert_true(Bus.get_value("seq.rcs_activated"), "cue timing does not gate the powered crew action")
	assert_true(Bus.get_value("prop.rcs_a.available"))
	assert_true(Bus.get_value("prop.rcs_b.available"))
	assert_eq(Bus.get_value("seq.ind.rcs"), 2)


func test_held_firing_contact_activates_when_supplies_and_arm_return() -> void:
	var runtime := _runtime()
	var control: Node3D = runtime.controls["RcsActivate"]
	control.press()
	SimClock.advance(0.02)
	assert_false(Bus.get_value("seq.rcs_activated"))
	_power_activation(runtime)
	SimClock.advance(0.04)
	assert_true(control.pressed)
	assert_true(Bus.get_value("seq.rcs_activated"), "Fig. 4-5 contact is held: restored power fires without another edge")
	assert_true(Bus.get_value("prop.rcs_a.available"))
	assert_true(Bus.get_value("prop.rcs_b.available"))
	control.release()
	SimClock.advance(0.02)
	assert_true(Bus.get_value("seq.rcs_activated"), "release does not close a fired pyro valve")


func test_either_squib_feed_opens_both_rings_without_common_control_but_green_needs_its_held_contact() -> void:
	var runtime := _runtime()
	var initial := _checkpoint(runtime)
	for path in [1, 2]:
		assert_true(runtime.restore(initial), runtime.last_checkpoint_error)
		runtime.controls["MainBatt1"].position_index = 2
		runtime.controls["BusTie%d" % path].position_index = 1
		runtime.controls["SquibBatt1"].position_index = 1 # OFF
		runtime.controls["SquibBatt2"].position_index = 1 # OFF
		runtime.controls["SquibBatt3"].position_index = 0
		runtime.controls["RetroPowerArm"].position_index = 1
		SimClock.advance(0.02)
		assert_false(Bus.get_value("elec.bus.common_control.powered"))
		assert_true(Bus.get_value("elec.bus.oams_squib_%d.powered" % path))
		assert_false(Bus.get_value("elec.bus.oams_squib_%d.powered" % (3 - path)))
		assert_lt(SimClock.get_seconds, float(runtime.mission.data["retrofire_get_s"]) - 300.0)
		var control: Node3D = runtime.controls["RcsActivate"]
		control.press()
		SimClock.advance(0.02)
		assert_true(Bus.get_value("seq.rcs_activated"), "each independent squib feed can fire both rings")
		assert_true(Bus.get_value("prop.rcs_a.available"))
		assert_true(Bus.get_value("prop.rcs_b.available"))
		assert_eq(Bus.get_value("seq.ind.rcs"), 0, "physical opening does not fake an unpowered green confirmation")
		var physical_only := _checkpoint(runtime)
		assert_true(physical_only["systems"]["sequence_control"]["rcs_isolation_open"])
		assert_false(physical_only["systems"]["sequence_control"]["latched"]["rcs"])
		assert_true(runtime.restore(physical_only), runtime.last_checkpoint_error)
		assert_true(Bus.get_value("seq.rcs_activated"), "new snapshot preserves opening separately from green")
		assert_eq(Bus.get_value("seq.ind.rcs"), 0)
		if path == 2:
			control.release()
			SimClock.advance(0.02)
		runtime.controls["SquibBatt3"].position_index = 1
		SimClock.advance(0.02)
		assert_true(Bus.get_value("elec.bus.common_control.powered"))
		if path == 1:
			assert_eq(Bus.get_value("seq.ind.rcs"), 2, "held firing contact latches green as CC returns")
		else:
			assert_eq(Bus.get_value("seq.ind.rcs"), 0, "released firing contact cannot acquire green merely from power return")
			_press(runtime)
			assert_eq(Bus.get_value("seq.ind.rcs"), 2, "another powered press can latch confirmation")
		control.release()


func test_activation_enables_every_rcs_jet_with_real_force_torque_fuel_and_indication() -> void:
	var runtime := _runtime()
	_activate(runtime)
	var dynamics := runtime.dynamics
	var base := dynamics.snapshot()
	var ids := _rcs_ids(dynamics)
	assert_eq(ids.size(), 16)
	for id in ids:
		_clear_jets(dynamics)
		dynamics.restore(base)
		var system: String = dynamics.table.thrusters[id]["system"]
		var other := "RCS_B" if system == "RCS_A" else "RCS_A"
		var fuel := dynamics.propellant.duplicate()
		var cg := dynamics.cg
		Bus.set_value("prop.thruster.%s.cmd" % id, true)
		dynamics.tick(0.02)
		assert_gt(float(dynamics.level[id]), 0.0, id + ": opened supply reaches the existing valve model")
		assert_gt(dynamics.last_force_body.length(), 1.0, id)
		assert_gt(dynamics.last_torque.length(), 1.0, id)
		assert_almost_eq(dynamics.last_force_body, dynamics.table.force(id) * float(dynamics.level[id]), Vector3.ONE * 0.00001, id)
		assert_almost_eq(dynamics.last_torque, dynamics.table.torque(id, cg) * float(dynamics.level[id]), Vector3.ONE * 0.00001, id)
		assert_lt(float(dynamics.propellant[system]), float(fuel[system]), id + ": burns the corresponding ring")
		assert_eq(dynamics.propellant[other], fuel[other], id + ": does not consume the other ring")
		assert_true(Bus.get_value("prop.thruster.%s.on" % id), id)


func test_ring_selectors_choose_ace_commands_without_erasing_the_activation_latch() -> void:
	var runtime := _runtime()
	_activate(runtime)
	_configure_ace(runtime)
	Bus.set_value("ctl.hand_controller.pitch", 0.7)
	for selected in [[true, false], [false, true], [true, true], [false, false]]:
		runtime.controls["RcsRingA"].position_index = 1 if selected[0] else 0
		runtime.controls["RcsRingB"].position_index = 1 if selected[1] else 0
		SimClock.advance(0.04)
		var expected: Array[String] = []
		for ring in 2:
			var system := "RCS_A" if ring == 0 else "RCS_B"
			if selected[ring]:
				expected.append(system)
			for tca in [5, 6]:
				var id := runtime.dynamics.table.by_tca(system, tca)
				assert_eq(Bus.get_value("prop.thruster.%s.cmd" % id), selected[ring], "%s selected=%s" % [id, selected[ring]])
		assert_eq(Bus.get_value("ace.systems"), ",".join(expected))
		assert_true(Bus.get_value("seq.rcs_activated"), "ring switches cannot undo fired activation pyros")
		assert_true(runtime.systems["sequence_control"].snapshot()["rcs_isolation_open"])
	# These upper switches remain the existing ACE ring-enable proxies in
	# this slice; unresolved propellant-control details do not invent a new
	# direct-command gate. Both irreversible supply paths remain open.
	assert_true(runtime.dynamics.system_available("RCS_A"))
	assert_true(runtime.dynamics.system_available("RCS_B"))


func test_activation_survives_loss_of_switch_power_and_adapter_interface_cuts() -> void:
	var runtime := _runtime()
	_activate(runtime)
	_configure_ace(runtime)
	runtime.controls["MainBatt1"].position_index = 1
	runtime.controls["SquibBatt1"].position_index = 1
	runtime.controls["RetroPowerArm"].position_index = 0
	SimClock.advance(0.04)
	assert_false(Bus.get_value("elec.bus.main.powered"))
	assert_false(Bus.get_value("elec.bus.common_control.powered"))
	assert_false(Bus.get_value("ace.active"))
	assert_true(Bus.get_value("seq.rcs_activated"))
	assert_true(Bus.get_value("prop.rcs_a.available"))
	assert_true(Bus.get_value("prop.rcs_b.available"))
	var lamp: StandardMaterial3D = runtime.controls["RcsActivate"].get_node("Cap/Mesh").material_override
	assert_eq(lamp.emission_energy_multiplier, 0.0, "dark lamp is not a closed pyro supply path")
	_power_activation(runtime)
	for id in ["SepOamsLine", "SepElec", "SepAdapt"]:
		_press(runtime, id)
		assert_true(Bus.get_value("seq.rcs_activated"))
		assert_true(Bus.get_value("prop.rcs_a.available"), id)
		assert_true(Bus.get_value("prop.rcs_b.available"), id)
		assert_false(Bus.get_value("prop.oams.available"), id + ": adapter isolation remains effective")
	assert_eq(runtime.dynamics.config, "retro")
	Bus.set_value("ctl.hand_controller.pitch", 0.7)
	var fuel := runtime.dynamics.prop_rcs_a + runtime.dynamics.prop_rcs_b
	SimClock.advance(0.04)
	assert_eq(Bus.get_value("ace.systems"), "RCS_A,RCS_B")
	assert_lt(runtime.dynamics.prop_rcs_a + runtime.dynamics.prop_rcs_b, fuel)
	assert_gt(runtime.dynamics.last_torque.length(), 1.0)


func test_checkpoint_retains_held_firing_contact_and_delays_pending_execution_until_a_real_tick() -> void:
	var runtime := _runtime()
	var control: Node3D = runtime.controls["RcsActivate"]
	var initial := _checkpoint(runtime)
	control.press()
	SimClock.advance(0.02)
	var rejected := _checkpoint(runtime)
	control.release()
	assert_true(runtime.restore(rejected), runtime.last_checkpoint_error)
	assert_true(control.pressed)
	assert_false(Bus.get_value("seq.rcs_activated"), "saved unpowered held contact has not fired")
	_power_activation(runtime)
	assert_true(Bus.get_value("seq.rcs_activated"), "held contact may fire when its supply returns after load")
	assert_true(runtime.restore(initial), runtime.last_checkpoint_error)
	_power_activation(runtime)
	assert_false(Bus.get_value("seq.rcs_activated"), "released initial state is still unactivated")
	control.press()
	var pending := _checkpoint(runtime)
	assert_false(pending["systems"]["sequence_control"]["previous_inputs"]["ctl.seq.rcs_activate"])
	control.release()
	assert_true(runtime.restore(pending), runtime.last_checkpoint_error)
	assert_true(control.pressed)
	assert_true(Bus.get_value(control.channel))
	assert_false(Bus.get_value("seq.rcs_activated"), "restore publication does not execute a pending press")
	SimClock.advance(0.02)
	assert_true(Bus.get_value("seq.rcs_activated"))
	control.release()
	assert_false(Bus.get_value(control.channel))
	var consumed := _checkpoint(runtime)
	assert_true(consumed["systems"]["sequence_control"]["latched"]["rcs"])
	assert_true(runtime.restore(consumed), runtime.last_checkpoint_error)
	assert_true(Bus.get_value("prop.rcs_a.available"))
	assert_true(Bus.get_value("prop.rcs_b.available"))


func test_active_rcs_pulse_and_valve_levels_survive_json_restore_and_replay() -> void:
	var runtime := _runtime()
	_activate(runtime)
	_configure_ace(runtime, 1) # PULSE
	Bus.set_value("ctl.hand_controller.pitch", 0.7)
	var ace: Node = runtime.systems["ace"]
	# Exercise the owner's valid in-flight pulse state at a partial valve step.
	# This is checkpoint coverage, not a new historical valve-delay assertion.
	var substep: float = runtime.dynamics.table.thrusters["rcsa_5"]["min_impulse"] * 0.5
	ace.tick(substep)
	runtime.dynamics.tick(substep)
	var saved := _checkpoint(runtime)
	var ids := ["rcsa_5", "rcsa_6", "rcsb_5", "rcsb_6"]
	for id in ids:
		assert_gt(float(saved["systems"]["ace"]["pulse_timer"].get(id, 0.0)), 0.0, id + ": a real ACE pulse remains queued")
		assert_gt(float(saved["dynamics"]["level"].get(id, 0.0)), 0.0, id + ": active valve level is saved")
	SimClock.advance(0.02)
	var expected := runtime.dynamics.snapshot()
	var expected_ace: Dictionary = ace.snapshot()
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_true(Bus.get_value("seq.rcs_activated"), "saved latch is available before valve reconciliation")
	for id in ids:
		assert_almost_eq(float(runtime.dynamics.level[id]), float(saved["dynamics"]["level"][id]), 1e-12, id + ": restore cannot discard an active valve")
		assert_almost_eq(float(ace.snapshot()["pulse_timer"].get(id, 0.0)), float(saved["systems"]["ace"]["pulse_timer"][id]), 1e-12)
		assert_true(Bus.get_value("prop.thruster.%s.cmd" % id), id + ": queued pulse is republished")
		assert_almost_eq(float(Bus.get_value("prop.thruster.%s.level" % id, -1.0)), float(saved["dynamics"]["level"][id]), 1e-12,
			id + ": restored actuator output is available to instruments before another tick")
		assert_true(Bus.get_value("prop.thruster.%s.on" % id, false), id + ": active firing indication is republished")
	assert_eq(runtime.dynamics.propellant, saved["dynamics"]["propellant"], "restore consumes no propellant")
	assert_eq(SimClock.get_seconds, float(saved["clock"]["get_s"]))
	SimClock.advance(0.02)
	for id in ids:
		assert_almost_eq(float(runtime.dynamics.level[id]), float(expected["level"].get(id, 0.0)), 1e-12, id + ": next physical step replays")
	for system in ["RCS_A", "RCS_B"]:
		assert_almost_eq(float(runtime.dynamics.propellant[system]), float(expected["propellant"][system]), 1e-12)
	assert_eq(ace.snapshot(), expected_ace)


func test_sparse_current_version_sequence_state_defaults_unactivated_and_discards_stale_rcs_state() -> void:
	var runtime := _runtime()
	_activate(runtime)
	_configure_ace(runtime)
	var sparse := _checkpoint(runtime)
	assert_eq(int(sparse["mission_data_version"]), 8)
	sparse["systems"]["sequence_control"].erase("latched")
	sparse["systems"]["sequence_control"].erase("previous_inputs")
	sparse["systems"]["sequence_control"].erase("rcs_isolation_open")
	sparse["controls"] = {}
	var ids := _rcs_ids(runtime.dynamics)
	for id in ids:
		sparse["dynamics"]["level"][id] = 0.8
		sparse["systems"]["ace"]["pulse_timer"][id] = 0.004
	assert_true(runtime.restore(sparse), runtime.last_checkpoint_error)
	assert_false(Bus.get_value("seq.rcs_activated"), "missing sequence latch never grants activation")
	assert_false(Bus.get_value("prop.rcs_a.available"))
	assert_false(Bus.get_value("prop.rcs_b.available"))
	assert_eq(Bus.get_value("ace.systems"), "")
	for id in ids:
		assert_eq(float(runtime.dynamics.level[id]), 0.0, id + ": unavailable restored valve clears immediately")
		assert_false(Bus.get_value("prop.thruster.%s.cmd" % id), id + ": stale ACE pulse cannot bypass activation")
		assert_false(Bus.get_value("prop.thruster.%s.on" % id, true), id)
		assert_eq(float(Bus.get_value("prop.thruster.%s.level" % id, -1.0)), 0.0, id)
		assert_false(runtime.systems["ace"].snapshot()["pulse_timer"].has(id))
	var fuel := runtime.dynamics.propellant.duplicate()
	SimClock.advance(0.04)
	assert_eq(runtime.dynamics.propellant, fuel)
	assert_almost_eq(runtime.dynamics.last_force_body.length(), 0.0, 1e-6)
	assert_almost_eq(runtime.dynamics.last_torque.length(), 0.0, 1e-6)


func test_existing_version8_fixtures_use_the_saved_sequence_latch_without_a_new_owner() -> void:
	var runtime := _runtime()
	for name in ["orbit_coast", "retro_prep", "entry_interface"]:
		var path := "res://assets/data/missions/gemini_4/checkpoints/%s.json" % name
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		assert_eq(int(saved["mission_data_version"]), 8)
		var sequence: Dictionary = saved["systems"]["sequence_control"]
		var activated: bool = sequence.get("rcs_isolation_open", sequence["latched"].get("rcs", false))
		assert_true(runtime.restore(saved), name + ": " + runtime.last_checkpoint_error)
		assert_eq(Bus.get_value("seq.rcs_activated"), activated, name)
		assert_eq(Bus.get_value("prop.rcs_a.available"), activated, name + ": restored ring A supply follows the existing latch")
		assert_eq(Bus.get_value("prop.rcs_b.available"), activated, name + ": restored ring B supply follows the existing latch")
		assert_eq(runtime.systems.size(), saved["systems"].size(), "current fixtures keep the existing set of state owners")


func test_optional_physical_isolation_state_is_strictly_boolean_before_restore_mutates_owners() -> void:
	var runtime := _runtime()
	_activate(runtime)
	var before := runtime.snapshot()
	var epoch := Bus.command_epoch
	for invalid in [1, "true", null, [], {}]:
		var corrupt := before.duplicate(true)
		corrupt["systems"]["sequence_control"]["rcs_isolation_open"] = invalid
		assert_false(runtime.restore(corrupt))
		assert_string_contains(runtime.last_checkpoint_error, "rcs_isolation_open")
		assert_eq(runtime.snapshot(), before, "invalid physical state cannot partly restore a mission owner")
		assert_eq(Bus.command_epoch, epoch)
		assert_true(Bus.get_value("seq.rcs_activated"))
		assert_true(Bus.get_value("prop.rcs_a.available"))
		assert_true(Bus.get_value("prop.rcs_b.available"))
