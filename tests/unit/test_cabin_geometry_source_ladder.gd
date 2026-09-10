extends GutTest

const FIXTURE := "res://reference/cabin_geometry_source_ladder.json"

func _json() -> Dictionary:
	var f := FileAccess.open(FIXTURE, FileAccess.READ)
	assert_not_null(f, "open cabin geometry source ladder")
	return JSON.parse_string(f.get_as_text())

func test_later_general_arrangement_can_advance_envelope_not_sc4_panels() -> void:
	var data := _json()
	var ga: Dictionary = data["sources"][0]
	assert_eq(ga["drawing"], "52-00103")
	assert_eq(ga["revision"], "B")
	assert_eq(ga["date"], "1964-04-01")
	assert_true(ga["use"].has("gross structural envelope"))
	assert_true(ga["not_sufficient_for"].has("SC-4 panel planes"))
	assert_true(ga["not_sufficient_for"].has("SC-4 design eye point"))

func test_early_inboard_profile_remains_configuration_limited() -> void:
	var data := _json()
	var inboard: Dictionary = data["sources"][1]
	assert_eq(inboard["drawing"], "52-00005")
	assert_eq(inboard["image_zones"].size(), 6)
	assert_true(str(inboard["configuration_warning"]).contains("not SC-4 as-flown authority"))

func test_milestone_disposition_separates_datum_from_effectivity() -> void:
	var status: Dictionary = _json()["milestone_disposition"]
	assert_true(str(status["M1C_seat_installation_orientation"]).begins_with("implemented_from_SEDR300"))
	assert_true(str(status["M1C_structural_envelope"]).begins_with("partially_unblocked"))
	assert_true(str(status["M1C_design_eye_and_reach"]).begins_with("blocked"))
	assert_true(str(status["M3C_panel_geometry"]).begins_with("blocked"))
	assert_true(str(status["rule"]).contains("Configuration authority remains independent of datum authority"))
