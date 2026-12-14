## Checkpoints must preserve input history as well as visible owner state.
extends GutTest

var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = _build()
	rt.sequencer.start("orbit_coast")
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.ctlpwr.oams", 1)
	Bus.set_value("ctl.comp.on", 1)
	rt.systems.electrical.tick(0.0)


func _build() -> SimRuntime:
	var result := SimRuntime.build(self, "", false)
	autofree(result.dynamics)
	autofree(result.sequencer)
	for system in result.systems.values() + result.displays.values():
		autofree(system)
	return result


func _pitch(rate: float) -> void:
	rt.dynamics.attitude.omega = Vector3(0.0, deg_to_rad(rate), 0.0)
	rt.dynamics._publish()


func test_rate_loop_replays_in_existing_and_fresh_runtime() -> void:
	Bus.set_value("ctl.ace.mode", 2)
	Bus.set_value("ctl.hand_controller.pitch", 0.2)
	_pitch(1.7)
	rt.systems.ace.tick(0.02)
	_pitch(1.9)
	var saved: Dictionary = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	var fuel: Dictionary = rt.dynamics.propellant.duplicate()
	var get_s := SimClock.get_seconds
	rt.systems.ace.tick(0.02)
	var reference: Dictionary = rt.systems.ace.last_duty_by_id.duplicate()
	assert_almost_eq(float(reference.oams_5), 0.5, 1e-6, "exercise the sub-step cutoff")
	_pitch(1.99)
	rt.systems.ace.tick(0.02)
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_eq(rt.dynamics.propellant, fuel, "restore consumes no fuel")
	assert_eq(SimClock.get_seconds, get_s, "restore advances no time")
	rt.systems.ace.tick(0.02)
	_assert_duties(rt.systems.ace.last_duty_by_id, reference)
	Bus.reset()
	SimClock.reset()
	var fresh := _build()
	assert_true(fresh.restore(saved), fresh.last_checkpoint_error)
	fresh.systems.ace.tick(0.02)
	_assert_duties(fresh.systems.ace.last_duty_by_id, reference)


func _assert_duties(actual: Dictionary, expected: Dictionary) -> void:
	for id in expected:
		assert_almost_eq(float(actual[id]), float(expected[id]), 1e-9, id)


func test_pending_computer_start_survives_restore_on_both_runtimes() -> void:
	Bus.set_value("ctl.comp.start", false)
	rt.systems.guidance.tick(0.02)
	Bus.set_value("ctl.comp.start", true)
	var saved := rt.snapshot()
	rt.systems.guidance.tick(0.02)
	assert_true(rt.systems.guidance.comp_running)
	var observed := []
	Bus.subscribe("guid.comp.running", func(value): observed.append(value))
	observed.clear()
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_eq(observed, [false], "restore publishes only saved truth, never a transient START")
	assert_false(rt.systems.guidance.comp_running, "publication must not consume the edge")
	rt.systems.guidance.tick(0.02)
	assert_true(rt.systems.guidance.comp_running)
	Bus.reset()
	SimClock.reset()
	var fresh := _build()
	assert_true(fresh.restore(saved), fresh.last_checkpoint_error)
	assert_false(fresh.systems.guidance.comp_running)
	fresh.systems.guidance.tick(0.02)
	assert_true(fresh.systems.guidance.comp_running)


func test_consumed_unpowered_start_is_not_replayed_when_power_returns() -> void:
	Bus.set_value("ctl.comp.on", 0)
	rt.systems.electrical.tick(0.0)
	Bus.set_value("ctl.comp.start", true)
	rt.systems.guidance.tick(0.02)
	var saved := rt.snapshot()
	Bus.reset()
	SimClock.reset()
	var fresh := _build()
	assert_true(fresh.restore(saved), fresh.last_checkpoint_error)
	Bus.set_value("ctl.comp.on", 1)
	fresh.systems.electrical.tick(0.0)
	fresh.systems.guidance.tick(0.02)
	assert_false(fresh.systems.guidance.comp_running, "held consumed input is not a new press")
	Bus.set_value("ctl.comp.start", false)
	fresh.systems.guidance.tick(0.02)
	Bus.set_value("ctl.comp.start", true)
	fresh.systems.guidance.tick(0.02)
	assert_true(fresh.systems.guidance.comp_running)


func test_legacy_checkpoint_defaults_do_not_depend_on_discarded_future() -> void:
	Bus.set_value("ctl.comp.start", true)
	_pitch(1.9)
	var saved := rt.snapshot()
	saved.systems.ace.erase("last_rate")
	saved.systems.guidance.erase("start_previous")
	_pitch(9.0)
	rt.systems.ace.tick(0.02)
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_almost_eq(float(rt.systems.ace.snapshot().get("last_rate", {}).get("pitch", -1)), 1.9, 1e-6)
	rt.systems.guidance.tick(0.02)
	assert_false(rt.systems.guidance.comp_running, "legacy held START is synchronized")


