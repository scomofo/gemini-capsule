## Historical-source replay-plan acceptance for Gemini IV Table 4-IV.
##
## This test deliberately does not claim a free-dynamics trajectory match. It
## exercises every source event through the real TCA map and Gemini gimbal
## kinematics, requiring an explicit assumption only where the Mission Report
## leaves TCA 9's later station-keeping status ambiguous.
extends GutTest

var program: Gemini4StationkeepingProgram

func before_each() -> void:
	program = Gemini4StationkeepingProgram.load_default()

func test_all_71_events_can_be_resolved_into_an_explicit_replay_plan() -> void:
	var alignment_anchor := Basis.IDENTITY
	var instantaneous_lvlh := Basis.IDENTITY
	var rows := 0
	var components := 0
	var commanded_runtime_ids := 0
	var source_burn_seconds := 0.0
	for event in program.events:
		var attitude := program.body_basis_for_event(
			event,
			alignment_anchor,
			instantaneous_lvlh,
			true) # explicit approximation only for the separation event snapshot
		assert_true(bool(attitude["resolved"]), event["row_id"] + " attitude")
		var basis: Basis = attitude["basis"]
		assert_almost_eq(basis.determinant(), 1.0, 1e-4, event["row_id"] + " body basis")
		for component in event["components"]:
			# The report does not establish an exact TCA-9 recovery time after
			# 01:13:37. This replay variant explicitly assumes it remains failed;
			# a recovered variant can be run without changing source fixtures.
			var firing := program.runtime_ids_for_component(
				event, component, Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED)
			assert_true(bool(firing["resolved"]), event["row_id"] + " firing")
			commanded_runtime_ids += firing["runtime_ids"].size()
			source_burn_seconds += float(component["burn_s"])
			components += 1
		rows += 1
	assert_eq(rows, 71)
	assert_eq(components, 74)
	assert_gt(commanded_runtime_ids, components, "aft/forward pair burns preserve paired TCAs except known/assumed TCA-9 failure")
	assert_almost_eq(source_burn_seconds, 210.125, 1e-6, "row transcription sum retained; published Table 4-V aggregate remains 210.124 s")

func test_strict_replay_stops_at_first_post_011337_tca9_ambiguity_instead_of_guessing() -> void:
	var first_unresolved := ""
	for event in program.events:
		for component in event["components"]:
			var firing := program.runtime_ids_for_component(event, component)
			if not bool(firing["resolved"]):
				first_unresolved = event["row_id"]
				break
		if first_unresolved != "":
			break
	assert_eq(first_unresolved, "GT4-SK-034")
