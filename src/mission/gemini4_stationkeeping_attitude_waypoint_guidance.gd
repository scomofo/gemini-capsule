## Diagnostic guidance for Gemini IV station-keeping attitude waypoints.
##
## Source Table 4-IV attitudes are treated as targets, never truth-state writes.
## Between maneuver rows this class asks the real ACE RATE CMD loop for the
## bounded body rate that would reach the next sourced attitude at its GET.
## During a historical translation window it holds that row's attitude while
## the separate station-keeping mixer preserves the source translation firing.
##
## This is a reconstruction experiment, not a transcription of crew stick
## history: the time-to-go guidance law is derived explicitly from source
## attitude snapshots plus the already source-backed RATE CMD full-scale rates.
class_name Gemini4StationkeepingAttitudeWaypointGuidance
extends RefCounted

const ALIGNMENT_END_GET_S: float = GeminiPlatformKinematics.GEMINI_IV_FIRST_BEF_ALIGNMENT_END_GET_S
const EPS: float = 1.0e-6

var program: Gemini4StationkeepingProgram
var dynamics: Dynamics
var rate_limit_deg_s: Vector3 = Vector3(15.0, 10.0, 10.0) # roll, pitch, yaw
var initial_basis_in_eci: Basis = Basis.IDENTITY
var alignment_anchor_basis_in_eci: Basis = Basis.IDENTITY
var alignment_anchor_set := false
var bound := false

## Diagnostic state only. These values never feed Dynamics.
var waypoint_error_deg_by_row: Dictionary = {}
var last_target_id := ""
var last_target_error_deg := 0.0
var last_command_rate_deg_s: Vector3 = Vector3.ZERO


static func load_default() -> Gemini4StationkeepingAttitudeWaypointGuidance:
	var g := Gemini4StationkeepingAttitudeWaypointGuidance.new()
	g.program = Gemini4StationkeepingProgram.load_default()
	return g


## Bind before the 00:20:00 first-alignment completion so its LVLH reference
## can be captured from the independently evolving free-dynamics spacecraft.
## The ticker lives in POWER_GUIDANCE, one stage before ACE in SYSTEMS.
func bind(dyn: Dynamics, ace_rate_limit_deg_s: Vector3) -> void:
	if bound:
		unbind()
	assert(program != null)
	assert(SimClock.get_seconds < ALIGNMENT_END_GET_S, "waypoint guidance must bind before the first Gemini IV alignment completes")
	dynamics = dyn
	rate_limit_deg_s = ace_rate_limit_deg_s
	initial_basis_in_eci = dynamics.attitude.eci_from_body().orthonormalized()
	alignment_anchor_set = false
	waypoint_error_deg_by_row.clear()
	last_target_id = ""
	last_target_error_deg = 0.0
	last_command_rate_deg_s = Vector3.ZERO
	_publish_stick(Vector3.ZERO)
	SimClock.add_ticker(_tick, SimClock.Stage.POWER_GUIDANCE)
	bound = true


func unbind() -> void:
	if not bound:
		return
	SimClock.remove_ticker(_tick)
	_publish_stick(Vector3.ZERO)
	bound = false


func _tick(dt: float) -> void:
	if dynamics == null or not dynamics.has_state():
		return
	var now := SimClock.get_seconds
	if not alignment_anchor_set and now >= ALIGNMENT_END_GET_S - EPS:
		_capture_alignment_anchor(now, dt)
	_record_crossed_waypoints(now, dt)
	var target := _target_for_now(now)
	if target.is_empty():
		last_target_id = ""
		last_target_error_deg = 0.0
		last_command_rate_deg_s = Vector3.ZERO
		_publish_stick(Vector3.ZERO)
		return
	last_target_id = String(target["id"])
	_command_to_target(target["basis"], float(target["deadline_get_s"]), now, dt)


