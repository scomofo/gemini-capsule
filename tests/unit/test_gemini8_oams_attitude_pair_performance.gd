extends GutTest

const G8 := "res://reference/gemini8_oams_attitude_pair_performance.json"
const DECISION := "res://reference/gemini_oams_geometry_decision.json"

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

## JSON numbers parse as floats; compare TCA lists as ints.
func _tcas(v: Array) -> Array:
	var out := []
	for x in v:
		out.append(int(x))
	return out

func test_gemini8_oams_attitude_pair_flight_values_are_preserved() -> void:
	var d := _json(G8)
	assert_eq(d["units"]["angular_acceleration"], "deg/s^2")
	var rows: Array = d["oams_pairs"]
	assert_eq(rows.size(), 4)
	assert_eq(_tcas(rows[0]["tca"]), [1, 2])
	assert_almost_eq(float(rows[0]["flight_thrust_lbf"]), 43.0, 1e-9)
	assert_almost_eq(float(rows[0]["flight_angular_accel_deg_s2"]), 3.5, 1e-9)
	assert_eq(_tcas(rows[3]["tca"]), [7, 8])
	assert_almost_eq(float(rows[3]["flight_thrust_lbf"]), 43.0, 1e-9)
	assert_almost_eq(float(rows[3]["flight_angular_accel_deg_s2"]), 3.6, 1e-9)

func test_gemini8_table_is_independent_but_does_not_resolve_tca9_10_arm() -> void:
	var d := _json(G8)
	var use: Dictionary = d["geometry_use"]
	assert_true(bool(use["independent_of_gemini4_thr_sc4_01"]))
	assert_true(bool(use["can_test_oams_attitude_jet_station_and_lateral_arms"]))
	assert_false(bool(use["can_directly_choose_tca9_10_translation_arm"]))
	assert_true(use["calibration_requirements"].size() >= 3)

	var decision := _json(DECISION)
	assert_eq(decision["decision_status"], "blocked_pending_independent_geometry_or_maneuver_tca_attitude_acceleration_case")
	assert_false(bool(decision["preferred_drawing_target"]["decision_eligible"]), "bibliographic drawing lead alone must not resolve the TCA 9/10 arm")
