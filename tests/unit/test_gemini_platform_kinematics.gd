extends GutTest


func _assert_v3_near(actual: Vector3, expected: Vector3, tolerance: float, label: String) -> void:
	assert_almost_eq(actual.x, expected.x, tolerance, label + " x")
	assert_almost_eq(actual.y, expected.y, tolerance, label + " y")
	assert_almost_eq(actual.z, expected.z, tolerance, label + " z")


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
	# +pitch is nose-up: body +X rotates toward body -Z about +Y.
	var pitch := GeminiPlatformKinematics.body_basis_in_platform_deg(90.0, 0.0, 0.0)
	_assert_v3_near(pitch.x, Vector3(0, 0, -1), 1e-5, "+pitch nose direction")
	# +yaw is nose-right: body +X rotates toward body +Y about +Z.
	var yaw := GeminiPlatformKinematics.body_basis_in_platform_deg(0.0, 90.0, 0.0)
	_assert_v3_near(yaw.x, Vector3(0, 1, 0), 1e-5, "+yaw nose direction")
	# +roll is right roll: body +Y rotates toward body +Z about +X.
	var roll := GeminiPlatformKinematics.body_basis_in_platform_deg(0.0, 0.0, 90.0)
	_assert_v3_near(roll.y, Vector3(0, 0, 1), 1e-5, "+roll starboard axis")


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
	var source_rates := Vector3(0.13, -0.09, 0.21) # pitch, yaw, outer roll rates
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
