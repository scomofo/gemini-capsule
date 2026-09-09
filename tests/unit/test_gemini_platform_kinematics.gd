extends GutTest


func _assert_v3_near(actual: Vector3, expected: Vector3, tolerance: float, label: String) -> void:
	assert_almost_eq(actual.x, expected.x, tolerance, label + " x")
	assert_almost_eq(actual.y, expected.y, tolerance, label + " y")
	assert_almost_eq(actual.z, expected.z, tolerance, label + " z")


func _assert_basis_near(actual: Basis, expected: Basis, tolerance: float, label: String) -> void:
	_assert_v3_near(actual.x, expected.x, tolerance, label + " basis x")
	_assert_v3_near(actual.y, expected.y, tolerance, label + " basis y")
	_assert_v3_near(actual.z, expected.z, tolerance, label + " basis z")


func _finite_difference_body_rate(
		pitch: float,
		yaw: float,
		roll: float,
		pitch_rate: float,
		yaw_rate: float,
		roll_rate: float,
		dt: float) -> Vector3:
	var r0 := GeminiPlatformKinematics.body_basis_in_platform(pitch, yaw, roll)
	var r1 := GeminiPlatformKinematics.body_basis_in_platform(
		pitch + pitch_rate * dt,
		yaw + yaw_rate * dt,
		roll + roll_rate * dt)
	# R0^T R1 = I + [omega_body]x dt + O(dt^2).
	var d := r0.inverse() * r1
	return Vector3(
		(d.y.z - d.z.y) / (2.0 * dt),
		(d.z.x - d.x.z) / (2.0 * dt),
		(d.x.y - d.y.x) / (2.0 * dt))


func test_caged_zero_gimbals_are_body_axis_identity() -> void:
	var b := GeminiPlatformKinematics.body_basis_in_platform_deg(0.0, 0.0, 0.0)
	_assert_v3_near(b.x, Vector3.RIGHT, 1e-6, "body +X")
	_assert_v3_near(b.y, Vector3.UP, 1e-6, "body +Y")
	_assert_v3_near(b.z, Vector3.BACK, 1e-6, "body +Z")


func test_positive_reported_angles_match_gemini_body_signs() -> void:
	var pitch := GeminiPlatformKinematics.body_basis_in_platform_deg(90.0, 0.0, 0.0)
	_assert_v3_near(pitch.x, Vector3(0, 0, -1), 1e-5, "+pitch nose direction")
	var yaw := GeminiPlatformKinematics.body_basis_in_platform_deg(0.0, 90.0, 0.0)
	_assert_v3_near(yaw.x, Vector3(0, 1, 0), 1e-5, "+yaw nose direction")
	var roll := GeminiPlatformKinematics.body_basis_in_platform_deg(0.0, 0.0, 90.0)
	_assert_v3_near(roll.y, Vector3(0, 0, 1), 1e-5, "+roll starboard axis")


func test_bef_cage_equivalent_triplets_are_same_retrograde_heads_down_orientation() -> void:
	var canonical := GeminiPlatformKinematics.bef_body_basis_in_platform()
	var alternate := GeminiPlatformKinematics.body_basis_in_platform_deg(180.0, 0.0, 180.0)
	_assert_basis_near(canonical, alternate, 1e-5, "BEF equivalent cage triplets")
	_assert_v3_near(canonical.x, Vector3.LEFT, 1e-5, "BEF nose retrograde")
	_assert_v3_near(canonical.y, Vector3.DOWN, 1e-5, "BEF starboard reversed")
	_assert_v3_near(canonical.z, Vector3.BACK, 1e-5, "BEF crew-down remains nadir")


func test_gemini4_orbit_rate_reference_uses_reported_246_4_deg_hr_pitch_down_bias() -> void:
	var anchor := Basis.IDENTITY
	var at_alignment := GeminiPlatformKinematics.gemini4_orbit_rate_reference_basis_in_eci(anchor, 1200.0)
	_assert_basis_near(at_alignment, anchor, 1e-6, "alignment epoch reference")
	var after_hour := GeminiPlatformKinematics.gemini4_orbit_rate_reference_basis_in_eci(anchor, 4800.0)
	var expected := Basis(Vector3(0, 1, 0), deg_to_rad(-246.4))
	_assert_basis_near(after_hour, expected, 1e-5, "one hour orbit-rate bias")


func test_y_z_x_rotation_product_reproduces_ibm_gemini_body_rate_equations() -> void:
	var pitch := deg_to_rad(27.0)
	var yaw := deg_to_rad(-18.0)
	var roll := deg_to_rad(41.0)
	var pitch_rate := 0.17
	var yaw_rate := -0.11
	var roll_rate := 0.23
	var analytic := GeminiPlatformKinematics.body_rates_from_reported_gimbal_rates(
		pitch, yaw, roll, pitch_rate, yaw_rate, roll_rate)
	var numeric := _finite_difference_body_rate(
		pitch, yaw, roll, pitch_rate, yaw_rate, roll_rate, 0.001)
	_assert_v3_near(numeric, analytic, 2e-4, "E-18 body-rate Jacobian")


func test_body_rate_and_reported_gimbal_rate_jacobians_round_trip() -> void:
	var pitch := deg_to_rad(12.0)
	var yaw := deg_to_rad(23.0)
	var roll := deg_to_rad(-31.0)
	var source_rates := Vector3(0.13, -0.09, 0.21)
	var body_rates := GeminiPlatformKinematics.body_rates_from_reported_gimbal_rates(
		pitch, yaw, roll, source_rates.x, source_rates.y, source_rates.z)
	var recovered := GeminiPlatformKinematics.reported_gimbal_rates_from_body_rates(yaw, roll, body_rates)
	_assert_v3_near(recovered, source_rates, 1e-6, "inverse Jacobian")


func test_reference_frame_composition_is_explicit() -> void:
	var reference := Basis(Vector3.BACK, deg_to_rad(37.0))
	var local := GeminiPlatformKinematics.body_basis_in_platform_deg(11.0, 22.0, 33.0)
	var actual := GeminiPlatformKinematics.body_basis_in_eci(reference, 11.0, 22.0, 33.0)
	_assert_v3_near(actual.x, (reference * local).x, 1e-6, "reference composition x")
	_assert_v3_near(actual.y, (reference * local).y, 1e-6, "reference composition y")
	_assert_v3_near(actual.z, (reference * local).z, 1e-6, "reference composition z")


func test_stationkeeping_convenience_composes_orbit_rate_reference_then_reported_triplet() -> void:
	var anchor := Basis(Vector3.BACK, deg_to_rad(21.0))
	var get_s := 1295.344
	var reference := GeminiPlatformKinematics.gemini4_orbit_rate_reference_basis_in_eci(anchor, get_s)
	var expected := reference * GeminiPlatformKinematics.body_basis_in_platform_deg(255.852, 18.684, 151.236)
	var actual := GeminiPlatformKinematics.gemini4_stationkeeping_body_basis_in_eci(
		anchor, get_s, 255.852, 18.684, 151.236)
	_assert_basis_near(actual, expected, 1e-6, "first post-alignment Table 4-IV attitude")