## The orbital state entering POWER_GUIDANCE belongs to the start of this
## physics step. When the step straddles 00:20:00, propagate a copy only far
## enough to obtain the exact alignment-epoch LVLH basis; never rewrite truth.
func _capture_alignment_anchor(now: float, dt: float) -> void:
	var state_get := now - dt
	assert(state_get <= ALIGNMENT_END_GET_S + EPS, "missed Gemini IV alignment-anchor crossing")
	var ref_orbit := Orbit.new()
	ref_orbit.r = Vec3d.new(dynamics.orbit.r.x, dynamics.orbit.r.y, dynamics.orbit.r.z)
	ref_orbit.v = Vec3d.new(dynamics.orbit.v.x, dynamics.orbit.v.y, dynamics.orbit.v.z)
	ref_orbit.use_j2 = dynamics.orbit.use_j2
	var offset := clampf(ALIGNMENT_END_GET_S - state_get, 0.0, dt)
	if offset > EPS:
		ref_orbit.propagate(offset, offset)
	alignment_anchor_basis_in_eci = _lvlh_body_basis_for_orbit(ref_orbit)
	alignment_anchor_set = true


func _lvlh_body_basis_for_orbit(o: Orbit) -> Basis:
	var l := Frames.lvlh_basis_in_eci(o.r.to_v3(), o.v.to_v3())
	return Basis(l.x, l.z.cross(l.x), l.z).orthonormalized()


func _event_end_get(event: Dictionary) -> float:
	var start := float(event["get_s"])
	var finish := start
	for component in event["components"]:
		finish = maxf(finish, start + float(component["burn_s"]))
	return finish


func _active_event(now: float) -> Dictionary:
	for event in program.events:
		var start := float(event["get_s"])
		if now + EPS >= start and now < _event_end_get(event) - EPS:
			return event
	return {}


func _next_event(now: float) -> Dictionary:
	for event in program.events:
		if float(event["get_s"]) > now + EPS:
			return event
	return {}


## Before the first alignment the source constraints used here are BEF. The
## separation snapshot is already the explicitly approximate initial condition;
## subsequent early targets therefore use the instantaneous LVLH BEF attitude.
func _bef_basis_now() -> Basis:
	return (dynamics.lvlh_body_basis() * GeminiPlatformKinematics.bef_body_basis_in_platform()).orthonormalized()


func _basis_for_event(event: Dictionary) -> Basis:
	var row_id := String(event["row_id"])
	if row_id == "GT4-SK-001":
		return initial_basis_in_eci
	var attitude: Dictionary = event["attitude"]
	if String(attitude["kind"]) == "prose_constraint":
		assert(String(attitude.get("constraint", "")) == "BEF")
		return _bef_basis_now()
	assert(alignment_anchor_set, row_id + " numeric waypoint requires the 00:20:00 alignment anchor")
	var resolved := program.body_basis_for_event(
		event,
		alignment_anchor_basis_in_eci,
		dynamics.lvlh_body_basis(),
		false)
	assert(bool(resolved["resolved"]), row_id + " source attitude must resolve")
	return (resolved["basis"] as Basis).orthonormalized()


## Hold a row's source attitude through its translation burn. Between burns,
## steer toward the next row. The 00:20:00 alignment completion is inserted as
## one derived BEF waypoint because the platform transform itself is defined
## from that sourced epoch.
func _target_for_now(now: float) -> Dictionary:
	var active := _active_event(now)
	if not active.is_empty():
		return {
			"id": String(active["row_id"]) + ":burn_hold",
			"basis": _basis_for_event(active),
			"deadline_get_s": _event_end_get(active),
		}

	if now < ALIGNMENT_END_GET_S - EPS:
		var early_next := _next_event(now)
		if not early_next.is_empty() and float(early_next["get_s"]) < ALIGNMENT_END_GET_S - EPS:
			return {
				"id": String(early_next["row_id"]),
				"basis": _bef_basis_now(),
				"deadline_get_s": float(early_next["get_s"]),
			}
		return {
			"id": "GT4-FIRST-BEF-ALIGNMENT",
			"basis": _bef_basis_now(),
			"deadline_get_s": ALIGNMENT_END_GET_S,
		}

	if not alignment_anchor_set:
		return {}
	var next := _next_event(now)
	if next.is_empty():
		return {}
	return {
		"id": String(next["row_id"]),
		"basis": _basis_for_event(next),
		"deadline_get_s": float(next["get_s"]),
	}


