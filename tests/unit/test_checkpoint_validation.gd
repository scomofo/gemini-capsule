## User checkpoint input must be rejected before any truth owner or command
## changes. Sparse maps and documented legacy/default fields remain valid.
extends GutTest

var rt: SimRuntime
var path: String


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = SimRuntime.build(self, "", false)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	for system in rt.systems.values():
		autofree(system)
	for display in rt.displays.values():
		autofree(display)
	rt.sequencer.start("orbit_coast")
	path = "user://checkpoint-validation-%s.json" % Time.get_ticks_usec()


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join("blocker")))
	for suffix in ["", ".tmp", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _bus_state() -> Dictionary:
	var result := {}
	for channel in Bus.channels():
		if not channel.begins_with("checkpoint."):
			result[channel] = Bus.get_value(channel)
	return result


func _assert_rejected_without_mutation(value: Variant, label: String) -> void:
	var before := rt.snapshot()
	var bus_before := _bus_state()
	var epoch_before := Bus.command_epoch
	# Avoid triggering a broken owner's restore when testing the old validator.
	var error := rt.validate_checkpoint(value)
	assert_ne(error, "", label)
	if error == "":
		return
	assert_false(rt.restore(value), label)
	assert_eq(rt.snapshot(), before, label + ": truth owners unchanged")
	assert_eq(_bus_state(), bus_before, label + ": bus unchanged")
	assert_eq(Bus.command_epoch, epoch_before, label + ": no command published")
	assert_eq(rt.last_checkpoint_error, error)
	assert_false(Bus.get_value("checkpoint.ok"))


func test_battery_charge_outside_capacity_is_rejected_without_mutation() -> void:
	for source in rt.systems["electrical"].config["sources"]:
		for charge in [-0.001, float(source.capacity_ah) + 0.001]:
			var checkpoint := rt.snapshot()
			checkpoint.systems.electrical.charge_ah[source.id] = charge
			_assert_rejected_without_mutation(checkpoint, "%s charge %s" % [source.id, charge])


func test_empty_and_full_battery_checkpoint_boundaries_are_valid() -> void:
	for full in [false, true]:
		var checkpoint := rt.snapshot()
		for source in rt.systems["electrical"].config["sources"]:
			checkpoint.systems.electrical.charge_ah[source.id] = float(source.capacity_ah) if full else 0.0
		assert_eq(rt.validate_checkpoint(checkpoint), "")
		assert_true(rt.restore(checkpoint))
		assert_eq(rt.systems["electrical"].snapshot()["charge_ah"], checkpoint.systems.electrical.charge_ah)


func test_invalid_nested_values_leave_live_state_untouched() -> void:
	SimClock.paused = true
	var cases := [
		[["clock", "get_s"], "invalid"], [["clock", "liftoff_jd"], null],
		[["clock", "rate"], INF], [["clock", "paused"], "false"],
		[["mission", "phase"], "unknown_phase"], [["mission", "phase_entry_get"], NAN],
		[["mission", "fired"], 7], [["mission", "fired"], [null]],
		[["mission", "fired"], {"liftoff": "bad"}],
		[["dynamics", "r_eci"], [1, 2]], [["dynamics", "v_eci"], [1, "bad", 3]],
		[["dynamics", "omega_body"], null], [["dynamics", "q"], [0, 0, 0, 0]],
		[["dynamics", "config"], "unknown_config"], [["dynamics", "propellant"], {}],
		[["dynamics", "propellant", "OAMS"], "bad"], [["dynamics", "level"], []],
		[["dynamics", "level"], {"unknown_jet": 1}], [["dynamics", "failed"], [5]],
		[["dynamics", "driven"], 1], [["dynamics", "landed"], {}],
		[["dynamics", "use_j2"], "true"], [["systems", "electrical"], null],
		[["systems", "electrical", "charge_ah"], {}],
		[["systems", "sequence_control", "latched"], {"retro_1": "false"}],
		[["systems", "guidance", "comp_running"], "false"],
		[["systems", "guidance", "start_previous"], 1],
		[["systems", "ace", "last_rate"], []],
		[["systems", "ace", "last_rate"], {}],
		[["systems", "ace", "last_rate"], {"pitch": 0.0, "yaw": 0.0, "roll": 0.0, "other": 0.0}],
		[["systems", "ace", "last_rate", "pitch"], NAN],
		[["systems", "ace", "last_rate", "yaw"], INF],
		[["systems", "ace", "pulse_armed"], {}],
		[["systems", "ace", "firing", "pitch"], 0.5],
		[["systems", "ace", "pulse_timer"], {"unknown_jet": 1}],
		[["systems", "retro", "delta_v"], []],
		[["systems", "recovery", "splashdown_get"], null],
		[["systems", "ground_network", "delivered"], {"bad_index": 10}],
		[["systems", "historical_comms"], []],
		[["systems", "event_timer", "seconds"], "bad"],
		[["systems", "event_timer", "running"], 1],
		[["bus"], {"ctl.ctlpwr.oams": {}}], [["bus"], {"mission.phase": "bad"}],
		[["controls"], {"control": []}], [["controls"], {"control": {"script": "bad"}}],
		[["controls"], {"control": {"position_index": 0.5}}],
		[["controls"], {"control": {"guard_open": "false"}}],
	]
	for item in cases:
		var checkpoint := rt.snapshot()
		var keys: Array = item[0]
		var target: Dictionary = checkpoint
		for i in range(keys.size() - 1):
			target = target[keys[i]]
		target[keys[-1]] = item[1]
		_assert_rejected_without_mutation(checkpoint, str(keys))


func test_missing_required_owner_fields_are_rejected() -> void:
	for keys in [["clock", "get_s"], ["mission", "phase"], ["mission", "fired"],
		["dynamics", "q"], ["systems", "retro"], ["systems", "ace", "firing"],
		["systems", "event_timer", "running"]]:
		var checkpoint := rt.snapshot()
		var target: Dictionary = checkpoint
		for i in range(keys.size() - 1):
			target = target[keys[i]]
		target.erase(keys[-1])
		_assert_rejected_without_mutation(checkpoint, str(keys))


func _install_training() -> void:
	rt.attach_training(self)
	autofree(rt.systems.fault_injection)
	autofree(rt.systems.flight_evaluation)


func test_invalid_training_payloads_are_rejected_before_mutation() -> void:
	_install_training()
	rt.systems.fault_injection.inject_fault("electrical_bus_overload", {"extra_amps": 23.0})
	var cases := [
		["fault_injection", "active_faults", {"electrical_bus_overload": 23.0}],
		["fault_injection", "active_faults", {"electrical_bus_overload": {"extra_amps": "bad"}}],
		["fault_injection", "active_faults", {"electrical_bus_overload": {"extra_amps": NAN}}],
		["fault_injection", "active_faults", {"unknown": {}}],
		["fault_injection", "cabin_pressure_psia", -1.0],
		["flight_evaluation", "active_faults", {"electrical_bus_overload": []}],
		["flight_evaluation", "active_faults", {"electrical_bus_overload": 1.0}],
		["flight_evaluation", "active_faults", {"ecs_cabin_leak": 0.0}],
		["flight_evaluation", "fault_response_times", [0.1, INF]],
		["flight_evaluation", "fault_response_times", [-1.0]],
		["flight_evaluation", "debrief_notes", ["nominal", null]],
		["flight_evaluation", "safety_violations", -1],
	]
	for item in cases:
		var checkpoint := rt.snapshot()
		checkpoint.systems[item[0]][item[1]] = item[2]
		_assert_rejected_without_mutation(checkpoint, str(item))


func test_missing_training_sections_reconcile_response_timers() -> void:
	_install_training()
	rt.systems.fault_injection.inject_fault("electrical_bus_overload", {"extra_amps": 23.0})
	var saved := rt.snapshot()
	var faults_only := saved.duplicate(true)
	faults_only.systems.erase("flight_evaluation")
	assert_true(rt.restore(faults_only), rt.last_checkpoint_error)
	assert_eq(rt.systems.flight_evaluation.snapshot().active_faults, {"electrical_bus_overload": 0.0})
	var evaluation_only := saved.duplicate(true)
	evaluation_only.systems.erase("fault_injection")
	assert_eq(evaluation_only.bus["ctl.elec.fault.ace.extra_amps"], 23.0)
	assert_true(rt.restore(evaluation_only), rt.last_checkpoint_error)
	assert_eq(rt.systems.flight_evaluation.snapshot().active_faults, {})
	assert_eq(Bus.get_value("sim.faults.count"), 0)
	assert_eq(Bus.get_value("ctl.elec.fault.ace.extra_amps", 0.0), 0.0)
	assert_eq(saved.systems.flight_evaluation.active_faults, {"electrical_bus_overload": 0.0})


func test_partial_save_cannot_leave_an_untracked_torque_or_leak() -> void:
	_install_training()
	rt.systems.fault_injection.inject_fault("oams_thruster_runaway")
	rt.systems.fault_injection.inject_fault("ecs_cabin_leak")
	SimClock.advance(0.1)
	var saved := rt.snapshot()
	saved.systems.erase("fault_injection")
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("sim.faults.count"), 0)
	assert_false(Bus.get_value("ctl.fault.thruster_runaway_active"))
	assert_eq(Bus.get_value("ctl.fault.uncommanded_torque_yaw"), 0.0)
	assert_eq(Bus.get_value("ctl.ecs.fault.cabin_leak_psi_s"), 0.0)
	assert_eq(Bus.get_value("sim.faults.cabin_pressure_psia"), 5.0)
	assert_eq(rt.systems.flight_evaluation.snapshot().active_faults, {})


