## Diagnostic free-dynamics harness for the Gemini IV station-keeping attempt.
##
## This class consumes the source-replay program but never writes spacecraft
## attitude. It commands only the historical translation-thruster windows and
## propagates a separate, passive GLV stage-II Orbit. Source relative-motion
## observations are comparison checkpoints, never state-reset or fit targets.
class_name Gemini4StationkeepingFreeDynamics
extends RefCounted

const CHECKPOINT_PATH := "res://reference/gemini4_stationkeeping_relative_motion_checkpoints.json"
const NMI_TO_M := 1852.0
const FT_TO_M := 0.3048

var program: Gemini4StationkeepingProgram
var source: Dictionary = {}
var target: Orbit = Orbit.new()
var dynamics: Dynamics
var burn_windows: Array[Dictionary] = []
var unresolved_windows: Array[Dictionary] = []
var runtime_ids: Array = []
var tca9_policy := Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED
## Rows whose physical effect is already embedded in an explicitly selected
## initial-state reconstruction. Empty for the original diagnostics. This is
## never populated implicitly: the initializer that embeds a source burn must
## identify the row so it cannot be applied twice.
var preapplied_burn_rows: Array[String] = []
## Optional upstream attitude controller. It must tick earlier in SYSTEMS and
## expose command_duty(id). The harness only overrides overlapping historical
## jets, taking max(translation duty, attitude-control duty); ACE commands on
## non-overlapping jets remain untouched on the legacy thruster bus.
var attitude_command_source: Object = null
var bound := false


static func load_default() -> Gemini4StationkeepingFreeDynamics:
	var h := Gemini4StationkeepingFreeDynamics.new()
	h.program = Gemini4StationkeepingProgram.load_default()
	h.source = h._load_json(CHECKPOINT_PATH)
	return h


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var parsed = JSON.parse_string(f.get_as_text())
	assert(parsed is Dictionary, "bad json " + path)
	return parsed


## Build a passive stage-II state in the same direct-orbit-start orientation
## used by the current Gemini IV mission fixture. Stage-II perigee/apogee are
## sourced; the shared RAAN/argp/nu are explicitly inherited from the mission's
## estimated direct-start frame and are therefore not a historical relative
## state solution.
func initialize_target_from_direct_start(mission: Mission) -> Dictionary:
	var ins: Dictionary = mission.data["insertion"]
	var s2: Dictionary = source["orbit_context"]["stage_ii_insertion"]
	target = Orbit.new()
	target.use_j2 = true
	target.set_from_apsides(
		float(s2["perigee_nmi"]) * NMI_TO_M,
		float(s2["apogee_nmi"]) * NMI_TO_M,
		deg_to_rad(float(ins["inclination_deg"])),
		deg_to_rad(float(ins["raan_deg"])),
		deg_to_rad(float(ins["argp_deg"])),
		deg_to_rad(float(ins["true_anomaly_deg"])))
	return {
		"stage_ii_apsides": "reported",
		"orientation": "inherited_from_estimated_mission_direct_orbit_start",
		"historical_relative_state_fit": false,
	}


## Resolve each Table 4-IV component into a physical runtime burn window.
## Post-01:13:37 TCA-9 behavior is never implicit: callers must choose one of
## Gemini4StationkeepingProgram's explicit policies. A row may be omitted only
## when an explicit initial-state reconstruction has already embedded its
## physical effect and named it in preapplied_burn_rows.
func build_burn_windows(policy: String = Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED) -> void:
	tca9_policy = policy
	burn_windows.clear()
	unresolved_windows.clear()
	runtime_ids.clear()
	for event in program.events:
		var row_id := String(event["row_id"])
		if preapplied_burn_rows.has(row_id):
			continue
		for component in event["components"]:
			var firing := program.runtime_ids_for_component(event, component, policy)
			var window := {
				"row_id": event["row_id"],
				"label": component["label"],
				"start_get_s": float(event["get_s"]),
				"end_get_s": float(event["get_s"]) + float(component["burn_s"]),
				"tcas": Array(component["tcas"]).duplicate(),
				"runtime_ids": Array(firing["runtime_ids"]).duplicate(),
				"resolved": bool(firing["resolved"]),
				"resolution_reason": firing["reason"],
			}
			if not bool(firing["resolved"]):
				unresolved_windows.append(window)
				continue
			burn_windows.append(window)
			for id in window["runtime_ids"]:
				var sid := String(id)
				if not runtime_ids.has(sid):
					runtime_ids.append(sid)
	burn_windows.sort_custom(func(a: Dictionary, b: Dictionary): return float(a["start_get_s"]) < float(b["start_get_s"]))


## Register the harness after Dynamics has entered the scene tree. Commands run
## in SYSTEMS before Dynamics; the target propagator runs in DYNAMICS after the
## spacecraft propagator. The harness does not register any attitude writer.
##
## If command_source is supplied it must already be registered in SYSTEMS. This
## is the command-mixing seam for live ACE rate-command control: ACE computes
## and publishes first; the harness then restores each source translation burn
## and takes the greater valve-open duty on any physical jet used by both.
func bind(dyn: Dynamics, policy: String = Gemini4StationkeepingProgram.TCA9_ASSUME_FAILED,
		command_source: Object = null) -> void:
	if bound:
		unbind()
	dynamics = dyn
	attitude_command_source = command_source
	if attitude_command_source != null:
		assert(attitude_command_source.has_method("command_duty"), "attitude command source must expose command_duty(id)")
	build_burn_windows(policy)
	assert(unresolved_windows.is_empty(), "free-dynamics run requires an explicit TCA-9 policy")
	assert(target.r.length() > 1.0, "initialize passive stage-II state before bind")
	for id in runtime_ids:
		Bus.set_value("prop.thruster.%s.cmd" % id, false)
		Bus.set_value("prop.thruster.%s.duty" % id, 0.0)
	SimClock.add_ticker(_tick_commands, SimClock.Stage.SYSTEMS)
	SimClock.add_ticker(_tick_target, SimClock.Stage.DYNAMICS)
	bound = true
	_publish_next_transition(SimClock.get_seconds)


