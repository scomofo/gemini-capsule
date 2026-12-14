## Runs every procedure JSON under assets/data/missions/gemini_4/procedures
## through the ProcedureRunner against a headless runtime with the real
## data-driven cockpit (MISSION_PROCEDURE_TESTING.md).
extends GutTest

const DIR := "res://assets/data/missions/gemini_4/procedures/"


func _procedure_files() -> Array:
	var out := []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			out.append(DIR + f)
	out.sort()
	return out


func _build() -> SimRuntime:
	var rt := SimRuntime.build(self, "", true)
	rt.attach_training(self)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	autofree(rt.cabin)
	for node in rt.systems.values() + rt.displays.values():
		autofree(node)
	return rt


func test_procedures_exist() -> void:
	assert_gte(_procedure_files().size(), 4)


func test_every_procedure_validates_and_passes() -> void:
	for path in _procedure_files():
		Bus.reset()
		SimClock.reset()
		var rt := _build()
		var proc := ProcedureRunner.load_json(path)
		rt.sequencer.start(proc.get("start", "orbit_coast"), 10.0)
		var runner := ProcedureRunner.new(rt)
		var ok := runner.run(proc)
		for f in runner.failures:
			gut.p("%s: %s" % [proc["id"], f])
		if not ok:
			for l in runner.log:
				gut.p("  " + l)
		assert_true(ok, "%s (%s)" % [proc["id"], path])
		if ok:
			gut.p("%s [%s]: %d steps ok" % [proc["id"], proc["fidelity"], proc["steps"].size()])
		# Free before the next iteration builds another runtime.
		for n in [rt.dynamics, rt.sequencer, rt.cabin] + rt.systems.values() + rt.displays.values():
			n.queue_free()
		await get_tree().process_frame


func test_runner_rejects_bad_procedure() -> void:
	Bus.reset()
	SimClock.reset()
	var rt := _build()
	rt.sequencer.start("orbit_coast")
	var runner := ProcedureRunner.new(rt)
	var bad := {"id": "X", "mission": "gemini_4", "phase": "orbit_coast", "fidelity": "historical", "sources": [{"id": "FAM"}],
		"steps": [{"action": "set_control", "target": "NoSuchControl", "value": 1}, {"action": "fly", "target": "x"}, {"nothing": true}]}
	assert_false(runner.run(bad))
	var joined := "\n".join(runner.failures)
	assert_true(joined.contains("unknown control id"))
	assert_true(joined.contains("unknown action"))
	assert_true(joined.contains("neither action nor expect"))
	assert_true(joined.contains("needs a source locator"))


func test_runner_rejects_truth_writes_and_unsourced_functional() -> void:
	Bus.reset()
	SimClock.reset()
	var rt := _build()
	rt.sequencer.start("orbit_coast")
	var runner := ProcedureRunner.new(rt)
	var bad := {"id": "X", "mission": "gemini_4", "phase": "orbit_coast", "fidelity": "functional",
		"sources": [{"id": "FAM", "locator": "TODO"}],
		"steps": [{"action": "set_channel", "target": "dyn.alt_m", "value": 0.0}]}
	assert_false(runner.run(bad))
	var joined := "\n".join(runner.failures)
	assert_true(joined.contains("only allowed in synthetic"))
	assert_true(joined.contains("may only write ctl.*"))
	assert_true(joined.contains("needs a source locator"))


func test_failed_expectation_reports_get_and_step() -> void:
	Bus.reset()
	SimClock.reset()
	var rt := _build()
	rt.sequencer.start("orbit_coast")
	var runner := ProcedureRunner.new(rt)
	var proc := {"id": "X", "mission": "gemini_4", "phase": "orbit_coast", "fidelity": "synthetic", "sources": [],
		"steps": [{"action": "advance_time", "seconds": 1.0}, {"expect": "channel", "target": "elec.bus.main.powered", "is_true": true}]}
	assert_false(runner.run(proc))
	assert_eq(runner.failures.size(), 1)
	assert_true(runner.failures[0].begins_with("step 2 @GET"))