func test_legacy_breaker_fixture_command_survives_training_reset() -> void:
	Bus.set_value("ctl.elec.fault.ace.extra_amps", 10.0)
	var fixture := rt.snapshot()
	_install_training()
	rt.systems.fault_injection.inject_fault("electrical_bus_overload", {"extra_amps": 23.0})
	assert_true(rt.restore(fixture), rt.last_checkpoint_error)
	assert_eq(Bus.get_value("sim.faults.count"), 0)
	assert_eq(Bus.get_value("ctl.elec.fault.ace.extra_amps"), 10.0)


func test_versions_must_be_finite_integers() -> void:
	for key in ["schema_version", "mission_data_version"]:
		for invalid in [float(rt.snapshot()[key]) + 0.9, INF, NAN, true, "1"]:
			var checkpoint := rt.snapshot()
			checkpoint[key] = invalid
			_assert_rejected_without_mutation(checkpoint, key + ": " + str(invalid))
	var decoded: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	assert_true(rt.restore(decoded), "JSON integral floats remain compatible")


func test_legacy_events_and_optional_defaults_remain_supported() -> void:
	var checkpoint := rt.snapshot()
	checkpoint.erase("bus")
	checkpoint.erase("controls")
	checkpoint["clock"].erase("rate")
	checkpoint["clock"].erase("paused")
	checkpoint["mission"]["fired"] = ["liftoff"]
	for key in ["driven", "landed", "use_j2", "failed"]:
		checkpoint["dynamics"].erase(key)
	checkpoint["systems"]["sequence_control"] = {}
	checkpoint["systems"]["guidance"] = {}
	SimClock.paused = true
	assert_true(rt.restore(checkpoint), rt.last_checkpoint_error)
	assert_true(SimClock.paused, "caller pause state is preserved")
	assert_eq(SimClock.rate, 1.0)
	assert_true(rt.sequencer.fired.has("liftoff"))


