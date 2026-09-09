extends GutTest

const FIXTURE := "res://reference/gemini4_oams_single_tca_plume_check.json"

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

func test_tca11_plume_check_resolves_thr_sc4_05_source_transcription() -> void:
	var d := _json(FIXTURE)
	var s: Dictionary = d["setup"]
	assert_eq(s["acme_mode"], "RATE COMMAND")
	assert_eq(s["computer_mode"], "PRELAUNCH")
	assert_eq(s["imu_mode"], "ORBIT RATE")
	assert_eq(s["horizon_sensor"], "PRIMARY")
	assert_almost_eq(float(s["spacecraft_attitude_deg"]["pitch"]), -10.0, 1e-9)
	assert_almost_eq(float(s["spacecraft_attitude_deg"]["yaw"]), 86.0, 1e-9)
	assert_almost_eq(float(s["spacecraft_attitude_deg"]["roll"]), 8.0, 1e-9)

	var e: Dictionary = d["event"]
	assert_eq(int(e["maneuver_tca"]), 11)
	assert_eq(e["runtime_id"], "oams_11")
	assert_almost_eq(float(e["burn_s"]), 1.1, 1e-9)
	assert_true(bool(e["free_flight"]))
	assert_eq(e["attitude_control_mode"], "RATE COMMAND")
	assert_true(bool(e["attitude_control_active"]))
	assert_true(bool(e["single_maneuver_tca_commanded"]))
	assert_true(bool(e["attitude_tca_activity_may_react"]))
	assert_almost_eq(float(e["delta_rate_deg_s"]["pitch"]), 0.30, 1e-9)
	assert_almost_eq(float(e["delta_rate_deg_s"]["roll"]), 0.10, 1e-9)
	assert_almost_eq(float(e["delta_rate_deg_s"]["yaw"]), 0.25, 1e-9)
	assert_true(bool(d["geometry_use"]["thr_sc4_05_source_transcription_resolved"]))
	assert_true(bool(d["runtime_promotion"]["source_observation_eligible"]))

func test_plume_check_must_not_be_used_as_open_loop_tau_over_i_geometry_fit() -> void:
	var d := _json(FIXTURE)
	assert_true(bool(d["geometry_use"]["independent_of_thr_sc4_01"]))
	assert_true(bool(d["geometry_use"]["tests_closed_loop_response_to_translation_thruster_disturbance"]))
	assert_false(bool(d["geometry_use"]["open_loop_tau_over_i_geometry_calibration_eligible"]))
	assert_false(bool(d["runtime_promotion"]["open_loop_unit_regression_eligible"]))
	assert_true(bool(d["runtime_promotion"]["closed_loop_scenario_required"]))
	assert_true(d["runtime_promotion"]["required_scenario_elements"].size() >= 6)
	assert_false(bool(d["geometry_use"]["directly_resolves_tca9_10_vertical_arm"]))
