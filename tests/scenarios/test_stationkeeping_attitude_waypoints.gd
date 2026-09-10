## Controlled Gemini IV station-keeping attitude-waypoint experiment.
##
## Unlike the source replay, source attitudes are never written into Dynamics.
## A derived time-to-go guidance law converts the next source attitude into a
## crew-equivalent RATE CMD request, the real ACE generates attitude jets, and
## the PR #40 mixer preserves the historical translation firings alongside it.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")
const WAYPOINT_GUIDANCE := preload("res://src/mission/gemini4_stationkeeping_attitude_waypoint_guidance.gd")
const MISSION_PATH := "res://assets/data/missions/gemini_4/mission.json"


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true


func test_source_attitude_waypoints_fly_through_rate_cmd_without_truth_resets() -> void:
	var setup := _start_free_run()
	var dyn: Dynamics = setup["dyn"]
	var harness: Gemini4StationkeepingFreeDynamics = setup["harness"]

	var ace := ACE.new()
	add_child_autofree(ace)
	Bus.set_value("elec.load.ace.powered", true)
	Bus.set_value("ctl.ace.mode", ACE.Mode.RATE_CMD)
	Bus.set_value("ctl.ace.source", 0)

	var guidance = WAYPOINT_GUIDANCE.load_default()
	guidance.bind(dyn, ace.max_rate_deg_s)
	# POWER_GUIDANCE computes crew-equivalent stick requests, ACE runs next in
	# SYSTEMS, then the historical translation mixer overlays source burn duty.
	harness.bind(dyn, Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED, ace)

	# RATE CMD needs the normal 20-ms cadence. As in PR #40, a clock rate below
	# the coarse-coast threshold keeps every programmatic advance at FIXED_DT.
	SimClock.rate = 10.0
	var samples: Array[Dictionary] = []
	var tca16_authority: Dictionary = {}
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
		gut.p("WAYPOINT RATE-CMD | " + _diagnostic_line(checkpoint, sample, residual))

		# GT4-SK-RM-002 is 0.087 s after GT4-SK-008 starts its 3.45 s Up
		# translation. Under the current runtime geometry, Up is single TCA 16.
		# Capture the instantaneous torque budget to explain the row-009 attitude
		# miss without silently treating estimated geometry as flight truth.
		if i == 1:
			var t16: Dictionary = dyn.table.thrusters["oams_16"]
			var translation_pitch_nm := dyn.table.torque("oams_16", dyn.cg).y
			var opposing_pitch_nm := dyn.table.group_torque("pitch-", "OAMS", dyn.cg).y
			tca16_authority = {
				"translation_pitch_nm": translation_pitch_nm,
				"opposing_pitch_nm": opposing_pitch_nm,
				"ratio": absf(translation_pitch_nm) / maxf(absf(opposing_pitch_nm), 1e-9),
				"geometry_status": String(t16["status"]),
				"cg_x_m": dyn.cg.x,
			}
			gut.p("TCA16 MODEL AUTHORITY | status %s | cg_x %.3f m | TCA16 pitch %+.1f N m | full opposing pitch pair %+.1f N m | ratio %.3f" % [
				tca16_authority["geometry_status"],
				tca16_authority["cg_x_m"],
				translation_pitch_nm,
				opposing_pitch_nm,
				tca16_authority["ratio"],
			])

	assert_eq(samples.size(), 3)
	assert_true(guidance.alignment_anchor_set, "00:20:00 platform/LVLH alignment anchor captured from free dynamics")
	assert_gt(guidance.waypoint_error_deg_by_row.size(), 10, "source attitudes through GT4-SK-011 were reached as diagnostics")
	assert_false(dyn.driven, "waypoint guidance never switches Dynamics into scripted truth mode")
	assert_true(bool(Bus.get_value("ace.active", false)))

	var errors: Array[String] = []
	for event in guidance.program.events:
		var row_id := String(event["row_id"])
		if not guidance.waypoint_error_deg_by_row.has(row_id):
			continue
		errors.append("%s=%.2f deg" % [row_id, float(guidance.waypoint_error_deg_by_row[row_id])])
	gut.p("WAYPOINT PRE-BURN ERRORS | " + " | ".join(errors))
	gut.p("WAYPOINT MAX PRE-BURN ERROR | %.2f deg" % guidance.max_recorded_waypoint_error_deg())

	# This is a current-model debt guard, not a flight requirement. It prevents
	# a later interpretation from blaming the source waypoint while TCA16 still
	# has estimated geometry and exceeds the modeled opposing pitch authority.
	assert_eq(String(tca16_authority["geometry_status"]), "estimated")
	assert_gt(float(tca16_authority["ratio"]), 1.0,
		"current estimated TCA16 moment exceeds modeled RATE-CMD pitch correction authority")

	# Controller-integrity bound only, not a historical fit threshold. The ACE
	# full-scale vector is about 20.6 deg/s if all axes saturate simultaneously.
	var last_rate: Array = samples[2]["sim"]["body_rate_deg_s"]
	assert_lt(Vector3(float(last_rate[0]), float(last_rate[1]), float(last_rate[2])).length(), 25.0,
		"live waypoint flight remains inside modeled RATE CMD authority")

	# With the attitude trajectory restored, the pre-TCA16 radial residual is
	# nearly stationary rather than exploding. Keep it diagnostic: no historical
	# fit tolerance is introduced by this comparison.
	var rr1 := float(samples[0]["residual"]["range_rate_residual_mps"]) / Gemini4StationkeepingFreeDynamics.FT_TO_M
	var rr2 := float(samples[1]["residual"]["range_rate_residual_mps"]) / Gemini4StationkeepingFreeDynamics.FT_TO_M
	gut.p("PRE-TCA16 RESIDUAL STABILITY | %.2f -> %.2f ft/s (delta %+.2f)" % [rr1, rr2, rr2 - rr1])

	guidance.unbind()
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

	var first_event: Dictionary = harness.program.events[0]
	var first_get := float(first_event["get_s"])
	var pre_event_coast := first_get - SimClock.get_seconds
	assert_gt(pre_event_coast, 0.0)
	dyn.orbit.propagate(pre_event_coast, 0.25)
	harness.target.propagate(pre_event_coast, 0.25)
	SimClock.get_seconds = first_get
	Bus.set_value("time.get_s", first_get)

	# Same single allowed initial approximation as PRs #38/#40. After this point
	# neither the guidance object nor the translation harness writes q or omega.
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
