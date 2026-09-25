## First independent-dynamics station-keeping diagnostics.
##
## The spacecraft attitude is initialized once at the first historical event.
## After that, these tests never impose Table 4-IV attitudes: Dynamics integrates
## the torque response continuously while the harness commands translation
## burns and independently propagates a passive stage-II target.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")
const MISSION_PATH := "res://assets/data/missions/gemini_4/mission.json"


class FakeCommandSource:
	extends RefCounted
	var duties := {}

	func command_duty(id: String) -> float:
		return float(duties.get(id, 0.0))


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true


func test_translation_only_free_run_records_source_residuals_without_fitting() -> void:
	var setup := _start_free_run()
	var dyn: Dynamics = setup["dyn"]
	var harness: Gemini4StationkeepingFreeDynamics = setup["harness"]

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
		_assert_diagnostic_sample(checkpoint, sample)
		gut.p(_diagnostic_line(checkpoint, sample, residual))

	assert_eq(samples.size(), 5)
	assert_false(dyn.driven, "free run never enters scripted Dynamics mode")
	assert_gt(dyn.attitude.omega.length(), 1e-6, "translation-thruster disturbance torque evolves body rate instead of re-imposing source attitude")
	harness.unbind()


func test_mixer_preserves_upstream_ace_duty_and_historical_translation() -> void:
	var harness := Gemini4StationkeepingFreeDynamics.load_default()
	harness.build_burn_windows(Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED)
	var upstream := FakeCommandSource.new()
	harness.attitude_command_source = upstream
	var window: Dictionary = harness.burn_windows[0]
	var id := String(window["runtime_ids"][0])
	upstream.duties[id] = 0.35

	# Outside a source burn, the upstream ACE contribution survives unchanged.
	SimClock.get_seconds = 100.0
	harness._tick_commands(SimClock.FIXED_DT)
	assert_true(bool(Bus.get_value("prop.thruster.%s.cmd" % id, false)))
	assert_almost_eq(float(Bus.get_value("prop.thruster.%s.duty" % id, 0.0)), 0.35, 1e-9)

	# Half of the physics step overlaps the source edge: historical 0.5 wins.
	SimClock.get_seconds = float(window["start_get_s"]) + 0.01
	harness._tick_commands(SimClock.FIXED_DT)
	assert_almost_eq(float(Bus.get_value("prop.thruster.%s.duty" % id, 0.0)), 0.5, 1e-6)

	# A full source step is never weakened by the attitude-control producer.
	SimClock.get_seconds = float(window["start_get_s"]) + SimClock.FIXED_DT
	harness._tick_commands(SimClock.FIXED_DT)
	assert_almost_eq(float(Bus.get_value("prop.thruster.%s.duty" % id, 0.0)), 1.0, 1e-9)


func test_centered_rate_command_is_mixed_with_translation_without_attitude_resets() -> void:
	var setup := _start_free_run()
	var dyn: Dynamics = setup["dyn"]
	var harness: Gemini4StationkeepingFreeDynamics = setup["harness"]

	# Mission Report §7.1.2.8.2 says rate command was the attitude-control mode
	# used throughout translation thrusting and that it provided excellent
	# damping/control. No crew stick history is available here, so this first
	# controlled comparison uses centered RATE CMD: rate damping only, not an
	# invented attitude-maneuver schedule between source burn snapshots.
	var ace := ACE.new()
	add_child_autofree(ace) # registers before harness, so its duty is upstream
	Bus.set_value("elec.load.ace.powered", true)
	Bus.set_value("ctl.ace.mode", ACE.Mode.RATE_CMD)
	Bus.set_value("ctl.ctlpwr.oams", 1)
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	Bus.set_value("ctl.hand_controller.yaw", 0.0)
	Bus.set_value("ctl.hand_controller.roll", 0.0)

	harness.bind(dyn, Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED, ace)
	assert_true(bool(Bus.get_value("elec.load.ace.powered", false)))

	# Keep this diagnostic at the normal 20-ms physics cadence so RATE CMD's
	# sub-step switch-off law is not polluted by 1-s coarse-coast steps. The
	# third checkpoint is already decisive: history has reversed the radial rate
	# to 2.4 ft/s closing there, while the translation-only baseline is 50.7 ft/s
	# away with tens of deg/s of body-rate error.
	SimClock.rate = 10.0
	var samples: Array[Dictionary] = []
	for i in range(3):
		var checkpoint: Dictionary = harness.source["checkpoints"][i]
		var requested_get := float(checkpoint["get_s"])
		var remaining := requested_get - SimClock.get_seconds
		if remaining > 0.0:
			SimClock.advance(remaining)
		var sample := harness.sample()
		var residual := harness.residuals(sample, checkpoint)
		samples.append({"source": checkpoint, "sim": sample, "residual": residual})
		_assert_diagnostic_sample(checkpoint, sample)
		gut.p("RATE-CMD | " + _diagnostic_line(checkpoint, sample, residual))

	assert_eq(samples.size(), 3)
	assert_true(bool(Bus.get_value("ace.active", false)))
	assert_false(dyn.driven, "controller changes rates through thruster physics, never by writing attitude truth")
	# This is a controller-integrity bound, not a historical residual threshold.
	# Centered RATE CMD should prevent the unbounded 25+ deg/s tumble seen in the
	# translation-only baseline by the third checkpoint.
	var last_rate: Array = samples[2]["sim"]["body_rate_deg_s"]
	assert_lt(Vector3(float(last_rate[0]), float(last_rate[1]), float(last_rate[2])).length(), 5.0,
		"live rate damping should keep body rates bounded without source attitude resets")
	harness.unbind()


func _start_free_run() -> Dictionary:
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
	# subsequent event is permitted to reset q or omega in either diagnostic.
	var lvlh := dyn.lvlh_body_basis()
	var initial := harness.program.body_basis_for_event(first_event, lvlh, lvlh, true)
	assert_true(bool(initial["resolved"]))
	assert_eq(initial["provenance"], "explicit_approximation_from_nearby_source_event_snapshot")
	dyn.attitude.align_to(initial["basis"])
	dyn.attitude.omega = Vector3.ZERO
	assert_false(dyn.driven)
	return {"dyn": dyn, "mission": mission, "harness": harness}


func _assert_diagnostic_sample(checkpoint: Dictionary, sample: Dictionary) -> void:
	var requested_get := float(checkpoint["get_s"])
	assert_lt(absf(float(sample["get_s"]) - requested_get), SimClock.FIXED_DT + 1e-6, String(checkpoint["id"]) + " sample time")
	assert_gt(float(sample["range_m"]), 0.0, String(checkpoint["id"]) + " finite nonzero range")
	assert_lt(float(sample["range_m"]), 1.0e8, String(checkpoint["id"]) + " bounded range")
	assert_lt(absf(float(sample["range_rate_mps"])), 1.0e4, String(checkpoint["id"]) + " bounded range rate")
	assert_lt(float(sample["normal_speed_mps"]), 1.0e4, String(checkpoint["id"]) + " bounded normal speed")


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
