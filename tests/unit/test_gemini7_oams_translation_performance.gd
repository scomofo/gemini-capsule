extends GutTest

const FIXTURE := "res://reference/gemini7_oams_translation_performance.json"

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

func test_tca_9_10_linear_acceleration_matches_flight_within_five_percent() -> void:
	var data := _json(FIXTURE)
	var compared := 0
	for row in data["rows"]:
		if _tcas(row["tca"]) == [9, 10] and row["actual_accel_ft_s2"] != null:
			var calculated := float(row["calculated_accel_ft_s2"])
			var actual := float(row["actual_accel_ft_s2"])
			var rel_error := absf(actual - calculated) / calculated
			assert_lte(rel_error, 0.05, str(row["maneuver"]) + " actual vs calculated acceleration")
			compared += 1
	assert_eq(compared, 5, "five TCA 9/10 rows have complete acceleration data")

func test_tca_16_linear_acceleration_is_independently_constrained() -> void:
	var data := _json(FIXTURE)
	var found := false
	for row in data["rows"]:
		if _tcas(row["tca"]) == [16]:
			assert_almost_eq(float(row["calculated_accel_ft_s2"]), 0.38, 1e-9)
			assert_almost_eq(float(row["actual_accel_ft_s2"]), 0.41, 1e-9)
			found = true
	assert_true(found, "Gemini VII TCA 16 row retained")

func test_translation_performance_does_not_claim_to_decide_moment_arm() -> void:
	var data := _json(FIXTURE)
	assert_true(bool(data["interpretation"]["independent_of_gemini4_thr_sc4_01"]))
	assert_true(bool(data["interpretation"]["thrust_performance_constraint"]))
	assert_false(bool(data["interpretation"]["geometry_decision_eligible"]))
	assert_true(str(data["interpretation"]["reason"]).contains("moment arm"))
	assert_true(str(data["interpretation"]["decision_consequence"]).contains("within a few percent"))
