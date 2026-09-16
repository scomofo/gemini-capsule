## Electrical drive and command edges for the existing structural timer proxy.
## Main-bus feed: SEDR 300 Vol. I IV 4-43, EVENT TIMER breaker CB8-14.
extends GutTest

const TIMER := preload("res://src/systems/event_timer.gd")
const ELECTRICAL := preload("res://src/systems/electrical.gd")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _timer() -> Node:
	return add_child_autofree(TIMER.new())


func _runtime() -> SimRuntime:
	var holder := Node.new()
	add_child_autofree(holder)
	var runtime := SimRuntime.build(holder, "", false)
	# Full-runtime replay needs a valid orbit before derived attitude publishes.
	runtime.sequencer.start("orbit_coast")
	return runtime


func _release(timer: Node) -> void:
	for action in ["start", "stop", "reset"]:
		Bus.set_value("ctl.timer." + action, false)
	timer.tick(0.0)


func test_unpowered_commands_do_not_change_retained_setting_or_replay_on_power_up() -> void:
	var timer := _timer()
	timer.seconds = 42.0
	Bus.set_value("ctl.timer.count_down", 1)
	Bus.set_value("ctl.timer.preset_s", 90.0)
	for action in ["start", "stop", "reset"]:
		Bus.set_value("ctl.timer." + action, true)
	timer.tick(20.0)
	assert_eq(timer.seconds, 42.0, "no unpowered reset, preset transfer or count")
	assert_false(timer.running)
	assert_false(Bus.get_value("time.event_timer_running"))
	Bus.set_value("elec.bus.main.powered", true)
	timer.tick(3.0)
	assert_eq(timer.seconds, 42.0, "held off-power commands stay consumed")
	assert_false(timer.running)
	_release(timer)
	Bus.set_value("ctl.timer.reset", true)
	timer.tick(0.0)
	assert_eq(timer.seconds, 90.0, "fresh powered reset transfers preset")


func test_supply_loss_stops_drive_without_reset_or_automatic_restart() -> void:
	var timer := _timer()
	Bus.set_value("elec.bus.main.powered", true)
	Bus.set_value("ctl.timer.start", true)
	timer.tick(2.5)
	assert_eq(timer.seconds, 2.5)
	assert_true(timer.running)
	Bus.set_value("elec.bus.main.powered", false)
	timer.tick(100.0)
	assert_eq(timer.seconds, 2.5, "no backup drive during loss")
	assert_false(timer.running)
	Bus.set_value("elec.bus.main.powered", true)
	timer.tick(4.0)
	assert_eq(timer.seconds, 2.5, "held START does not restart on restoration")
	assert_false(timer.running)
	_release(timer)
	Bus.set_value("ctl.timer.start", true)
	timer.tick(1.0)
	assert_eq(timer.seconds, 3.5)
	assert_true(Bus.get_value("time.event_timer_running"))


func test_powered_thumbwheel_countdown_stop_and_zero_limit_remain_functional() -> void:
	var timer := _timer()
	Bus.set_value("elec.bus.main.powered", true)
	Bus.set_value("ctl.timer.set_min", 2)
	Bus.set_value("ctl.timer.set_sec10", 3)
	Bus.set_value("ctl.timer.count_down", 1)
	Bus.set_value("ctl.timer.reset", true)
	timer.tick(0.0)
	assert_eq(timer.seconds, 150.0)
	_release(timer)
	Bus.set_value("ctl.timer.start", true)
	timer.tick(10.0)
	assert_eq(timer.seconds, 140.0)
	Bus.set_value("ctl.timer.stop", true)
	timer.tick(40.0)
	assert_eq(timer.seconds, 140.0)
	assert_false(timer.running)
	_release(timer)
	Bus.set_value("ctl.timer.start", true)
	timer.tick(200.0)
	assert_eq(timer.seconds, 0.0)
	assert_false(timer.running, "countdown stops at zero")


func test_real_electrical_stage_drives_timer_from_main_bus_without_invented_instr_tie() -> void:
	add_child_autofree(ELECTRICAL.new())
	var timer := _timer()
	timer.seconds = 12.0
	Bus.set_value("ctl.timer.start", true)
	SimClock.advance(0.1)
	assert_false(Bus.get_value("elec.bus.main.powered"))
	assert_eq(timer.seconds, 12.0)
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.elec.cb.instr", false)
	SimClock.advance(0.1)
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_false(Bus.get_value("elec.load.instr.powered"))
	assert_false(timer.running, "restoring supply consumes no new START edge")
	Bus.set_value("ctl.timer.start", false)
	SimClock.advance(0.02)
	Bus.set_value("ctl.timer.start", true)
	SimClock.advance(0.5)
	assert_almost_eq(timer.seconds, 12.5, 0.000001, "untraced INSTR breaker is not the sourced CB8-14")
	Bus.set_value("ctl.elec.main_batt_1", 0)
	SimClock.advance(0.5)
	assert_false(Bus.get_value("elec.bus.main.powered"))
	assert_almost_eq(timer.seconds, 12.5, 0.000001, "POWER_GUIDANCE removes drive before DEPENDENT timer step")
	assert_false(Bus.get_value("time.event_timer_running"))


