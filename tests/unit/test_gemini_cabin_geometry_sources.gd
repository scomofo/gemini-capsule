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
	assert_true(bool(d["m1c_m3c_gate"]["seat_orientation_implemented"]))
	assert_false(bool(d["m1c_m3c_gate"]["seat_structural_reference_point_eligible"]))

func test_sourced_cants_are_whole_seat_fields_not_the_estimated_back_rake() -> void:
	var d := _json(FIXTURE)
	var impl: Dictionary = d["runtime_implementation"]
	assert_eq(impl["status"], "implemented")
	assert_true(impl["fields"].has("CabinDatum.seat_outboard_cant_deg"))
	assert_true(impl["fields"].has("CabinDatum.seat_forward_cant_deg"))
	assert_eq(impl["design_eye_anchor_status"], "estimated_unchanged")
	assert_eq(impl["seat_back_rake_status"], "estimated_unchanged")
	assert_true(str(impl["rotation_representation"]).contains("implementation representation"))

	var w: Dictionary = d["runtime_semantic_warning"]
	assert_eq(w["current_field"], "CabinDatum.seat_back_angle_deg")
	assert_almost_eq(float(w["current_value_deg"]), 12.0, 1e-9)
	assert_false(bool(w["same_as_sedr_outboard_cant"]))
	assert_false(bool(w["same_as_sedr_forward_cant"]))
	assert_true(str(w["implementation_requirement"]).contains("now implemented"))
	assert_false(bool(d["m1c_m3c_gate"]["existing_seat_back_angle_promotable_from_this_source"]))

func test_early_52_00005_is_located_but_not_sc4_geometry_authority() -> void:
	var d := _json(FIXTURE)
	var dwg: Dictionary = d["drawing_52_00005"]
	assert_eq(dwg["drawing"], "52-00005")
	assert_eq(dwg["date"], "1962-01-29")
	assert_true(str(dwg["access_status"]).contains("publicly_indexed"))
	assert_true(str(dwg["configuration_authority"]).contains("not_sc4"))
	assert_eq(dwg["captured_views"].size(), 6)

func test_later_sources_narrow_but_do_not_open_quantitative_m3c_gate() -> void:
	var d := _json(FIXTURE)
	var ga: Dictionary = d["drawing_52_00103"]
	assert_eq(ga["revision"], "B")
	assert_eq(ga["date"], "1964-04-01")
	assert_almost_eq(float(ga["known_numeric_observation"]["heatshield_base_wider_than_adjacent_adapter_in"]), 1.7, 1e-9)
	var spec: Dictionary = d["crew_station_specification"]
	assert_eq(spec["report"], "8635")
	assert_eq(spec["later_revision_reference"], "Revised April 1964")
	assert_false(bool(d["m1c_m3c_gate"]["quantitative_overlay_eligible"]))
	assert_false(bool(d["m1c_m3c_gate"]["command_pilot_design_eye_point_eligible"]))
	assert_false(bool(d["m1c_m3c_gate"]["primary_panel_planes_eligible"]))
