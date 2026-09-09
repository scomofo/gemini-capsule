extends GutTest

const FIXTURE := "res://reference/gemini4_oams_single_tca_plume_check.json"

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

func test_single_tca_plume_check_resolves_thr_sc4_05_transcription_debt() -> void:
	var d := _json(FIXTURE)
	var e: Dictionary = d["event"]
	assert_eq(int(e["tca"]), 11)
	assert_eq(e["runtime_id"], "oams_11")
	assert_almost_eq(float(e["burn_s"]), 1.1, 1e-9)
	assert_true(bool(e["free_flight"]))
	assert_almost_eq(float(e["delta_rate_deg_s"]["pitch"]), 0.30, 1e-9)
	assert_almost_eq(float(e["delta_rate_deg_s"]["roll"]), 0.10, 1e-9)
	assert_almost_eq(float(e["delta_rate_deg_s"]["yaw"]), 0.25, 1e-9)
	assert_true(bool(d["geometry_use"]["thr_sc4_05_source_transcription_resolved"]))
	assert_true(bool(d["runtime_promotion"]["eligible_as_observed_flight_case"]))

func test_plume_check_does_not_silently_close_tca9_10_geometry_decision() -> void:
	var d := _json(FIXTURE)
	assert_true(bool(d["geometry_use"]["independent_of_thr_sc4_01"]))
	assert_true(bool(d["geometry_use"]["tests_translation_thruster_off_axis_response"]))
	assert_false(bool(d["geometry_use"]["directly_resolves_tca9_10_vertical_arm"]))
