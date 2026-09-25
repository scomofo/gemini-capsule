## Gemini IV station-keeping relative-state diagnostic after the source-backed
## attitude-waypoint result. The only changed variable is initialization:
## both vehicles start from one common insertion state at separation, receive
## the Mission Report's postflight separation impulses, and GT4-SK-001 is not
## replayed because its spacecraft impulse is already embedded.
##
## The stage-II magnitude is run at both source endpoints (2 and 3 ft/s). Later
## checkpoint residuals are observations only; neither endpoint is selected by
## fit quality.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")
const STATE := preload("res://src/mission/gemini4_separation_relative_state.gd")
const MISSION_PATH := "res://assets/data/missions/gemini_4/mission.json"
const NMI := Gemini4StationkeepingFreeDynamics.NMI_TO_M
const FT := Gemini4StationkeepingFreeDynamics.FT_TO_M

var dyn: Dynamics
var harness: Gemini4StationkeepingFreeDynamics
var anchor := Basis.IDENTITY
var anchor_set := false
var waypoint_index := 0


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true
	anchor = Basis.IDENTITY
	anchor_set = false
	waypoint_index = 0


func _waypoint_basis(event: Dictionary) -> Dictionary:
	var kind := String(event["attitude"]["kind"])
	if kind == "reported_gimbals" and not anchor_set:
		return {}
	return harness.program.body_basis_for_event(event, anchor, dyn.lvlh_body_basis(), false)


func _publish_platform_target(body_in_eci: Basis) -> void:
	var q_ref := dyn.lvlh_body_basis().orthonormalized().get_rotation_quaternion()
	var q_tgt := body_in_eci.orthonormalized().get_rotation_quaternion()
	Bus.set_value("guid.platform.target", (q_ref.inverse() * q_tgt).normalized())


func _next_waypoint_event() -> Dictionary:
	var events: Array[Dictionary] = harness.program.events
	while waypoint_index < events.size() and float(events[waypoint_index]["get_s"]) < SimClock.get_seconds - 1e-6:
		waypoint_index += 1
	return events[waypoint_index] if waypoint_index < events.size() else {}


func _advance_steering(get_s: float) -> void:
	while SimClock.get_seconds < get_s - 1e-6:
		if not anchor_set and SimClock.get_seconds >= GeminiPlatformKinematics.GEMINI_IV_FIRST_BEF_ALIGNMENT_END_GET_S:
			anchor = dyn.lvlh_body_basis()
			anchor_set = true
		var event := _next_waypoint_event()
		if not event.is_empty():
			var wp := _waypoint_basis(event)
			if not wp.is_empty() and bool(wp["resolved"]):
				_publish_platform_target(wp["basis"])
		SimClock.advance(minf(1.0, get_s - SimClock.get_seconds))


func _run_source_endpoint(stage_ii_delta_v_ft_s: float) -> Array[Dictionary]:
	dyn = Dynamics.new()
	add_child_autofree(dyn)
	var mission := Mission.load_file(MISSION_PATH)
	mission.start_in_orbit(dyn)
	harness = Gemini4StationkeepingFreeDynamics.load_default()
	var state = STATE.load_default()
	var initial := state.apply(dyn, harness, mission, stage_ii_delta_v_ft_s)
	gut.p("SEPARATION INIT %.1f ft/s stage-II | rel %.2f ft/s | SC orbit %.2f x %.2f nmi | S2 apogee %.2f nmi | embedded OAMS %.3f kg" % [
		stage_ii_delta_v_ft_s,
		float(initial["relative_speed_ft_s"]),
		float(initial["spacecraft_perigee_nmi"]),
		float(initial["spacecraft_apogee_nmi"]),
		float(initial["stage_ii_apogee_nmi"]),
		float(initial["embedded_oams_propellant_kg"]),
	])

	var ace := ACE.new()
	add_child_autofree(ace)
	Bus.set_value("elec.load.ace.powered", true)
	Bus.set_value("elec.load.platform.powered", true) # isolated powered-reference fixture
	Bus.set_value("ctl.ace.mode", ACE.Mode.PLATFORM)
	Bus.set_value("ctl.ctlpwr.oams", 1)
	harness.bind(dyn, Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED, ace)
	assert_eq(harness.burn_windows.size(), 73)
	SimClock.rate = 10.0

	var samples: Array[Dictionary] = []
	for i in range(2):
		var checkpoint: Dictionary = harness.source["checkpoints"][i]
		_advance_steering(float(checkpoint["get_s"]))
		var sample := harness.sample()
		var residual := harness.residuals(sample, checkpoint)
		samples.append({"source": checkpoint, "sim": sample, "residual": residual})
		gut.p("SEPARATION %.1f | %s" % [stage_ii_delta_v_ft_s, _line(checkpoint, sample, residual)])

	assert_eq(samples.size(), 2)
	assert_false(dyn.driven)
	for s in samples:
		var rate: Array = s["sim"]["body_rate_deg_s"]
		assert_lt(Vector3(float(rate[0]), float(rate[1]), float(rate[2])).length(), 6.0,
			"controller integrity at " + String(s["source"]["id"]))
	harness.unbind()
	return samples


func test_stage_ii_two_ft_s_source_endpoint_is_diagnostic_not_fit() -> void:
	_run_source_endpoint(2.0)


func test_stage_ii_three_ft_s_source_endpoint_is_diagnostic_not_fit() -> void:
	_run_source_endpoint(3.0)


func _line(source_row: Dictionary, sample: Dictionary, residual: Dictionary) -> String:
	var fields := [
		"%s GET %.2f" % [source_row["id"], sample["get_s"]],
		"range %.3f nmi" % (float(sample["range_m"]) / NMI),
		"range-rate %+.2f ft/s" % (float(sample["range_rate_mps"]) / FT),
		"normal %.2f ft/s" % (float(sample["normal_speed_mps"]) / FT),
		"rate [%.2f %.2f %.2f] deg/s" % sample["body_rate_deg_s"],
		"OAMS %.2f kg" % sample["oams_propellant_kg"],
	]
	if residual.has("range_residual_m"):
		fields.append("Δrange %+.0f ft" % (float(residual["range_residual_m"]) / FT))
	if residual.has("range_rate_residual_mps"):
		fields.append("Δrange-rate %+.2f ft/s" % (float(residual["range_rate_residual_mps"]) / FT))
	return " | ".join(fields)
