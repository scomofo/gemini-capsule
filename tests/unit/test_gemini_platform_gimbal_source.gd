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

func test_cage_bef_and_orbit_rate_reference_relationships_are_source_locked() -> void:
	var d := _json(GIMBAL_FIXTURE)
	assert_true(str(d["mode_reference_semantics"]["CAGE"]).contains("spacecraft body axes"))
	assert_true(str(d["mode_reference_semantics"]["BEF"]).contains("local-vertical/orbit-plane"))
	assert_true(str(d["mode_reference_semantics"]["ORB_RATE"]).contains("pitch-down"))
	var c: Dictionary = d["gemini_iv_known_alignment_case"]
	assert_eq(c["platform_axes_vs_spacecraft_axes_at_alignment_start_deg"], "within_1")
	assert_almost_eq(float(c["spacecraft_vs_local_horizontal_at_alignment_start_deg"]["pitch"]), -12.0, 1e-9)
	assert_almost_eq(float(c["spacecraft_vs_local_horizontal_at_alignment_start_deg"]["roll"]), 1.8, 1e-9)
	assert_almost_eq(float(c["alignment_duration_s"]), 389.0, 1e-9)
	assert_almost_eq(float(c["orbit_rate_bias_deg_hr"]), 246.4, 1e-9)

func test_positive_signs_and_nondefault_y_z_x_transform_are_source_locked() -> void:
	var d := _json(GIMBAL_FIXTURE)
	var signs: Dictionary = d["body_sign_convention"]
	assert_eq(signs["positive_pitch"], "up")
	assert_eq(signs["positive_yaw"], "right")
	assert_eq(signs["positive_roll"], "right")
	var t: Dictionary = d["reported_triplet_transform"]
	assert_eq(t["body_basis_in_platform"], "R_y(theta) * R_z(psi) * R_x(phi)")
	assert_true(bool(t["not_godot_default_euler"]))
	assert_true(str(t["source_body_rate_equations"]["p_roll"]).contains("sin(psi)"))
	assert_true(str(t["source_body_rate_equations"]["q_pitch"]).contains("cos(psi)"))
	assert_true(str(t["source_body_rate_equations"]["r_yaw"]).contains("cos(psi)"))

func test_bef_equivalent_cage_triplets_and_reference_propagation_are_locked() -> void:
	var d := _json(GIMBAL_FIXTURE)
	var ref: Dictionary = d["reference_frame_reconstruction"]
	assert_eq(ref["first_bef_alignment"]["canonical_bef_body_in_platform_gimbals_deg"], [0.0, 180.0, 0.0])
	assert_eq(ref["first_bef_alignment"]["equivalent_bef_body_in_platform_gimbals_deg"], [180.0, 0.0, 180.0])
	assert_eq(ref["post_alignment_mode"], "ORB_RATE")
	assert_almost_eq(float(ref["gemini_iv_orbit_rate_bias_deg_hr"]), 246.4, 1e-9)
	assert_true(str(ref["orbit_rate_sign"]).contains("pitch_down"))

func test_post_alignment_attitudes_are_promoted_but_full_71_rows_still_need_first_five() -> void:
	var d := _json(GIMBAL_FIXTURE)
	assert_eq(int(d["gemini_iv_stationkeeping"]["ledger_rows"]), 71)
	assert_eq(int(d["gemini_iv_stationkeeping"]["rows_with_numeric_gimbal_triplets"]), 66)
	assert_true(bool(d["runtime_gate"]["reported_triplet_to_body_basis_eligible"]))
	assert_true(bool(d["runtime_gate"]["post_alignment_stationkeeping_eci_attitude_eligible"]))
	assert_false(bool(d["runtime_gate"]["full_71_row_stationkeeping_attitude_eligible"]))
	assert_true(str(d["runtime_gate"]["do_not"]).contains("generic Euler"))
	assert_eq(d["runtime_gate"]["remaining"].size(), 2)
