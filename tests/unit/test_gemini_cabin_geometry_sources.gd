extends GutTest

const FIXTURE := "res://reference/gemini_cabin_geometry_sources.json"

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

func test_seat_orientation_is_source_backed_independently_of_seat_position() -> void:
	var d := _json(FIXTURE)
	var seat: Dictionary = d["seat_orientation"]
	assert_eq(seat["status"], "sourced")
	assert_almost_eq(float(seat["outboard_cant_deg"]), 12.0, 1e-9)
	assert_almost_eq(float(seat["forward_cant_deg"]), 8.0, 1e-9)
	assert_true(bool(d["m1c_m3c_gate"]["seat_orientation_eligible"]))
	assert_false(bool(d["m1c_m3c_gate"]["seat_structural_reference_point_eligible"]))

func test_sedr_12_deg_cant_must_not_be_confused_with_current_seat_back_field() -> void:
	var d := _json(FIXTURE)
	var w: Dictionary = d["runtime_semantic_warning"]
	assert_eq(w["current_field"], "CabinDatum.seat_back_angle_deg")
	assert_almost_eq(float(w["current_value_deg"]), 12.0, 1e-9)
	assert_false(bool(w["same_as_sedr_outboard_cant"]))
	assert_false(bool(w["same_as_sedr_forward_cant"]))
	assert_true(str(w["implementation_requirement"]).contains("whole-seat"))
	assert_false(bool(d["m1c_m3c_gate"]["existing_seat_back_angle_promotable_from_this_source"]))

func test_early_52_00005_is_located_but_not_sc4_geometry_authority() -> void:
	var d := _json(FIXTURE)
	var dwg: Dictionary = d["drawing_52_00005"]
	assert_eq(dwg["drawing"], "52-00005")
	assert_eq(dwg["date"], "1962-01-29")
	assert_true(str(dwg["access_status"]).contains("publicly_indexed"))
	assert_true(str(dwg["configuration_authority"]).contains("not_sc4"))
	assert_eq(dwg["captured_views"].size(), 6)

func test_sc4_sedr_panel_figures_are_configuration_evidence_not_metric_geometry() -> void:
	var d := _json(FIXTURE)
	var panel: Dictionary = d["sedr300_sc4_panel_figures"]
	assert_eq(panel["status"], "located_and_visually_verified_staging_only")
	assert_eq(panel["source_id"], "FAM-PANEL")
	assert_eq(panel["figures"].size(), 2)
	assert_eq(panel["figures"][0]["effectivity"], "S/C 4")
	assert_eq(panel["figures"][0]["printed_page"], "3-23")
	assert_eq(int(panel["figures"][0]["pdf_page"]), 65)
	assert_eq(panel["figures"][1]["effectivity"], "S/C 4")
	assert_eq(panel["figures"][1]["printed_page"], "3-24")
	assert_eq(int(panel["figures"][1]["pdf_page"]), 66)
	assert_false(bool(panel["metric_geometry_promotable"]))
	assert_false(bool(d["m1c_m3c_gate"]["command_pilot_design_eye_point_eligible"]))
	assert_false(bool(d["m1c_m3c_gate"]["primary_panel_planes_eligible"]))
	assert_false(bool(d["m1c_m3c_gate"]["quantitative_overlay_eligible"]))

func test_later_sources_narrow_but_do_not_open_quantitative_m3c_gate() -> void:
	var d := _json(FIXTURE)
	var ga: Dictionary = d["drawing_52_00103"]
	assert_eq(ga["revision"], "B")
	assert_eq(ga["date"], "1964-04-01")
	assert_almost_eq(float(ga["known_numeric_observation"]["heatshield_base_wider_than_adjacent_adapter_in"]), 1.7, 1e-9)
	var spec: Dictionary = d["crew_station_specification"]
	assert_eq(spec["report"], "8635")
	assert_eq(spec["later_revision_reference"], "Revised April 1964")
	assert_false(bool(spec["fulltext_acquired"]))
	assert_false(bool(d["m1c_m3c_gate"]["quantitative_overlay_eligible"]))
	assert_false(bool(d["m1c_m3c_gate"]["command_pilot_design_eye_point_eligible"]))
	assert_false(bool(d["m1c_m3c_gate"]["primary_panel_planes_eligible"]))
