extends GutTest

const TRANSCRIPTION := "res://reference/gemini_entry_aero_transcription.json"
const AERO_RUNTIME := "res://assets/data/spacecraft/aero.json"

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

func _observation_by_claim_fragment(data: Dictionary, fragment: String) -> Dictionary:
	for item in data["source_observations"]:
		if str(item.get("claim", "")).contains(fragment):
			return item
	return {}

func test_prose_guardrails_lock_known_mach_reynolds_and_cp_shift_constraints() -> void:
	var data := _json(TRANSCRIPTION)
	assert_false(bool(data["runtime_eligible"]))
	assert_eq(data["raw_points"].size(), 0, "no graph-derived coefficient points are accepted yet")

	var coverage := _observation_by_claim_fragment(data, "Mach-number coverage")
	assert_eq(coverage["mach_range"], [7.0, 20.0])
	assert_eq(coverage["provenance"], "prose")

	var cp_shift := _observation_by_claim_fragment(data, "sudden rearward pressure-center shift")
	assert_eq(cp_shift["re2d_shift_bracket"], [2400.0, 5400.0])
	assert_eq(cp_shift["provenance"], "prose")

	var langley := _observation_by_claim_fragment(data, "Langley Mach 6.89")
	assert_almost_eq(float(langley["langley_check_mach"]), 6.89, 1e-9)
	assert_true(langley["missions_indicating_cp_shift"].has("GT4"))

	var regimes := _observation_by_claim_fragment(data, "two normal-shock Reynolds-number regimes")
	assert_eq(regimes["re2d_comparison_values"], [2000.0, 65000.0])

func test_transcription_policy_rejects_ocr_and_requires_row_level_provenance() -> void:
	var data := _json(TRANSCRIPTION)
	var policy: Dictionary = data["manual_transcription_policy"]
	assert_true(policy["accepted_provenance"].has("manual_visual_transcription"))
	assert_true(policy["accepted_provenance"].has("published_table"))
	assert_true(policy["rejected_provenance"].has("figure_ocr"))
	for field in ["source_id", "figure", "page", "series", "mach", "angle_of_attack_deg", "lift_to_drag"]:
		assert_true(policy["required_raw_point_fields"].has(field), "required raw point field: " + field)
	assert_true(str(policy["rule"]).contains("human-checked visual transcription"))

func test_current_runtime_remains_explicitly_estimated_until_aero_table_gate_opens() -> void:
	var source := _json(TRANSCRIPTION)
	var runtime := _json(AERO_RUNTIME)
	assert_false(bool(source["runtime_eligible"]))
	assert_true(str(runtime["_note"]).contains("[estimated]"))
	assert_true(str(runtime["trim"]["_note"]).contains("[estimated]"))
	assert_false(runtime.has("source_table_id"), "runtime must not claim a sourced aero table before transcription is complete")