func test_control_types_survive_file_round_trip() -> void:
	for kind in ["toggle_switch", "rotary_switch", "circuit_breaker", "pushbutton", "telelight_switch"]:
		var control: Node = load("res://scenes/controls/%s.tscn" % kind).instantiate()
		add_child_autofree(control)
		rt.controls[kind] = control
	rt.controls["pushbutton"].value = true
	rt.controls["toggle_switch"].position_index = 1
	assert_true(rt.save_checkpoint(path), rt.last_checkpoint_error)
	rt.controls["pushbutton"].value = false
	rt.controls["toggle_switch"].position_index = 0
	assert_true(rt.load_checkpoint(path), rt.last_checkpoint_error)
	assert_true(rt.controls["pushbutton"].value)
	assert_eq(rt.controls["toggle_switch"].position_index, 1)
	var checkpoint := rt.snapshot()
	checkpoint["controls"]["pushbutton"]["value"] = 1
	_assert_rejected_without_mutation(checkpoint, "boolean control must reject numeric value")
	checkpoint = rt.snapshot()
	checkpoint["controls"]["toggle_switch"]["position_index"] = 99
	_assert_rejected_without_mutation(checkpoint, "detent out of range")
	checkpoint = rt.snapshot()
	checkpoint["controls"]["rotary_switch"]["guard_open"] = false
	_assert_rejected_without_mutation(checkpoint, "property missing from control")


func test_valid_json_with_invalid_nested_state_is_rejected_on_load() -> void:
	var checkpoint := rt.snapshot()
	checkpoint["dynamics"]["q"] = [1, 2]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(SimRuntime.to_json(checkpoint))
	file.close()
	var before := rt.snapshot()
	var bus_before := _bus_state()
	assert_false(rt.load_checkpoint(path))
	assert_string_contains(rt.last_checkpoint_error, "dynamics.q")
	assert_eq(rt.snapshot(), before)
	assert_eq(_bus_state(), bus_before)


func test_f9_recovers_backup_when_primary_is_missing() -> void:
	assert_true(rt.save_checkpoint(path))
	var saved_get := SimClock.get_seconds
	assert_eq(DirAccess.rename_absolute(ProjectSettings.globalize_path(path),
		ProjectSettings.globalize_path(path + ".bak")), OK)
	SimClock.advance(0.1)
	var main: Node3D = load("res://scenes/main.gd").new()
	autofree(main)
	main._runtime = rt
	main.set("_checkpoint_path", path)
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F9
	event.pressed = true
	main._unhandled_input(event)
	assert_almost_eq(SimClock.get_seconds, saved_get, 1e-9)
	assert_true(FileAccess.file_exists(path))
	assert_false(FileAccess.file_exists(path + ".bak"))


func test_failed_backup_recovery_during_save_preserves_last_checkpoint() -> void:
	assert_true(rt.save_checkpoint(path + ".bak"))
	var backup := FileAccess.get_file_as_string(path + ".bak")
	assert_eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(path)), OK)
	var blocker := FileAccess.open(path.path_join("blocker"), FileAccess.WRITE)
	blocker.store_string("prevents a rename over this directory")
	blocker.close()
	assert_false(rt.save_checkpoint(path))
	assert_true(FileAccess.file_exists(path + ".bak"))
	if FileAccess.file_exists(path + ".bak"):
		assert_eq(FileAccess.get_file_as_string(path + ".bak"), backup)
	assert_false(FileAccess.file_exists(path + ".tmp"))
