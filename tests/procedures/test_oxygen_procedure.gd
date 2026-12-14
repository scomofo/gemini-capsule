## Run the source-backed routing exercise through real cockpit controls.
extends GutTest

const PROCEDURE := "res://assets/data/missions/gemini_4/procedures/oxygen_high_rate_check.json"
const ASSIST := preload("res://src/mission/checklist_assist.gd")
var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = SimRuntime.build(self, "", true)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	autofree(rt.cabin)
	for node in rt.systems.values() + rt.displays.values():
		autofree(node)
	rt.sequencer.start("orbit_coast")


func _run_check() -> void:
	var pulls := {"count": 0}
	rt.controls["O2Recock"].activated.connect(func(): pulls["count"] += 1)
	var runner := ProcedureRunner.new(rt)
	assert_true(runner.run(ProcedureRunner.load_json(PROCEDURE)), "\n".join(runner.failures))
	assert_eq(pulls["count"], 1, "runner used the physical handle's pull interaction")
	assert_false(rt.controls["O2Recock"].pressed, "runner released the physical handle")


func test_oxygen_check_from_fresh_orbit_before_tr5() -> void:
	_run_check()


func test_same_oxygen_check_resets_the_powered_post_tr5_latch() -> void:
	# Late-orbit test fixture only. The product procedure neither writes a
	# time channel nor advances the mission to force a retrograde cue.
	SimClock.get_seconds = float(rt.mission.data["retrofire_get_s"]) - 250.0
	_run_check()


func test_crew_guide_highlights_recock_and_waits_for_pull_and_release() -> void:
	var assist: Node = add_child_autofree(ASSIST.new())
	assist.load(PROCEDURE)
	rt.controls["MainBatt1"].set_position_index(2)
	rt.controls["SquibBatt1"].set_position_index(2)
	rt.controls["CbSuitFan"].set_closed(true)
	SimClock.advance(0.04)
	rt.controls["O2HiRate"].press()
	SimClock.advance(0.04)
	rt.controls["O2HiRate"].release()
	SimClock.advance(0.04)
	assert_eq(Bus.get_value("present.checklist.next_control"), "O2Recock", "real guide targets the mechanical grip")
	assert_eq(Bus.get_value("present.checklist.text"), "O2 HI RATE RECOCK — PULL")
	rt.controls["O2Recock"].pull()
	SimClock.advance(0.04)
	assert_eq(Bus.get_value("present.checklist.text"), "Release O2 HI RATE RECOCK", "held grip cannot complete the guide")
	rt.controls["O2Recock"].release()
	SimClock.advance(0.02)
	assert_true(Bus.get_value("present.checklist.done"))


func test_wrong_action_type_and_invalid_hold_fail_before_any_crew_action() -> void:
	var proc := ProcedureRunner.load_json(PROCEDURE)
	proc["steps"] = [
		{"action": "pull_control", "target": "MainBatt1"},
		{"action": "press_control", "target": "O2Recock"},
		{"action": "pull_breaker", "target": "O2Recock"},
		{"action": "pull_control", "target": "O2Recock", "hold_s": -0.1},
		{"action": "pull_control", "target": "O2Recock", "hold_s": "bad"},
		{"action": "pull_control", "target": "O2Recock", "hold_s": INF},
	]
	var runner := ProcedureRunner.new(rt)
	var get_before := SimClock.get_seconds
	assert_false(runner.run(proc))
	var failures := "\n".join(runner.failures)
	assert_true(failures.contains("MainBatt1 cannot perform pull_control") \
		and failures.contains("O2Recock cannot perform press_control") \
		and failures.contains("O2Recock cannot perform pull_breaker"), failures)
	assert_true(failures.contains("step 4: hold_s") and failures.contains("step 5: hold_s") \
		and failures.contains("step 6: hold_s"), failures)
	assert_almost_eq(SimClock.get_seconds, get_before, 1e-9, "validation precedes simulation/mutation")
