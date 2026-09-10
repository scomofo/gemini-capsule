extends GutTest

const STATE := preload("res://src/mission/gemini4_separation_relative_state.gd")
const MISSION_PATH := "res://assets/data/missions/gemini_4/mission.json"
const NMI := Gemini4StationkeepingFreeDynamics.NMI_TO_M


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true


func _make(stage_ii_delta_v_ft_s: float) -> Dictionary:
	var dyn := Dynamics.new()
	add_child_autofree(dyn)
	var mission := Mission.load_file(MISSION_PATH)
	mission.start_in_orbit(dyn)
	var harness := Gemini4StationkeepingFreeDynamics.load_default()
	var state = STATE.load_default()
	var meta := state.apply(dyn, harness, mission, stage_ii_delta_v_ft_s)
	return {"dyn": dyn, "mission": mission, "harness": harness, "state": state, "meta": meta}


func test_direct_start_spacecraft_orbit_is_already_the_reported_post_separation_orbit() -> void:
	var mission := Mission.load_file(MISSION_PATH)
	var state = STATE.load_default()
	var reported: Dictionary = state.source["source_facts"]["spacecraft_after_separation_burn"]
	var direct_apogee_nmi := float(mission.data["insertion"]["apogee_km"]) * 1000.0 / NMI
	var direct_perigee_nmi := float(mission.data["insertion"]["perigee_km"]) * 1000.0 / NMI
	gut.p("direct-start orbit %.2f x %.2f nmi; report post-separation %.2f x %.2f nmi" % [
		direct_perigee_nmi, direct_apogee_nmi,
		float(reported["perigee_nmi"]), float(reported["apogee_nmi"])])
	assert_almost_eq(direct_perigee_nmi, float(reported["perigee_nmi"]), 0.2)
	assert_almost_eq(direct_apogee_nmi, float(reported["apogee_nmi"]), 0.2)


func test_source_endpoint_impulses_build_reported_initial_relative_speed_without_checkpoint_fit() -> void:
	var low := _make(2.0)
	var high := _make(3.0)
	assert_almost_eq(float(low["meta"]["relative_range_m"]), 0.0, 1e-6)
	assert_almost_eq(float(low["meta"]["relative_speed_ft_s"]), 6.1, 0.01)
	assert_almost_eq(float(high["meta"]["relative_speed_ft_s"]), 7.1, 0.01)
	assert_false(bool(low["meta"]["historical_checkpoint_fit"]))
	assert_eq(low["meta"]["preapplied_burn_rows"], ["GT4-SK-001"])
	assert_eq(String(low["meta"]["stage_ii_direction"]), "collinear_opposite_spacecraft_separation_axis_derived_hypothesis")
	var reconstruction: Dictionary = low["state"].source["reconstruction_model"]
	assert_eq(reconstruction["spacecraft_impulse_time_model_status"], "derived_approximation")
	assert_true(str(reconstruction["spacecraft_impulse_time_note"]).contains("does not claim a time-resolved reconstruction"))

	# Cross-check only: the source-constrained 4.1 ft/s spacecraft increment from
	# the common stage-II insertion orbit should land near the separately reported
	# post-separation spacecraft apsides without using those apsides as a fit.
	var reported_apogee := float(low["state"].source["source_facts"]["spacecraft_after_separation_burn"]["apogee_nmi"])
	gut.p("reconstructed spacecraft apogee %.3f nmi; report %.3f nmi" % [float(low["meta"]["spacecraft_apogee_nmi"]), reported_apogee])
	assert_almost_eq(float(low["meta"]["spacecraft_apogee_nmi"]), reported_apogee, 0.6)


func test_embedded_separation_propellant_updates_mass_properties_immediately() -> void:
	var setup := _make(2.5)
	var dyn: Dynamics = setup["dyn"]
	var expected: Dictionary = dyn.mass_props.compute(dyn.config, dyn.propellant)
	assert_almost_eq(dyn.mass, float(expected["mass"]), 1e-9, "mass follows the embedded OAMS consumption before the next burn")
	assert_almost_eq(dyn.cg.distance_to(expected["cg"]), 0.0, 1e-9, "CG follows the embedded OAMS consumption")
	var expected_inertia: Vector3 = expected["inertia"]
	assert_almost_eq(dyn.attitude.inertia.distance_to(expected_inertia), 0.0, 1e-9, "inertia follows the embedded OAMS consumption")


func test_preapplied_separation_burn_cannot_be_commanded_twice() -> void:
	var setup := _make(2.5)
	var harness: Gemini4StationkeepingFreeDynamics = setup["harness"]
	harness.build_burn_windows(Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED)
	assert_eq(harness.burn_windows.size(), 73, "74 source components minus the embedded separation row")
	for window in harness.burn_windows:
		assert_ne(String(window["row_id"]), "GT4-SK-001")
	assert_gt(float(setup["meta"]["embedded_oams_propellant_kg"]), 1.0)
	assert_lt(float(setup["meta"]["embedded_oams_propellant_kg"]), 2.5)