## Ask RATE CMD for the body rate that would close the shortest-rotation
## attitude error over the remaining time. Per-axis clipping uses ACE's own
## source-backed full-scale rates. Mapping back to hand-controller fraction is
## exactly the existing ACE linear command law; its current detent/deadband
## behavior remains in the loop rather than being bypassed here.
##
## A more aggressive zero-terminal-rate trial (2 * error / time-to-go) was
## rejected: it did not improve the GT4-SK-009 post-TCA-16 attitude excursion
## and drove implausibly high OAMS consumption. Keep this conservative average-
## rate reconstruction until crew-command timing or a better source constrains
## the between-row profile.
func _command_to_target(target_basis: Basis, deadline_get_s: float, now: float, dt: float) -> void:
	var target_q := target_basis.orthonormalized().get_rotation_quaternion()
	var error := (dynamics.attitude.q.inverse() * target_q).normalized()
	if error.w < 0.0:
		error = -error
	var angle_rad := error.get_angle()
	last_target_error_deg = rad_to_deg(angle_rad)
	var cmd := Vector3.ZERO
	if angle_rad > 1.0e-8:
		var remaining := maxf(deadline_get_s - now, dt)
		cmd = error.get_axis() * (rad_to_deg(angle_rad) / remaining)
	cmd.x = clampf(cmd.x, -rate_limit_deg_s.x, rate_limit_deg_s.x)
	cmd.y = clampf(cmd.y, -rate_limit_deg_s.y, rate_limit_deg_s.y)
	cmd.z = clampf(cmd.z, -rate_limit_deg_s.z, rate_limit_deg_s.z)
	last_command_rate_deg_s = cmd
	_publish_stick(cmd)


func _publish_stick(cmd_rate_deg_s: Vector3) -> void:
	Bus.set_value("ctl.hand_controller.roll", clampf(cmd_rate_deg_s.x / rate_limit_deg_s.x, -1.0, 1.0))
	Bus.set_value("ctl.hand_controller.pitch", clampf(cmd_rate_deg_s.y / rate_limit_deg_s.y, -1.0, 1.0))
	Bus.set_value("ctl.hand_controller.yaw", clampf(cmd_rate_deg_s.z / rate_limit_deg_s.z, -1.0, 1.0))


func _record_crossed_waypoints(now: float, dt: float) -> void:
	var previous_get := now - dt
	for event in program.events:
		var row_id := String(event["row_id"])
		if waypoint_error_deg_by_row.has(row_id):
			continue
		var source_get := float(event["get_s"])
		if source_get < previous_get - EPS or source_get > now + EPS:
			continue
		# At POWER_GUIDANCE the attitude is still the truth at previous_get, so
		# the reported error is effectively pre-burn and within one fixed step of
		# the row GET. Numeric targets are exact source-event orientations.
		var target_basis := _basis_for_event(event)
		waypoint_error_deg_by_row[row_id] = _attitude_error_deg(target_basis)


func _attitude_error_deg(target_basis: Basis) -> float:
	var target_q := target_basis.orthonormalized().get_rotation_quaternion()
	var error := (dynamics.attitude.q.inverse() * target_q).normalized()
	if error.w < 0.0:
		error = -error
	return rad_to_deg(error.get_angle())


func max_recorded_waypoint_error_deg() -> float:
	var maximum := 0.0
	for row_id in waypoint_error_deg_by_row:
		maximum = maxf(maximum, float(waypoint_error_deg_by_row[row_id]))
	return maximum
