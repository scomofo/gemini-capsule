extends GutTest

const INTAKE := "res://reference/incoming/sc4/cabin_geometry_intake.json"


func _json() -> Dictionary:
	var f := FileAccess.open(INTAKE, FileAccess.READ)
	assert_not_null(f, "open cabin source intake")
	return JSON.parse_string(f.get_as_text())


func _target(id: String) -> Dictionary:
	for t in _json()["targets"]:
		if String(t["id"]) == id:
			return t
	return {}


func test_remaining_m1c_sources_are_explicitly_external_and_blocked() -> void:
	var d := _json()
	assert_eq(d["status"], "partially_ingested")
	var ids: Array[String] = []
	for t in d["targets"]:
		ids.append(String(t["id"]))
	ids.sort()
	assert_eq(ids, ["52-00005-1962", "52-00103-rev-b", "gemini4-photo-set", "mcdonnell-8635-rev-1964"])
	for t in d["targets"]:
		var status := str(t["current_status"])
		if status.begins_with("ingested"):
			assert_true(status.contains("pending"),
				"ingested target remains non-promoted until datum promotion completes: %s" % t["id"])
		else:
			assert_true(status.contains("not_") or status.contains("only"),
				"target remains non-promoted until the source file is actually ingested: %s" % t["id"])


func test_ingested_drawings_carry_required_file_metadata() -> void:
	for id in ["52-00103-rev-b", "52-00005-1962"]:
		var target := _target(id)
		assert_true(target.has("ingested_files"), "%s records ingested files" % id)
		for f in target["ingested_files"]:
			for key in ["original_filename", "retrieval_url_or_archive_locator", "retrieval_date", "sha256", "revision_or_photo_id"]:
				assert_true(str(f[key]).length() > 0, "%s %s has %s" % [id, f["original_filename"], key])
			assert_eq(str(f["sha256"]).length(), 64, "%s sha256 is hex digest" % f["original_filename"])
	var ga := _target("52-00103-rev-b")
	assert_true(str(ga["known_index_observation"]).contains("Verified directly on the drawing"),
		"index observation upgraded by on-drawing verification")


func test_acquisition_leads_are_reproducible_but_never_geometry_authority() -> void:
	for id in ["52-00103-rev-b", "52-00005-1962", "mcdonnell-8635-rev-1964", "gemini4-photo-set"]:
		var target := _target(id)
		assert_false(target.is_empty(), id)
		assert_true(target.has("acquisition_leads"), id)
		assert_gt(target["acquisition_leads"].size(), 0, id)
		for lead in target["acquisition_leads"]:
			assert_true(lead.has("verified_fact"), "%s lead has a bounded fact" % id)
			assert_false(bool(lead["decision_eligible"]), "%s metadata/index lead cannot promote geometry" % id)

	var ga := _target("52-00103-rev-b")
	assert_true(str(ga["acquisition_leads"][0]["url"]).contains("spaceinminiature.com"))
	assert_true(str(ga["known_index_observation"]).contains("1.7 in"))

	var report := _target("mcdonnell-8635-rev-1964")
	assert_true(str(report["current_status"]).contains("fulltext_not_located"))
	assert_true(str(report["acquisition_leads"][0]["url"]).contains("SP-4002"))
	assert_eq(String(report["acquisition_leads"][1]["ntrs_document_id"]), "19660002838")
	assert_true(str(report["search_disposition"]).contains("did not locate a readable full-text copy"))


func test_photo_set_cannot_be_used_as_unsolved_dimensional_authority() -> void:
	var photo := _target("gemini4-photo-set")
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
	assert_true(d["do_not"].has("treat bibliographic metadata as if the cited source document was acquired"))
