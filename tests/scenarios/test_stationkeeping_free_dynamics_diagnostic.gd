## First independent-dynamics station-keeping diagnostic.
##
## The spacecraft attitude is initialized once at the first historical event.
## After that, this test never imposes Table 4-IV attitudes: Dynamics integrates
## the torque response continuously while the harness commands translation
## burns and independently propagates a passive stage-II target.
extends GutTest

const MISSION_PATH := "res://assets/data/missions/gemini_4/mission.json"


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true


func test_translation_only_free_run_records_source_residuals_without_fitting() -> void:
	var dyn := Dynamics.new()
	add_child_autofree(dyn)
	var mission := Mission.load_file(MISSION_PATH)
	mission.start_in_orbit(dyn)

	var harness := Gemini4StationkeepingFreeDynamics.load_default()
	var target_assumption := harness.initialize_target_from_direct_start(mission)
	assert_false(bool(target_assumption["historical_relative_state_fit"]))
	assert_false(bool(harness.source["validation_policy"]["fit_target"]))
	assert_false(bool(harness.source["validation_policy"]["acceptance_thresholds_defined"]))

	# Move both independent orbital states to the first source event without
	# applying a maneuver. This is deliberately a provisional direct-start
	# initialization, not a claim that the exact separation state is known.
	var first_event: Dictionary = harness.program.events[0]
	var first_get := float(first_event["get_s"])
	var pre_event_coast := first_get - SimClock.get_seconds
	assert_gt(pre_event_coast, 0.0)
	dyn.orbit.propagate(pre_event_coast, 0.25)
	harness.target.propagate(pre_event_coast, 0.25)
	SimClock.get_seconds = first_get
	Bus.set_value("time.get_s", first_get)

	# One source-backed/explicitly approximate initial attitude is allowed. No
	# subsequent event is permitted to reset q or omega in this diagnostic.
	var lvlh := dyn.lvlh_body_basis()
	var initial := harness.program.body_basis_for_event(first_event, lvlh, lvlh, true)
	assert_true(bool(initial["resolved"]))
	assert_eq(initial["provenance"], "explicit_approximation_from_nearby_source_event_snapshot")
	dyn.attitude.align_to(initial["basis"])
	dyn.attitude.omega = Vector3.ZERO
	assert_false(dyn.driven)

	harness.bind(dyn, Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED)
	assert_eq(harness.burn_windows.size(), 74)
	assert_true(harness.unresolved_windows.is_empty())

	# High clock rate enables the existing 1-s coast policy. The harness
	# publishes every burn edge to seq.next_event_get_s, so coasting cannot jump
	# over a source maneuver; thrusting remains at the fixed 20-ms dynamics step.
	SimClock.rate = 1000.0
	var samples: Array[Dictionary] = []
	for checkpoint in harness.source["checkpoints"]:
		var requested_get := float(checkpoint["get_s"])
		var remaining := requested_get - SimClock.get_seconds
		if remaining > 0.0:
			SimClock.advance(remaining)
		var sample := harness.sample()
		var residual := harness.residuals(sample, checkpoint)
		samples.append({"source": checkpoint, "sim": sample, "residual": residual})
		assert_lt(absf(float(sample["get_s"]) - requested_get), SimClock.FIXED_DT + 1e-6, String(checkpoint["id"]) + " sample time")
		assert_gt(float(sample["range_m"]), 0.0, String(checkpoint["id"]) + " finite nonzero range")
		assert_lt(float(sample["range_m"]), 1.0e8, String(checkpoint["id"]) + " bounded range")
		assert_lt(absf(float(sample["range_rate_mps"])), 1.0e4, String(checkpoint["id"]) + " bounded range rate")
		assert_lt(float(sample["normal_speed_mps"]), 1.0e4, String(checkpoint["id"]) + " bounded normal speed")
		gut.p(_diagnostic_line(checkpoint, sample, residual))

	assert_eq(samples.size(), 5)
	assert_false(dyn.driven, "free run never enters scripted Dynamics mode")
	assert_gt(dyn.attitude.omega.length(), 1e-6, "translation-thruster disturbance torque evolves body rate instead of re-imposing source attitude")
	harness.unbind()


func _diagnostic_line(source_row: Dictionary, sample: Dictionary, residual: Dictionary) -> String:
	var fields := [
		"%s GET %.2f" % [source_row["id"], sample["get_s"]],
		"range %.3f nmi" % (float(sample["range_m"]) / Gemini4StationkeepingFreeDynamics.NMI_TO_M),
		"range-rate %+.2f ft/s" % (float(sample["range_rate_mps"]) / Gemini4StationkeepingFreeDynamics.FT_TO_M),
		"normal %.2f ft/s" % (float(sample["normal_speed_mps"]) / Gemini4StationkeepingFreeDynamics.FT_TO_M),
		"rate [%.2f %.2f %.2f] deg/s" % sample["body_rate_deg_s"],
		"OAMS %.2f kg" % sample["oams_propellant_kg"],
	]
	if residual.has("range_residual_m"):
		fields.append("Δrange %+.0f ft" % (float(residual["range_residual_m"]) / Gemini4StationkeepingFreeDynamics.FT_TO_M))
	if residual.has("range_rate_residual_mps"):
		fields.append("Δrange-rate %+.2f ft/s" % (float(residual["range_rate_residual_mps"]) / Gemini4StationkeepingFreeDynamics.FT_TO_M))
	if residual.has("normal_speed_residual_mps"):
		fields.append("Δnormal %+.2f ft/s" % (float(residual["normal_speed_residual_mps"]) / Gemini4StationkeepingFreeDynamics.FT_TO_M))
	return " | ".join(fields)
