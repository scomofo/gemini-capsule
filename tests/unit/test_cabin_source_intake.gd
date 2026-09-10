extends GutTest

const INTAKE := "res://reference/incoming/sc4/cabin_geometry_intake.json"


func _json() -> Dictionary:
	var f := FileAccess.open(INTAKE, FileAccess.READ)
	assert_not_null(f, "open cabin source intake")
	return JSON.parse_string(f.get_as_text())


func test_remaining_m1c_sources_are_explicitly_external_and_blocked() -> void:
	var d := _json()
	assert_eq(d["status"], "blocked_external_source_acquisition")
	var ids: Array[String] = []
	for t in d["targets"]:
		ids.append(String(t["id"]))
	ids.sort()
	assert_eq(ids, ["52-00005-1962", "52-00103-rev-b", "gemini4-photo-set", "mcdonnell-8635-rev-1964"])
	for t in d["targets"]:
		assert_true(str(t["current_status"]).contains("not_") or str(t["current_status"]).contains("only"),
			"target remains non-promoted until the source file is actually ingested: %s" % t["id"])


func test_photo_set_cannot_be_used_as_unsolved_dimensional_authority() -> void:
	var d := _json()
	var photo := {}
	for t in d["targets"]:
		if t["id"] == "gemini4-photo-set":
			photo = t
	assert_false(photo.is_empty())
	assert_true(photo["required_photo_ids"].has("S65-29642"))
	assert_true(photo["required_photo_ids"].has("S65-29650"))
	assert_true(photo["required_photo_ids"].has("S65-30548"))
	assert_true(photo["not_allowed_to_support"].has("unsolved metric dimension extraction"))
	assert_true(photo["not_allowed_to_support"].has("overriding a dimensioned drawing by eye"))


func test_promotion_requires_provenance_effectivity_and_traceability() -> void:
	var d := _json()
	for key in ["retrieval_url_or_archive_locator", "sha256", "revision_or_photo_id", "page_or_zone_when_applicable"]:
		assert_true(d["required_file_metadata"].has(key))
	var steps: String = "\n".join(d["promotion_sequence"])
	assert_true(steps.contains("original units"))
	assert_true(steps.contains("axis/station convention"))
	assert_true(steps.contains("SC-4 effectivity"))
	assert_true(steps.contains("datum_sheet.md"))
	assert_true(steps.contains("test_cabin_datum_traceability.gd"))
