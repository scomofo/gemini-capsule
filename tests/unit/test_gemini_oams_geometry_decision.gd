extends GutTest

const DECISION_PATH := "res://reference/gemini_oams_geometry_decision.json"
const RUNTIME_PATH := "res://assets/data/spacecraft/thrusters.csv"
const FLIGHT_CASES_PATH := "res://assets/data/spacecraft/thruster_flight_cases.json"

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

func test_oams_geometry_decision_remains_blocked_on_arm_evidence_not_basic_thrust() -> void:
	var d := _json(DECISION_PATH)
	assert_eq(d["decision_status"], "blocked_pending_independent_geometry_or_maneuver_tca_attitude_acceleration_case")
	assert_eq(d["preferred_drawing_target"]["drawing"], "52-52701")
	assert_eq(d["preferred_drawing_target"]["revision"], "F")
	assert_eq(d["preferred_drawing_target"]["scan_status"], "not_located")
	assert_false(bool(d["preferred_drawing_target"]["decision_eligible"]))

func test_conflicting_tca10_arms_are_preserved_without_tuning() -> void:
	var d := _json(DECISION_PATH)
	var nesc: Dictionary = d["hypotheses"][0]
	var derived: Dictionary = d["hypotheses"][1]
	assert_eq(nesc["id"], "NESC-B4-B5")
	assert_eq(nesc["tca_10_position_in"], [20.0, 0.0, 54.7])
	assert_almost_eq(float(derived["tca_10_runtime_position_m"][2]), 1.036, 1e-9)
	assert_almost_eq(float(derived["reported_tca_10_pitch_torque_ftlbf"]), 340.0, 1e-9)
	assert_true(str(derived["independence_warning"]).contains("by construction"))

func test_independent_flight_evidence_rejects_large_thrust_shortfall_as_reconciliation() -> void:
	var d := _json(DECISION_PATH)
	assert_eq(d["thrust_magnitude_constraints"].size(), 2)
	assert_false(bool(d["thrust_hypothesis_disposition"]["large_thrust_shortfall_explains_340_vs_456_ftlbf"]))
	var note := str(d["thrust_hypothesis_disposition"]["note"])
	assert_true(note.contains("95-98 lbf"))
	assert_true(note.contains("433-447 ft*lbf"))
	assert_true(note.contains("geometry/CG/thrust-line"))

func test_prime_contractor_summary_locks_maneuver_thrust_line_as_qualitative_constraint_only() -> void:
	var d := _json(DECISION_PATH)
	var c: Dictionary = d["maneuver_thrust_line_constraint"]
	assert_eq(c["source_id"], "NASA-CR-1106")
	assert_eq(c["ntrs_document_id"], "19680016105")
	assert_eq(c["locator"], "Orbit Attitude and Maneuver System, A. Thrust Engine Design, p. 139")
	var tcas: Array = []
	for v in c["applies_qualitatively_to_runtime_radial_tcas"]:
		tcas.append(int(v))
	assert_eq(tcas, [13, 14, 15, 16])
	assert_true(bool(c["qualitative_geometry_constraint"]))
	assert_false(bool(c["numeric_geometry_decision_eligible"]))
	assert_true(str(c["design_statement"]).contains("through the vehicle center of gravity"))
	assert_true(str(c["why_not_numeric"]).contains("Do not force zero torque"))
	assert_true(str(d["runtime_disposition"]).contains("force the maneuver-thrust lines through the instantaneous runtime CG"))

func test_preseparation_tca14_observation_is_sourced_but_not_geometry_calibration() -> void:
	var d := _json(DECISION_PATH)
	var o: Dictionary = d["gemini_iv_individual_oams_observation"]
	assert_eq(o["tca"], 14)
	assert_almost_eq(float(o["burn_s"]), 1.4, 1e-9)
	assert_almost_eq(float(o["delta_rate_deg_s"]["pitch"]), -0.10, 1e-9)
	assert_almost_eq(float(o["delta_rate_deg_s"]["yaw"]), -0.36, 1e-9)
	assert_almost_eq(float(o["delta_rate_deg_s"]["roll"]), -0.27, 1e-9)
	assert_false(bool(o["free_flight"]))
	assert_false(bool(o["geometry_calibration_eligible"]))

func test_thr_sc4_05_runtime_fixture_stays_pending_until_closed_loop_regression_exists() -> void:
	var cases := _json(FLIGHT_CASES_PATH)
	var found := false
	for c in cases["cases"]:
		if c["id"] == "THR-SC4-05":
			found = true
			assert_eq(c["status"], "transcription_pending")
			assert_null(c["expect"]["observed_deg_s"])
	assert_true(found)

func test_runtime_oams_geometry_is_not_silently_promoted_to_nesc() -> void:
	var f := FileAccess.open(RUNTIME_PATH, FileAccess.READ)
	assert_not_null(f, "open runtime thrusters")
	var text := f.get_as_text()
	assert_true(text.contains("OAMS: the attitude-jet station and TCA 9/10 vertical arm are [derived]"))
	assert_true(text.contains("Tables B.4-B.5"), "header cites the NESC OAMS tables (the comment wraps between NESC and Tables)")
	assert_true(text.contains("disagree"))
