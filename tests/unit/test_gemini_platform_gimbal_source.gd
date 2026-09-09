extends GutTest

const GIMBAL_FIXTURE := "res://reference/gemini_platform_gimbal_kinematics.json"

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

func test_platform_gimbal_nesting_and_computer_outputs_are_source_locked() -> void:
	var d := _json(GIMBAL_FIXTURE)
	var p: Dictionary = d["platform"]
	assert_eq(p["gimbal_order_inside_to_outside"], [
		"gimbal_1_pitch",
		"gimbal_2_inner_roll",
		"gimbal_3_yaw",
		"gimbal_4_outer_roll"
	])
	assert_eq(p["freedom"]["gimbal_2_inner_roll_deg"], [-15.0, 15.0])
	assert_almost_eq(float(p["inner_roll_to_yaw_nominal_separation_deg"]), 90.0, 1e-9)
	assert_eq(p["computer_reported_angles"]["pitch"], "gimbal_1_pitch")
	assert_eq(p["computer_reported_angles"]["yaw"], "gimbal_3_yaw")
	assert_eq(p["computer_reported_angles"]["roll"], "gimbal_4_outer_roll")
	assert_false(bool(p["inner_roll_is_normal_reported_attitude_angle"]))

func test_cage_and_bef_reference_relationships_are_source_locked() -> void:
	var d := _json(GIMBAL_FIXTURE)
	assert_true(str(d["mode_reference_semantics"]["CAGE"]).contains("spacecraft body axes"))
	assert_true(str(d["mode_reference_semantics"]["SEF_BEF"]).contains("local vertical"))
	assert_true(str(d["mode_reference_semantics"]["SEF_BEF"]).contains("orbit plane"))
	var c: Dictionary = d["gemini_iv_known_alignment_case"]
	assert_eq(c["platform_axes_vs_spacecraft_axes_at_alignment_start_deg"], "within_1")
	assert_almost_eq(float(c["spacecraft_vs_local_horizontal_at_alignment_start_deg"]["pitch"]), -12.0, 1e-9)
	assert_almost_eq(float(c["spacecraft_vs_local_horizontal_at_alignment_start_deg"]["roll"]), 1.8, 1e-9)
	assert_almost_eq(float(c["alignment_duration_s"]), 389.0, 1e-9)

func test_stationkeeping_attitude_transform_remains_explicitly_gated() -> void:
	var d := _json(GIMBAL_FIXTURE)
	assert_eq(int(d["gemini_iv_stationkeeping"]["ledger_rows"]), 71)
	assert_eq(int(d["gemini_iv_stationkeeping"]["rows_with_numeric_gimbal_triplets"]), 66)
	assert_false(bool(d["runtime_gate"]["body_attitude_transform_eligible"]))
	assert_true(str(d["runtime_gate"]["do_not"]).contains("ordinary Euler angles"))
	assert_true(d["runtime_gate"]["resolved"].size() >= 4)
	assert_eq(d["runtime_gate"]["missing_source_or_validation"].size(), 2)
