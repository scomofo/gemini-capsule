extends GutTest

var program: Gemini4StationkeepingProgram

func before_each() -> void:
	program = Gemini4StationkeepingProgram.load_default()

func _event(row_id: String) -> Dictionary:
	for event in program.events:
		if event["row_id"] == row_id:
			return event
	return {}

func test_program_preserves_71_source_rows_and_74_component_burns() -> void:
	assert_eq(program.events.size(), 71)
	assert_eq(program.component_count(), 74)
	assert_eq(program.events[0]["row_id"], "GT4-SK-001")
	assert_eq(program.events[-1]["row_id"], "GT4-SK-071")

func test_historical_translation_labels_resolve_to_tca_and_runtime_ids() -> void:
	var aft: Dictionary = _event("GT4-SK-006")["components"][0]
	assert_eq(aft["label"], "Aft")
	assert_eq(aft["tcas"], [9, 10])
	assert_eq(aft["runtime_ids"], ["oams_9", "oams_10"])
	var forward: Dictionary = _event("GT4-SK-020")["components"][0]
	assert_eq(forward["label"], "Forward")
	assert_eq(forward["tcas"], [11, 12])
	var combined := _event("GT4-SK-054")
	assert_eq(combined["components"].size(), 2)
	assert_eq(combined["components"][0]["label"], "Right")
	assert_eq(combined["components"][1]["label"], "Up")

func test_known_tca9_failure_rows_remove_only_tca9_from_aft_component() -> void:
	var event := _event("GT4-SK-021")
	assert_eq(event["tca9_state"], "known_failed")
	var result := program.runtime_ids_for_component(event, event["components"][0])
	assert_true(bool(result["resolved"]))
	assert_eq(result["runtime_ids"], ["oams_10"])
	for id in ["GT4-SK-022", "GT4-SK-033"]:
		assert_eq(_event(id)["tca9_state"], "known_failed")

func test_tca9_post_011337_state_requires_explicit_replay_assumption() -> void:
	var event := _event("GT4-SK-034")
	assert_eq(event["tca9_state"], "uncertain_intermittent_or_cg_shift")
	var preserve := program.runtime_ids_for_component(event, event["components"][0])
	assert_false(bool(preserve["resolved"]))
	var failed := program.runtime_ids_for_component(event, event["components"][0], Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED)
	assert_true(bool(failed["resolved"]))
	assert_eq(failed["runtime_ids"], ["oams_10"])
	var recovered := program.runtime_ids_for_component(event, event["components"][0], Gemini4StationkeepingProgram.TCA9_ASSUME_RECOVERED)
	assert_eq(recovered["runtime_ids"], ["oams_9", "oams_10"])

func test_all_66_post_alignment_reported_attitudes_produce_proper_body_bases() -> void:
	var anchor := Basis.IDENTITY
	var count := 0
	for event in program.events:
		if event["attitude"]["kind"] != "reported_gimbals":
			continue
		var result := program.body_basis_for_event(event, anchor, Basis.IDENTITY)
		assert_true(bool(result["resolved"]), event["row_id"])
		var b: Basis = result["basis"]
		assert_almost_eq(b.determinant(), 1.0, 1e-4, event["row_id"] + " right-handed basis")
		assert_almost_eq(b.x.length(), 1.0, 1e-4, event["row_id"] + " X normalized")
		assert_almost_eq(b.y.length(), 1.0, 1e-4, event["row_id"] + " Y normalized")
		assert_almost_eq(b.z.length(), 1.0, 1e-4, event["row_id"] + " Z normalized")
		count += 1
	assert_eq(count, 66)

func test_first_five_never_gain_fabricated_reported_gimbals() -> void:
	for i in range(5):
		assert_ne(program.events[i]["attitude"]["kind"], "reported_gimbals")
	var separation := program.body_basis_for_event(program.events[0], Basis.IDENTITY, Basis.IDENTITY)
	assert_false(bool(separation["resolved"]), "nearby separation snapshot is not silently promoted to exact burn-start attitude")
	for i in range(1, 5):
		var constrained := program.body_basis_for_event(program.events[i], Basis.IDENTITY, Basis.IDENTITY)
		assert_true(bool(constrained["resolved"]), program.events[i]["row_id"] + " BEF source constraint")

func test_source_text_conflict_remains_visible_in_program() -> void:
	var event := _event("GT4-SK-016")
	assert_eq(event["attitude"]["status"], "source_text_conflict")
	assert_almost_eq(float(event["attitude"]["yaw_deg"]), 350.58, 1e-9)
	assert_true(str(event["attitude"]["notes"]).contains("350.85"))
