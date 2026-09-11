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
	assert_true(SimClock._tickers[SimClock.Stage.SYSTEMS].has(rt.systems["sequence_control"].tick))
	assert_true(SimClock._tickers[SimClock.Stage.SYSTEMS].has(rt.systems["ace"].tick))
	assert_true(SimClock._tickers[SimClock.Stage.SYSTEMS].has(rt.systems["retro"].tick))
	assert_true(SimClock._tickers[SimClock.Stage.DYNAMICS].has(rt.dynamics.tick))
	assert_true(SimClock._tickers[SimClock.Stage.DEPENDENT].has(rt.systems["recovery"].tick))
	assert_true(SimClock._tickers[SimClock.Stage.DEPENDENT].has(rt.systems["event_timer"].tick))


func test_retro_force_applies_in_the_step_sequencer_accepts_firing() -> void:
	# First fixed step: physical MAN FIRE RETRO reaches SequenceControl and
	# becomes an accepted seq.cmd. Second step: Mission sees that command,
	# fires retro_1; Retro computes thrust; Dynamics applies it in the same
	# fixed step, proving no mission->system->dynamics one-step lag.
	Bus.reset()
	var rt := SimRuntime.build(self, "", false)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	for k in rt.systems:
		autofree(rt.systems[k])
	rt.sequencer.start("orbit_coast")
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	Bus.set_value("ctl.elec.squib_batt_2", 2)
	Bus.set_value("ctl.elec.squib_batt_3", 1)
	Bus.set_value("ctl.seq.retro_power_arm", 1)
	for i in range(1, 5):
		Bus.set_value("ctl.seq.retro_squib_%d" % i, 1)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("mission.phase"), "retro_prep")
	Bus.set_value("ctl.seq.man_fire_retro", true)
	SimClock.advance(0.02)
	assert_true(Bus.get_value("seq.cmd.retro_fire"), "SequenceControl accepted MAN FIRE RETRO")
	assert_eq(Bus.get_value("mission.phase"), "retro_prep", "Mission stage already ran this step")
	Bus.set_value("ctl.seq.man_fire_retro", false)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("mission.phase"), "retrofire")
	assert_true(Bus.get_value("retro.motor.retro_1.on"))
	assert_gt(rt.dynamics.last_force_body.x, 10000.0, "retro thrust applied in the mission-event step")
