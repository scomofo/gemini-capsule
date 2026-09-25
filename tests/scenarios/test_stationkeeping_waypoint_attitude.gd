## Gemini IV station-keeping, third free-dynamics diagnostic: the ACE flies
## the Table 4-IV attitudes as WAYPOINTS through the PR #40 command mixer.
##
## docs/SC4_STATIONKEEPING_DYNAMICS_DIAGNOSTIC.md found that centred RATE CMD
## bounds the body rates but leaves the relative-motion residual unchanged,
## because the flown mode was crew-commanded rate control steering to
## deliberate attitudes, not a hold at the separation orientation. Here the
## reported gimbal rows (and the BEF prose rows) become the platform-hold
## target the ACE has to fly to with the real OAMS jets; the attitude truth
## is never written after the one explicit initial snapshot. Residuals are
## recorded, not asserted; the only assertions are controller integrity.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")
const MISSION_PATH := "res://assets/data/missions/gemini_4/mission.json"
const NMI := Gemini4StationkeepingFreeDynamics.NMI_TO_M
const FT := Gemini4StationkeepingFreeDynamics.FT_TO_M

var dyn: Dynamics
var harness: Gemini4StationkeepingFreeDynamics
var anchor := Basis.IDENTITY
var anchor_set := false
var waypoint_index := 0
var attitude_error_log: Array[Dictionary] = []


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true


## Body-in-ECI target for the next Table 4-IV row, or empty when the row's
## evidence cannot give one (the ORB-RATE reference is only defined after the
## first alignment; before it the BEF prose rows use the instantaneous LVLH).
func _waypoint_basis(event: Dictionary) -> Dictionary:
	var kind := String(event["attitude"]["kind"])
	if kind == "reported_gimbals" and not anchor_set:
		return {}
	return harness.program.body_basis_for_event(event, anchor, dyn.lvlh_body_basis(), false)


## PLATFORM target for the ACE: the waypoint body attitude relative to the
## LVLH-aligned body, refreshed every second so the LVLH rotation and the
## ORB-RATE drift are followed.
func _publish_platform_target(body_in_eci: Basis) -> void:
	var q_ref := dyn.lvlh_body_basis().orthonormalized().get_rotation_quaternion()
	var q_tgt := body_in_eci.orthonormalized().get_rotation_quaternion()
	Bus.set_value("guid.platform.target", (q_ref.inverse() * q_tgt).normalized())


func _attitude_error_deg(body_in_eci: Basis) -> float:
	var q_tgt := body_in_eci.orthonormalized().get_rotation_quaternion()
	var err := (dyn.attitude.q.inverse() * q_tgt).normalized()
	var ang := rad_to_deg(err.get_angle())
	return ang if ang <= 180.0 else 360.0 - ang


func _next_waypoint_event() -> Dictionary:
	var events: Array[Dictionary] = harness.program.events
	while waypoint_index < events.size() and float(events[waypoint_index]["get_s"]) < SimClock.get_seconds - 1e-6:
		waypoint_index += 1
	return events[waypoint_index] if waypoint_index < events.size() else {}


## Advance to [param get_s] in 1 s chunks, steering to the next row's attitude.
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
				var lead := float(event["get_s"]) - SimClock.get_seconds
				if lead >= 0.0 and lead < 1.0 and (attitude_error_log.is_empty() or attitude_error_log[-1]["row_id"] != event["row_id"]):
					# Within the last second before this row's burn starts.
					attitude_error_log.append({"row_id": event["row_id"], "error_deg": _attitude_error_deg(wp["basis"])})
		SimClock.advance(minf(1.0, get_s - SimClock.get_seconds))


func test_waypoint_rate_command_flies_source_attitudes_through_the_mixer() -> void:
	dyn = Dynamics.new()
	add_child_autofree(dyn)
	var mission := Mission.load_file(MISSION_PATH)
	mission.start_in_orbit(dyn)
	harness = Gemini4StationkeepingFreeDynamics.load_default()
	harness.initialize_target_from_direct_start(mission)
	var first_event: Dictionary = harness.program.events[0]
	var first_get := float(first_event["get_s"])
	var pre := first_get - SimClock.get_seconds
	dyn.orbit.propagate(pre, 0.25)
	harness.target.propagate(pre, 0.25)
	SimClock.get_seconds = first_get
	Bus.set_value("time.get_s", first_get)
	var lvlh := dyn.lvlh_body_basis()
	var initial := harness.program.body_basis_for_event(first_event, lvlh, lvlh, true)
	dyn.attitude.align_to(initial["basis"])
	dyn.attitude.omega = Vector3.ZERO
	# The ACE registers before the harness so its duty is the upstream source
	# the mixer takes max() with; PLATFORM is the attitude-hold loop over the
	# rate loop, the stand-in for the crew steering in RATE CMD to the attitude
	# the report records at each burn.
	var ace := ACE.new()
	add_child_autofree(ace)
	Bus.set_value("elec.load.ace.powered", true)
	Bus.set_value("elec.load.platform.powered", true) # isolated powered-reference fixture
	Bus.set_value("ctl.ace.mode", ACE.Mode.PLATFORM)
	Bus.set_value("ctl.ctlpwr.oams", 1)
	harness.bind(dyn, Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED, ace)
	SimClock.rate = 10.0
	var oams0: float = dyn.propellant["OAMS"]
	var samples: Array[Dictionary] = []
	for checkpoint in harness.source["checkpoints"]:
		_advance_steering(float(checkpoint["get_s"]))
		var sample := harness.sample()
		var residual := harness.residuals(sample, checkpoint)
		samples.append({"source": checkpoint, "sim": sample, "residual": residual})
		gut.p("WAYPOINT | " + _line(checkpoint, sample, residual))
	harness.unbind()
	# Attitude tracking at the burns: how far the ACE was from the reported
	# gimbal attitude when each Table 4-IV burn started.
	var worst := 0.0
	var sum := 0.0
	for e in attitude_error_log:
		worst = maxf(worst, float(e["error_deg"]))
		sum += float(e["error_deg"])
	gut.p("waypoint tracking: %d burn starts logged, mean attitude error %.1f deg, worst %.1f deg, OAMS used %.2f kg" % [
		attitude_error_log.size(), sum / maxf(1.0, attitude_error_log.size()), worst, oams0 - dyn.propellant["OAMS"]])
	assert_eq(samples.size(), 5)
	assert_false(dyn.driven, "attitude truth is never written after the initial snapshot")
	assert_true(bool(Bus.get_value("ace.active", false)))
	# The 1 s steering cadence samples one row per chunk, so clustered rows
	# (several burns within a second) log once; the sampled starts are what
	# matter for controller integrity, not the count.
	assert_gt(attitude_error_log.size(), 15, "burn starts sampled while steering to a resolved waypoint")
	assert_lt(sum / maxf(1.0, attitude_error_log.size()), 5.0, "controller integrity: the ACE reaches the reported attitude before the burn")
	for s in samples:
		var rate: Array = s["sim"]["body_rate_deg_s"]
		assert_lt(Vector3(float(rate[0]), float(rate[1]), float(rate[2])).length(), 6.0,
			"controller integrity: body rate bounded at " + String(s["source"]["id"]))
	# No historical residual thresholds: the fixture's validation_policy
	# records residuals for diagnosis (docs/SC4_STATIONKEEPING_DYNAMICS_DIAGNOSTIC.md).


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
	if residual.has("normal_speed_residual_mps"):
		fields.append("Δnormal %+.2f ft/s" % (float(residual["normal_speed_residual_mps"]) / FT))
	return " | ".join(fields)