func test_liftoff_resets_get_before_publishing_event_and_checkpoint() -> void:
	rt.sequencer.start("prelaunch", 5.0)
	var observed := []
	rt.sequencer.event_fired.connect(func(id):
		if id == "liftoff": observed.append(SimClock.get_seconds))
	rt.sequencer.inject_event("liftoff")
	assert_eq(observed, [0.0], "listeners see the liftoff epoch")
	assert_eq(Bus.get_value("mission.event_get.liftoff"), 0.0)
	assert_eq(rt.snapshot().mission.fired.liftoff, 0.0)
	assert_eq(rt.sequencer.phase, "launch")
	var saved := rt.snapshot()
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_eq(Bus.get_value("mission.event_get.liftoff"), 0.0)
	assert_eq(observed.size(), 1, "restore does not fire liftoff again")


func test_ground_supply_restores_before_and_after_disconnect() -> void:
	rt.sequencer.start("prelaunch", 10.0)
	Bus.set_value("ctl.elec.main_batt_1", 0)
	Bus.set_value("ctl.ground.external_power", true)
	rt.systems.electrical.tick(0.0)
	var connected: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	assert_true(Bus.get_value("elec.external.connected"))
	SimClock.advance(7.2)
	assert_false(Bus.get_value("elec.external.connected"))
	var disconnected: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	assert_true(rt.restore(connected), rt.last_checkpoint_error)
	assert_true(Bus.get_value("elec.external.connected"))
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_true(rt.restore(disconnected), rt.last_checkpoint_error)
	assert_false(Bus.get_value("elec.external.connected"))
	Bus.reset()
	SimClock.reset()
	var fresh := _build()
	assert_true(fresh.restore(connected), fresh.last_checkpoint_error)
	assert_true(Bus.get_value("elec.external.connected"))
	fresh.sequencer.inject_event("liftoff")
	assert_false(Bus.get_value("elec.external.connected"), "early liftoff disconnects immediately")
	assert_false(Bus.get_value("elec.bus.main.powered"))


func test_battery_test_restore_republishes_without_spending_charge() -> void:
	Bus.set_value("ctl.elec.main_batt_1", 2)
	Bus.set_value("ctl.elec.meter_sel", 4)
	rt.systems.electrical.tick(2.0)
	var saved: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	var amps: float = Bus.get_value("elec.meter.amps")
	var charge: float = rt.systems.electrical.charge_ah["main_batt_1"]
	rt.systems.electrical.tick(10.0)
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_almost_eq(float(rt.systems.electrical.charge_ah["main_batt_1"]), charge, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.meter.amps")), amps, 1e-9)
	Bus.reset()
	SimClock.reset()
	var fresh := _build()
	assert_true(fresh.restore(saved), fresh.last_checkpoint_error)
	assert_almost_eq(float(fresh.systems.electrical.charge_ah["main_batt_1"]), charge, 1e-9)
	assert_almost_eq(float(Bus.get_value("elec.meter.amps")), amps, 1e-9)
	assert_false(Bus.get_value("elec.bus.main.powered"))
	fresh.systems.electrical.tick(3.6)
	assert_almost_eq(float(fresh.systems.electrical.charge_ah["main_batt_1"]), charge - amps * 0.001, 1e-9)


func test_pending_and_open_overload_breakers_round_trip() -> void:
	Bus.set_value("ctl.elec.protection_enabled", true)
	Bus.set_value("ctl.elec.fault.ace.extra_amps", 10.0)
	var pending: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	rt.systems.electrical.tick(0.02)
	assert_false(Bus.get_value("ctl.elec.cb.ace"))
	var opened: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	assert_true(rt.restore(pending), rt.last_checkpoint_error)
	assert_true(rt.systems.electrical._closed("ctl.elec.cb.ace"))
	rt.systems.electrical.tick(0.02)
	assert_false(Bus.get_value("ctl.elec.cb.ace"))
	Bus.reset()
	SimClock.reset()
	var fresh := _build()
	assert_true(fresh.restore(opened), fresh.last_checkpoint_error)
	assert_false(Bus.get_value("ctl.elec.cb.ace"))
	assert_false(Bus.get_value("elec.load.ace.powered"))
	assert_true(fresh.restore(pending), fresh.last_checkpoint_error)
	assert_true(fresh.systems.electrical._closed("ctl.elec.cb.ace"))
	fresh.systems.electrical.tick(0.02)
	assert_false(Bus.get_value("ctl.elec.cb.ace"))