func test_legacy_restore_retains_value_and_does_not_fire_held_buttons() -> void:
	var timer := _timer()
	Bus.set_value("elec.bus.main.powered", true)
	Bus.set_value("ctl.timer.preset_s", 900.0)
	Bus.set_value("ctl.timer.count_down", 1)
	Bus.set_value("ctl.timer.start", true)
	Bus.set_value("ctl.timer.reset", true)
	timer.restore({"seconds": 37.0, "running": false})
	timer.publish_state()
	assert_eq(Bus.get_value("time.event_timer_s"), 37.0)
	timer.tick(5.0)
	assert_eq(timer.seconds, 37.0, "old snapshots do not reapply held reset/start")
	assert_false(timer.running)
	_release(timer)
	Bus.set_value("ctl.timer.start", true)
	timer.tick(1.0)
	assert_eq(timer.seconds, 36.0, "new edge after restore works")


func test_json_checkpoint_preserves_pending_start_until_next_real_tick() -> void:
	var runtime := _runtime()
	var timer: Node = runtime.systems["event_timer"]
	Bus.set_value("ctl.elec.main_batt_1", 1)
	SimClock.advance(0.1)
	Bus.set_value("ctl.timer.start", true)
	var saved: Dictionary = SimRuntime.from_json(SimRuntime.to_json(runtime.snapshot()))
	assert_false(saved["systems"]["event_timer"]["previous_inputs"]["start"], "press is pending at checkpoint")
	SimClock.advance(0.5)
	var expected: Dictionary = timer.snapshot()
	assert_almost_eq(timer.seconds, 0.5, 0.000001)
	assert_false(saved["systems"]["event_timer"]["previous_inputs"]["start"], "snapshot owns its input-history copy")
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_eq(timer.seconds, 0.0, "restore publication does not apply pending START")
	assert_false(timer.running)
	assert_false(Bus.get_value("time.event_timer_running"))
	assert_false(timer.snapshot()["previous_inputs"]["start"], "publish_state does not consume the edge")
	SimClock.advance(0.5)
	assert_eq(timer.snapshot(), expected, "pending input replays on the same next tick")


func test_checkpoint_preserves_consumed_off_power_inputs_and_retained_value() -> void:
	var runtime := _runtime()
	var timer: Node = runtime.systems["event_timer"]
	timer.seconds = 23.0
	Bus.set_value("ctl.timer.start", true)
	Bus.set_value("ctl.timer.reset", true)
	SimClock.advance(0.1)
	var saved: Dictionary = SimRuntime.from_json(SimRuntime.to_json(runtime.snapshot()))
	assert_true(saved["systems"]["event_timer"]["previous_inputs"]["start"])
	timer.seconds = 999.0
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_eq(timer.seconds, 23.0)
	Bus.set_value("ctl.elec.main_batt_1", 1)
	SimClock.advance(1.0)
	assert_eq(timer.seconds, 23.0, "held off-power RESET is not applied after load and restoration")
	assert_false(timer.running, "held off-power START is not replayed")
	Bus.set_value("ctl.timer.start", false)
	Bus.set_value("ctl.timer.reset", false)
	SimClock.advance(0.02)
	Bus.set_value("ctl.timer.start", true)
	SimClock.advance(1.0)
	assert_almost_eq(timer.seconds, 24.0, 0.000001)


func test_malformed_optional_input_history_is_rejected_before_state_changes() -> void:
	var runtime := _runtime()
	var before := runtime.snapshot()
	for invalid: Variant in [true, [], {"start": true, "stop": false},
			{"start": 1, "stop": false, "reset": false},
			{"start": false, "stop": "false", "reset": false},
			{"start": false, "stop": false, "reset": null},
			{"start": false, "stop": false, "reset": false, "extra": true}]:
		var corrupt := before.duplicate(true)
		corrupt["systems"]["event_timer"]["previous_inputs"] = invalid
		assert_false(runtime.restore(corrupt), "invalid timer input history must fail validation")
		assert_true(runtime.last_checkpoint_error.contains("previous_inputs"), runtime.last_checkpoint_error)
		assert_eq(runtime.snapshot(), before, "malformed history cannot partially restore owners")


func test_shipped_checkpoint_data_accepts_legacy_two_field_timer_state() -> void:
	var runtime := _runtime()
	for name in ["orbit_coast", "retro_prep", "entry_interface"]:
		var path := "res://assets/data/missions/gemini_4/checkpoints/%s.json" % name
		var checkpoint: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		# Rebaked current-mission fixtures may carry the new optional field;
		# remove only that field to exercise the older timer owner contract.
		checkpoint["systems"]["event_timer"].erase("previous_inputs")
		assert_eq(checkpoint["systems"]["event_timer"].size(), 2, "legacy timer requires only seconds/running")
		assert_true(runtime.restore(checkpoint), name + ": " + runtime.last_checkpoint_error)
		assert_eq(runtime.systems["event_timer"].seconds, float(checkpoint["systems"]["event_timer"]["seconds"]))
