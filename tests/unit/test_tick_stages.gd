## ARCHITECTURE.md §7.1: tickers run in stage order regardless of the
## order they were registered in.
extends GutTest

var _order: Array = []


func before_each() -> void:
	SimClock.reset()
	_order.clear()


func _mk(name: String) -> Callable:
	return func(_dt): _order.append(name)


func test_stage_order_beats_registration_order() -> void:
	SimClock.add_ticker(_mk("dependent"), SimClock.Stage.DEPENDENT)
	SimClock.add_ticker(_mk("dynamics"), SimClock.Stage.DYNAMICS)
	SimClock.add_ticker(_mk("systems"), SimClock.Stage.SYSTEMS)
	SimClock.add_ticker(_mk("guidance"), SimClock.Stage.POWER_GUIDANCE)
	SimClock.add_ticker(_mk("mission"), SimClock.Stage.MISSION)
	SimClock.advance(0.02)
	assert_eq(_order, ["mission", "guidance", "systems", "dynamics", "dependent"])


func test_runtime_registers_each_owner_in_its_stage() -> void:
	Bus.reset()
	var rt := SimRuntime.build(self, "", false)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	for k in rt.systems:
		autofree(rt.systems[k])
	assert_true(SimClock._tickers[SimClock.Stage.MISSION].has(rt.sequencer.tick))
	assert_true(SimClock._tickers[SimClock.Stage.POWER_GUIDANCE].has(rt.systems["electrical"].tick))
	assert_true(SimClock._tickers[SimClock.Stage.POWER_GUIDANCE].has(rt.systems["guidance"].tick))
	assert_true(SimClock._tickers[SimClock.Stage.SYSTEMS].has(rt.systems["ace"].tick))
	assert_true(SimClock._tickers[SimClock.Stage.SYSTEMS].has(rt.systems["retro"].tick))
	assert_true(SimClock._tickers[SimClock.Stage.DYNAMICS].has(rt.dynamics.tick))
	assert_true(SimClock._tickers[SimClock.Stage.DEPENDENT].has(rt.systems["recovery"].tick))
	assert_true(SimClock._tickers[SimClock.Stage.DEPENDENT].has(rt.systems["event_timer"].tick))


func test_retro_force_applies_in_the_step_it_fires() -> void:
	# Sequencer fires retro_1 -> Retro computes thrust -> Dynamics applies
	# it, all within one fixed step (no one-step lag).
	Bus.reset()
	var rt := SimRuntime.build(self, "", false)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	for k in rt.systems:
		autofree(rt.systems[k])
	rt.sequencer.start("orbit_coast")
	Bus.set_value("ctl.seq.retro_arm", 1)
	SimClock.advance(0.02)
	Bus.set_value("ctl.seq.retro_fire", 1)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("mission.phase"), "retrofire")
	assert_true(Bus.get_value("retro.motor.retro_1.on"))
	assert_gt(rt.dynamics.last_force_body.x, 10000.0, "retro thrust applied in the same step")
