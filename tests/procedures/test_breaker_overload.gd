extends GutTest


func test_overload_procedure_and_installed_rating_consistency() -> void:
	Bus.reset()
	SimClock.reset()
	var rt := SimRuntime.build(self, "", true)
	for node in [rt.dynamics, rt.sequencer, rt.cabin] + rt.systems.values() + rt.displays.values():
		autofree(node)
	rt.sequencer.start("orbit_coast")
	var ratings: Dictionary = rt.systems.electrical.config.protection.ratings_amps
	var matched := 0
	for load in rt.systems.electrical.config.loads:
		for control in rt.controls.values():
			if control.get("channel") == load.breaker:
				assert_almost_eq(float(control.get("rated_amps")), float(ratings[load.id]), 1e-9, load.id)
				matched += 1
	assert_eq(matched, 10, "ACME INV, LIGHTS CABIN, LIGHTS ATT IND, AUDIO & UHF T/R 1-2, SUIT FANS 1-2, CABIN FAN and DC-DC CONV (both converters; no automatic protection); PLATFORM, COMPUTER, INSTR and SEQ have no breaker")
	var runner := ProcedureRunner.new(rt)
	assert_true(runner.run(ProcedureRunner.load_json("res://assets/data/missions/gemini_4/procedures/breaker_overload.json")), str(runner.failures))
	assert_true(rt.controls.CbAce.closed)
	Bus.set_value("ctl.elec.fault.ace.extra_amps", 10.0)
	rt.systems.electrical.tick(0.02)
	assert_false(rt.controls.CbAce.closed)
	var saved: Variant = SimRuntime.from_json(SimRuntime.to_json(rt.snapshot()))
	rt.controls.CbAce.set_closed(true)
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_false(rt.controls.CbAce.closed, "checkpoint restores the physical handle")
	assert_false(Bus.get_value("elec.load.ace.powered"))
