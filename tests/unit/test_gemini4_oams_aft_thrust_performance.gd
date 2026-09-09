extends GutTest

const FIXTURE := "res://reference/gemini4_oams_aft_thrust_performance.json"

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

func test_gemini4_aft_tca_thrust_is_near_nominal_in_two_independent_postflight_estimates() -> void:
	var data := _json(FIXTURE)
	var thrust: Dictionary = data["aft_tca_thrust_lbf"]
	assert_almost_eq(float(thrust["acceptance_test_corrected_for_flight_temperature_pressure"]), 95.0, 1e-9)
	assert_almost_eq(float(thrust["trajectory_fit_required_average"]), 98.0, 1e-9)
	assert_eq(_tcas(thrust["tca"]), [9, 10])

func test_thrust_evidence_narrows_but_does_not_claim_to_solve_geometry() -> void:
	var data := _json(FIXTURE)
	var interp: Dictionary = data["interpretation"]
	assert_true(bool(interp["independent_of_thr_sc4_01_arm_derivation"]))
	assert_true(bool(interp["thrust_magnitude_constraint"]))
	assert_false(bool(interp["geometry_decision_eligible"]))
	assert_true(str(interp["geometry_consequence"]).contains("433-447 ft*lbf"))
	assert_true(str(interp["geometry_consequence"]).contains("340 ft*lbf"))