func unbind() -> void:
	if not bound:
		return
	SimClock.remove_ticker(_tick_commands)
	SimClock.remove_ticker(_tick_target)
	for id in runtime_ids:
		Bus.set_value("prop.thruster.%s.cmd" % id, false)
		Bus.set_value("prop.thruster.%s.duty" % id, 0.0)
	Bus.set_value("seq.next_event_get_s", -1.0)
	attitude_command_source = null
	bound = false


## SimClock advances GET before invoking tickers. The dynamics step therefore
## spans [GET-dt, GET]. Compute exact overlap with each source burn window and
## publish fractional duty for millisecond table times that fall inside a
## 20-ms physics step.
func _tick_commands(dt: float) -> void:
	var interval_end := SimClock.get_seconds
	var interval_start := interval_end - dt
	var duty_by_id := {}
	for id in runtime_ids:
		duty_by_id[id] = 0.0
	for window in burn_windows:
		var overlap := minf(interval_end, float(window["end_get_s"])) - maxf(interval_start, float(window["start_get_s"]))
		if overlap <= 0.0:
			continue
		var fraction := clampf(overlap / dt, 0.0, 1.0)
		for id in window["runtime_ids"]:
			duty_by_id[id] = minf(1.0, float(duty_by_id[id]) + fraction)
	for id in runtime_ids:
		var duty := float(duty_by_id[id])
		if attitude_command_source != null:
			duty = maxf(duty, clampf(float(attitude_command_source.call("command_duty", String(id))), 0.0, 1.0))
		Bus.set_value("prop.thruster.%s.cmd" % id, duty > 0.0)
		Bus.set_value("prop.thruster.%s.duty" % id, duty)
	_publish_next_transition(interval_end)


func _tick_target(dt: float) -> void:
	target.step(dt)


## SimClock may take 1-s coast steps at high time acceleration. Publish the next
## burn edge so its existing event-boundary policy cannot step across a source
## start/stop time.
func _publish_next_transition(now_get_s: float) -> void:
	var next_get := INF
	for window in burn_windows:
		var start := float(window["start_get_s"])
		var finish := float(window["end_get_s"])
		if start > now_get_s + 1e-9:
			next_get = minf(next_get, start)
		if finish > now_get_s + 1e-9:
			next_get = minf(next_get, finish)
	Bus.set_value("seq.next_event_get_s", next_get if is_finite(next_get) else -1.0)


## Invariant relative-motion observables. Range-rate is positive when the
## spacecraft-target separation magnitude is increasing.
func relative_metrics() -> Dictionary:
	assert(dynamics != null)
	var dr := dynamics.orbit.r.sub(target.r)
	var dv := dynamics.orbit.v.sub(target.v)
	var range_m := dr.length()
	var range_rate_mps := dr.dot(dv) / range_m if range_m > 1e-9 else 0.0
	var relative_speed_mps := dv.length()
	var normal_sq := maxf(relative_speed_mps * relative_speed_mps - range_rate_mps * range_rate_mps, 0.0)
	return {
		"range_m": range_m,
		"range_rate_mps": range_rate_mps,
		"normal_speed_mps": sqrt(normal_sq),
		"relative_speed_mps": relative_speed_mps,
	}


func sample() -> Dictionary:
	var out := relative_metrics()
	out["get_s"] = SimClock.get_seconds
	out["body_rate_deg_s"] = [
		rad_to_deg(dynamics.attitude.omega.x),
		rad_to_deg(dynamics.attitude.omega.y),
		rad_to_deg(dynamics.attitude.omega.z),
	]
	out["oams_propellant_kg"] = float(dynamics.propellant["OAMS"])
	out["attitude_q"] = [
		dynamics.attitude.q.x,
		dynamics.attitude.q.y,
		dynamics.attitude.q.z,
		dynamics.attitude.q.w,
	]
	return out


func source_checkpoint(id: String) -> Dictionary:
	for row in source["checkpoints"]:
		if String(row["id"]) == id:
			return row
	return {}


func residuals(sample_row: Dictionary, source_row: Dictionary) -> Dictionary:
	var out := {}
	if source_row.has("range_ft"):
		var observed_m := float(source_row["range_ft"]) * FT_TO_M
		out["range_observed_m"] = observed_m
		out["range_residual_m"] = float(sample_row["range_m"]) - observed_m
	elif source_row.has("range_nmi"):
		var observed_m := float(source_row["range_nmi"]) * NMI_TO_M
		out["range_observed_m"] = observed_m
		out["range_residual_m"] = float(sample_row["range_m"]) - observed_m
	if source_row.has("range_rate_ft_s"):
		var observed_mps := float(source_row["range_rate_ft_s"]) * FT_TO_M
		out["range_rate_observed_mps"] = observed_mps
		out["range_rate_residual_mps"] = float(sample_row["range_rate_mps"]) - observed_mps
	if source_row.has("normal_speed_ft_s"):
		var observed_mps := float(source_row["normal_speed_ft_s"]) * FT_TO_M
		out["normal_speed_observed_mps"] = observed_mps
		out["normal_speed_residual_mps"] = float(sample_row["normal_speed_mps"]) - observed_mps
	return out
