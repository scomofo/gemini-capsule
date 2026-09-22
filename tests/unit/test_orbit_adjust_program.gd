extends GutTest

const PROGRAM := preload("res://src/systems/orbit_adjust_program.gd")
const REFERENCE := "res://reference/gemini_orbit_adjust_program.json"


func _solve(orbit: Orbit, hp: float = 162000.0, ha: float = 282000.0) -> Dictionary:
	return PROGRAM.solve([orbit.r.x, orbit.r.y, orbit.r.z], [orbit.v.x, orbit.v.y, orbit.v.z], hp, ha)


func test_independently_calculated_apsis_cases() -> void:
	var ref: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REFERENCE))
	assert_eq(PROGRAM.POST_SECO_DELAY_S, float(ref.post_seco_delay_s))
	assert_eq(PROGRAM.SAMPLE_PERIOD_S, float(ref.sample_period_s))
	for case: Dictionary in ref.cases:
		var answer := PROGRAM.solve(case.r_eci_m, case.v_eci_mps, 162000.0, 282000.0)
		assert_eq(answer.status, "VALID", case.id)
		for key in PROGRAM.RESULT_FIELDS:
			assert_almost_eq(float(answer[key]), float(case.expected[key]), 1e-6, case.id + ": " + key)


func test_solution_is_independent_of_orbital_phase_and_axis_orientation() -> void:
	var orbit := Orbit.new()
	for nu in [0.0, 0.7, 1.8, PI, 4.3, 5.8]:
		orbit.set_from_apsides(181000.0, 260000.0, 0.0, 0.0, 0.0, nu)
		var reference := _solve(orbit)
		# An exact orthogonal axis permutation avoids a float32 Basis oracle.
		orbit.r = Vec3d.new(-orbit.r.z, orbit.r.x, -orbit.r.y)
		orbit.v = Vec3d.new(-orbit.v.z, orbit.v.x, -orbit.v.y)
		var rotated := _solve(orbit)
		assert_eq(rotated.status, "VALID")
		assert_almost_eq(float(rotated.dv_perigee_mps), 6.42611751459789, 1e-6)
		assert_almost_eq(float(rotated.dv_apogee_mps), -5.638519747047071, 1e-6)
		for key in PROGRAM.RESULT_FIELDS:
			assert_almost_eq(float(rotated[key]), float(reference[key]), 1e-7, key)


func test_at_perigee_five_mps_shortfall_requires_five_mps_burn() -> void:
	var answer := PROGRAM.solve([6540137.0, 0.0, 0.0], [0.0, 7837.247982365738, 0.0], 162000.0, 282000.0)
	assert_eq(answer.status, "VALID")
	assert_almost_eq(float(answer.dv_perigee_mps), 5.0, 1e-8)
	assert_almost_eq(float(answer.dv_apogee_mps), 0.0, 1e-8, "perigee already matches")


func test_independent_kepler_propagation_reaches_target_after_each_burn() -> void:
	# Verify consequences with the existing analytic Kepler propagator, not
	# by asking the program to certify its own computed apsides.
	for at_perigee in [true, false]:
		var orbit := Orbit.new()
		orbit.set_from_apsides(181000.0, 260000.0, 0.0, 0.0, 0.0, 0.0 if at_perigee else PI)
		var solution := _solve(orbit)
		var dv := float(solution.dv_perigee_mps if at_perigee else solution.dv_apogee_mps)
		orbit.v = orbit.v.add(orbit.v.normalized().mul(dv))
		var new_elements := orbit.elements()
		var half_period := PI * sqrt(pow(float(new_elements.a), 3.0) / Orbit.MU)
		var opposite := Orbit.kepler_propagate(new_elements, half_period)
		var state := Orbit.elements_to_state(opposite.a, opposite.e, opposite.i, opposite.raan, opposite.argp, opposite.nu)
		assert_almost_eq(state.r.length() - Orbit.RE, 282000.0 if at_perigee else 162000.0, 0.01)


func test_circular_target_and_tiny_eccentricity_are_stable() -> void:
	var orbit := Orbit.new()
	for offset in [0.0, 0.001]:
		orbit.set_from_apsides(200000.0, 200000.0 + offset, 0.0, 0.0, 0.0, 0.0)
		var answer := _solve(orbit, 200000.0, 200000.0 + offset)
		assert_eq(answer.status, "VALID")
		assert_almost_eq(float(answer.dv_perigee_mps), 0.0, 1e-8)
		assert_almost_eq(float(answer.dv_apogee_mps), 0.0, 1e-8)


func test_invalid_and_unsupported_inputs_never_produce_burns() -> void:
	var r := [6540137.0, 0.0, 0.0]
	var v := [0.0, 7842.247982365738, 0.0]
	for bad: Variant in [null, [0.0], [0.0, "bad", 1.0], [NAN, 0.0, 0.0], [INF, 0.0, 0.0]]:
		assert_eq(PROGRAM.solve(bad, v, 162000.0, 282000.0).status, "NAV_UNAVAILABLE")
		assert_eq(PROGRAM.solve(r, bad, 162000.0, 282000.0).status, "NAV_UNAVAILABLE")
	assert_eq(PROGRAM.solve(r, v, -1.0, 282000.0).status, "INVALID_TARGET")
	assert_eq(PROGRAM.solve(r, v, 400000.0, 282000.0).status, "INVALID_TARGET")
	assert_eq(PROGRAM.solve(r, [0.0, 12000.0, 0.0], 162000.0, 282000.0).status, "UNBOUND_ORBIT")
	assert_eq(PROGRAM.solve(r, [2000.0, 0.0, 0.0], 162000.0, 282000.0).status, "EARTH_INTERSECTION")
	assert_eq(PROGRAM.solve(r, [0.0, 1000.0, 0.0], 162000.0, 282000.0).status, "EARTH_INTERSECTION")
	assert_eq(PROGRAM.solve(r, v, 100000.0, 150000.0).status, "TARGET_OUT_OF_REACH")
	assert_eq(PROGRAM.solve(r, v, 300000.0, 400000.0).status, "TARGET_OUT_OF_REACH")
