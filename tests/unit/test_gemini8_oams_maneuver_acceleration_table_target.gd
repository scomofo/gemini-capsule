extends GutTest

const FIXTURE := "res://reference/gemini8_oams_maneuver_acceleration_table_target.json"

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

func test_table_identity_is_exact_and_numeric_rows_remain_empty() -> void:
	var d := _json(FIXTURE)
	assert_eq(d["primary_source"]["report"], "MSC-G-R-66-4")
	assert_eq(d["primary_source"]["table"], "5.1.8-III")
	assert_eq(d["primary_source"]["report_page"], "5-95")
	assert_true(str(d["primary_source"]["title"]).contains("OAMS MANEUVER-THRUSTER FIRINGS"))
	assert_false(bool(d["numeric_transcription"]["complete"]))
	assert_eq(d["numeric_transcription"]["rows"].size(), 0)

func test_search_ocr_cannot_promote_translation_geometry() -> void:
	var d := _json(FIXTURE)
	var rejected: Array = d["numeric_transcription"]["rejected_provenance"]
	assert_true(rejected.has("search_snippet_ocr"))
	assert_true(rejected.has("figure_or_table_ocr_without_visual_verification"))
	assert_false(bool(d["decision_value"]["geometry_decision_eligible_now"]))
	assert_true(d["decision_value"]["promotion_requirements"].size() >= 4)

func test_full_document_ocr_candidate_is_quarantined() -> void:
	var d := _json(FIXTURE)
	var candidate: Dictionary = d["candidate_transcription"]
	assert_eq(candidate["status"], "quarantined_pending_visual_verification")
	assert_false(bool(candidate["eligible_for_runtime_or_geometry_decision"]))
	assert_eq(candidate["rows"].size(), 11)
	assert_eq(candidate["source_route"], "SCRIBD-FULL-DOCUMENT-TEXT")
	assert_almost_eq(float(candidate["candidate_accuracy_note_deg_s2"]), 0.03, 0.000001)
	assert_true(str(candidate["promotion_block"]).contains("page 5-95"))
	assert_eq(d["numeric_transcription"]["rows"].size(), 0)
