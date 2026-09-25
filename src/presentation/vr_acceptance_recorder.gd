## Evidence recorder for the headset gate (docs/VR_ACCEPTANCE.md, issue
## #49). Watches the bus while the tester works through the checklist and,
## on session end or exit, writes a JSON record plus a pre-filled Markdown
## copy of the acceptance tables to user://vr_acceptance/. Objective rows
## (runtime detected, session up, recenter on the eye point, reference
## space, clean stop, fingertip actuation of ACE POWER, RATE CMD response
## to the sticks, a pinch-and-throw of the SUIT FANS 1 lever breaker,
## grabbing the console hand controller, origin drift, frame pacing) carry
## measured evidence; the
## subjective rows are left for the tester. Presentation only: reads the
## bus and the rig, never writes a ctl.* channel.
##
## Reads:  player.*, ctl.ctlpwr.oams, ctl.ace.mode,
##         ctl.hand_controller.*, guid.rate.*, perf.*, elec.load.ace.powered,
##         ctl.elec.cb.suit_fan, elec.load.suit_fan.powered
## Writes: player.touch_actuations is written by ControlBase; this node
##         writes nothing to the bus.
class_name VrAcceptanceRecorder
extends Node

const OUT_DIR := "user://vr_acceptance"
## Frames slower than this fraction over the headset frame budget count as dropped.
const DROP_FACTOR := 1.5
const RATE_CMD_MODE := 2
## A5 target: the overhead SUIT FANS 1 lever switch/breaker (CbSuitFan) and
## the suit fan load it feeds.
const A5_CHANNEL := "ctl.elec.cb.suit_fan"
const A5_LOAD := "elec.load.suit_fan.powered"

var rig: Node3D
var xr_interface: XRInterface
var out_dir: String = OUT_DIR

var record := {
	"format_version": 8,
	"started_utc": "",
	"godot": Engine.get_version_info().get("string", ""),
	"rig": "",
	"reference_space": -1,
	"session_begun_after_s": -1.0,
	"focus_seen": false,
	"refresh_hz": 0.0,
	"recenters": [],
	"origin_moves_outside_recenter": 0,
	"ace_power": {"on_at_s": -1.0, "by_touch": false, "powered_after": false},
	"rate_cmd": {"selected_at_s": -1.0, "max_pitch_stick": 0.0, "max_pitch_rate_deg_s": 0.0,
		"max_roll_stick": 0.0, "max_roll_rate_deg_s": 0.0},
	"grab": {"count": 0, "max_held_deflection": 0.0},
	"haptics": {"touch": 0, "grab": 0, "detent": 0},
	"lever_throws": 0,
	"suit_fan_throw": {"throws": 0, "latched": false, "load_changed": false},
	"rotary_twist_steps": 0,
	"frames": {"count": 0, "dropped": 0, "worst_ms": 0.0, "budget_ms": 0.0},
	"clean_stop": false,
	"menu_opened": false,
	"menu_opened_by": [],
	"flights": 1,
	"written_utc": "",
}

var _t0_ms := 0
var _last_origin := Vector3.INF
var _ignore_origin_until_ms := 0
var _touch_count_at_control := 0
var _written := false
## Grabs counted by the flights this record carried over from (the bus
## counter restarts with each new flight).
var _grab_base := 0
var _haptic_base: Dictionary = {}
var _throw_base := 0
## A5: the SUIT FANS 1 position the latest pinch threw it to (the latch is
## checked when the hand lets go) and the fan load just before that throw
## (watched until the load follows, since the load updates on a later tick).
var _a5_pending := false
var _a5_load_watch := false
var _a5_thrown_to := false
var _a5_load_before := false
var _a5_load_last := false
var _twist_base := 0


func _ready() -> void:
	_t0_ms = Time.get_ticks_msec()
	record["started_utc"] = Time.get_datetime_string_from_system(true)
	record["rig"] = str(Bus.get_value("player.rig", ""))
	record["reference_space"] = int(ProjectSettings.get_setting("xr/openxr/reference_space", -1))
	Bus.subscribe("player.xr_session", _on_session)
	Bus.subscribe("player.xr_focus", func(v): if bool(v): record["focus_seen"] = true)
	Bus.subscribe("player.xr_refresh_hz", func(v): record["refresh_hz"] = float(v))
	Bus.subscribe("player.recenter_count", _on_recenter)
	Bus.subscribe("ctl.ctlpwr.oams", _on_ace_power)
	Bus.subscribe("ctl.ace.mode", _on_ace_mode)
	Bus.subscribe("present.menu.visible", func(v): if bool(v): record["menu_opened"] = true)
	Bus.subscribe("present.menu.opened_by", _on_menu_opened_by)
	if xr_interface:
		xr_interface.session_stopping.connect(_on_session_stopping)


## State to hand to the recorder of a replacing flight (phase jump, new
## flight): the same headset session keeps one record.
func carry_state() -> Dictionary:
	return {"record": record.duplicate(true), "t0_ms": _t0_ms, "written": _written}


## Continue the record carried from the flight this one replaced. Bus
## counters restart with the new flight, so they add to the carried totals.
func adopt(state: Dictionary) -> void:
	record = (state["record"] as Dictionary).duplicate(true)
	_t0_ms = int(state["t0_ms"])
	_written = bool(state["written"])
	_grab_base = int(record["grab"]["count"])
	_haptic_base = (record["haptics"] as Dictionary).duplicate()
	_throw_base = int(record.get("lever_throws", 0))
	_twist_base = int(record.get("rotary_twist_steps", 0))
	record["flights"] = int(record.get("flights", 1)) + 1


func _elapsed_s() -> float:
	return float(Time.get_ticks_msec() - _t0_ms) / 1000.0


func _on_session(up) -> void:
	if bool(up) and float(record["session_begun_after_s"]) < 0.0:
		record["session_begun_after_s"] = _elapsed_s()


## S3 evidence: right after a recenter the tracked head must sit on the
## calibrated eye target in rig-parent space, including the intentional
## height offset. Save the raw offset separately from calibration error.
func _on_recenter(count) -> void:
	var residual := -1.0
	var head_offset := -1.0
	var target_height := 0.0
	if rig:
		if "height_offset" in rig:
			target_height = float(rig.height_offset)
		var cam: Node3D = rig.get_node_or_null("XRCamera3D")
		if cam == null:
			cam = rig.get_node_or_null("Camera3D")
		if cam:
			var actual: Vector3 = rig.transform * cam.position
			head_offset = actual.length()
			residual = actual.distance_to(Vector3(0.0, target_height, 0.0))
		_last_origin = rig.position
	_ignore_origin_until_ms = Time.get_ticks_msec() + 500
	record["recenters"].append({"n": int(count), "at_s": _elapsed_s(), "head_offset_m": head_offset,
		"target_height_m": target_height, "residual_m": residual})


## A1 evidence. The latest OFF->ON transition wins: an orbit start enables
## ACE by script, and the tester then cycles the reachable pedestal switch
## OFF/ON by touch with neutral hand-controller inputs.
func _on_menu_opened_by(v) -> void:
	var by := str(v)
	var seen: Array = record["menu_opened_by"]
	if by != "" and not seen.has(by):
		seen.append(by)


func _on_ace_power(v) -> void:
	if int(v) != 0:
		record["ace_power"]["on_at_s"] = _elapsed_s()
		record["ace_power"]["powered_after"] = false
		var touches := int(Bus.get_value("player.touch_actuations", 0))
		record["ace_power"]["by_touch"] = touches > _touch_count_at_control \
			and str(Bus.get_value("player.last_touch_channel", "")) == "ctl.ctlpwr.oams"
	else:
		_touch_count_at_control = int(Bus.get_value("player.touch_actuations", 0))


func _on_ace_mode(v) -> void:
	if int(v) == RATE_CMD_MODE and float(record["rate_cmd"]["selected_at_s"]) < 0.0:
		record["rate_cmd"]["selected_at_s"] = _elapsed_s()


func _process(delta: float) -> void:
	# A3/A4: stick deflection and the body-rate response while in RATE CMD.
	if int(Bus.get_value("ctl.ace.mode", -1)) == RATE_CMD_MODE and bool(Bus.get_value("ace.active", false)):
		var rc: Dictionary = record["rate_cmd"]
		rc["max_pitch_stick"] = maxf(rc["max_pitch_stick"], absf(float(Bus.get_value("ctl.hand_controller.pitch", 0.0))))
		rc["max_roll_stick"] = maxf(rc["max_roll_stick"], absf(float(Bus.get_value("ctl.hand_controller.roll", 0.0))))
		rc["max_pitch_rate_deg_s"] = maxf(rc["max_pitch_rate_deg_s"], absf(float(Bus.get_value("guid.rate.pitch", 0.0))))
		rc["max_roll_rate_deg_s"] = maxf(rc["max_roll_rate_deg_s"], absf(float(Bus.get_value("guid.rate.roll", 0.0))))
	_record_lever_throws()
	# A6: rotary detents stepped by a grab-and-twist.
	record["rotary_twist_steps"] = _twist_base + int(Bus.get_value("player.rotary_twist_steps", 0))
	# A9: controller haptic pulses by kind (Haptics).
	for kind in record["haptics"]:
		record["haptics"][kind] = int(_haptic_base.get(kind, 0)) + int(Bus.get_value("player.haptic." + kind, 0))
	# A7: a grab of the console stick, and how far the held stick moved.
	record["grab"]["count"] = _grab_base + int(Bus.get_value("player.grab_actuations", 0))
	if bool(Bus.get_value("player.hand_controller_grabbed", false)):
		var g: Dictionary = record["grab"]
		for axis in ["pitch", "yaw", "roll"]:
			g["max_held_deflection"] = maxf(g["max_held_deflection"],
				absf(float(Bus.get_value("ctl.hand_controller." + axis, 0.0))))
	if float(record["ace_power"]["on_at_s"]) >= 0.0 and bool(Bus.get_value("elec.load.ace.powered", false)):
		record["ace_power"]["powered_after"] = true
	# A4/S4: the origin must only move on a recenter.
	if rig and Time.get_ticks_msec() > _ignore_origin_until_ms:
		if _last_origin != Vector3.INF and rig.position.distance_to(_last_origin) > 0.01:
			record["origin_moves_outside_recenter"] = int(record["origin_moves_outside_recenter"]) + 1
		_last_origin = rig.position
	# C-rows: frame pacing against the headset refresh.
	var hz := float(record["refresh_hz"])
	var budget_ms := 1000.0 / hz if hz > 0.0 else 11.1
	var fr: Dictionary = record["frames"]
	fr["budget_ms"] = budget_ms
	fr["count"] = int(fr["count"]) + 1
	var ms := delta * 1000.0
	fr["worst_ms"] = maxf(fr["worst_ms"], ms)
	if ms > budget_ms * DROP_FACTOR:
		fr["dropped"] = int(fr["dropped"]) + 1


## A5 evidence: lever switch/breakers thrown by a pinch, and for SUIT FANS 1
## whether the lever stayed where it was thrown once the hand let go and
## whether the suit fan load changed with it.
func _record_lever_throws() -> void:
	var throws := _throw_base + int(Bus.get_value("player.breaker_throws", 0))
	var load_now := bool(Bus.get_value(A5_LOAD, false))
	if throws > int(record["lever_throws"]):
		record["lever_throws"] = throws
		if str(Bus.get_value("player.last_throw_channel", "")) == A5_CHANNEL:
			record["suit_fan_throw"]["throws"] = int(record["suit_fan_throw"]["throws"]) + 1
			_a5_pending = true
			_a5_load_watch = true
			_a5_thrown_to = bool(Bus.get_value(A5_CHANNEL, false))
			_a5_load_before = _a5_load_last
	var sf: Dictionary = record["suit_fan_throw"]
	if _a5_load_watch and load_now != _a5_load_before and load_now == _a5_thrown_to:
		sf["load_changed"] = true
		_a5_load_watch = false
	if _a5_pending:
		var held := bool(Bus.get_value("player.grab.left_pinch", false)) or bool(Bus.get_value("player.grab.right_pinch", false))
		if not held:
			if bool(Bus.get_value(A5_CHANNEL, false)) == _a5_thrown_to:
				sf["latched"] = true
			_a5_pending = false
	_a5_load_last = load_now


func _on_session_stopping() -> void:
	record["clean_stop"] = true
	write()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		record["clean_stop"] = true
		write()


## Write the JSON record and the pre-filled Markdown tables. Idempotent.
func write() -> String:
	if _written:
		return ""
	_written = true
	record["written_utc"] = Time.get_datetime_string_from_system(true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var stamp: String = str(record["written_utc"]).replace(":", "-").replace("T", "_")
	var base := "%s/%s" % [out_dir, stamp]
	var f := FileAccess.open(base + ".json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(record, "  "))
		f.close()
	var m := FileAccess.open(base + ".md", FileAccess.WRITE)
	if m:
		m.store_string(markdown())
		m.close()
	print("VrAcceptanceRecorder: wrote %s.{json,md}" % ProjectSettings.globalize_path(base))
	return base


static func _yn(ok: bool) -> String:
	return "evidence: pass" if ok else "evidence: FAIL"


## The VR_ACCEPTANCE.md tables with the evidence column filled in.
func markdown() -> String:
	var r := record
	var rec: Array = r["recenters"]
	var last_res := -1.0
	if rec.size() > 0:
		last_res = float(rec[rec.size() - 1]["residual_m"])
	var fr: Dictionary = r["frames"]
	var drop_pct := 100.0 * float(fr["dropped"]) / maxf(1.0, float(fr["count"]))
	var rc: Dictionary = r["rate_cmd"]
	var lines := PackedStringArray()
	lines.append("Headset run %s, Godot %s, rig `%s`, refresh %.0f Hz, %d flight(s) (phase jumps keep one record)" % [r["started_utc"], r["godot"], r["rig"], r["refresh_hz"], int(r.get("flights", 1))])
	lines.append("")
	lines.append("Commit/build: ______; headset/controllers: ______; OpenXR runtime: ______")
	lines.append("")
	lines.append("## Session")
	lines.append("| # | Check | Pass? | Notes |")
	lines.append("|---|---|---|---|")
	lines.append("| S1 | OpenXR runtime detected; XR rig, not desktop | | %s (`player.rig` = %s) |" % [_yn(r["rig"] == "xr"), r["rig"]])
	lines.append("| S2 | Session start, no black eye / stuck overlay | | %s: session up after %.1f s, focus %s; black-eye check is the tester's |" % [
		_yn(float(r["session_begun_after_s"]) >= 0.0 and bool(r["focus_seen"])), r["session_begun_after_s"], "seen" if r["focus_seen"] else "never seen"])
	lines.append("| S3 | Recentre puts the head on the calibrated design eye without moving the cabin | | %s: %d recenters, calibration residual %.3f m |" % [
		_yn(rec.size() > 0 and last_res >= 0.0 and last_res < 0.02), rec.size(), last_res])
	lines.append("| S4 | Tracking origin stays seated (LOCAL) | | %s: reference_space %d (1 = LOCAL), origin moved outside recenter %d times |" % [
		_yn(int(r["reference_space"]) == 1 and int(r["origin_moves_outside_recenter"]) == 0), r["reference_space"], r["origin_moves_outside_recenter"]])
	lines.append("| S5 | Clean session end / headset removal | | %s: %s |" % [_yn(bool(r["clean_stop"])), "session_stopping or close request seen, record written" if r["clean_stop"] else "record written from exit without a session stop"])
	var openers: Array = r["menu_opened_by"]
	lines.append("| S6 | Wrist menu opens on the left Menu button; note whether the palm gesture works (controller and tracked hand) | | %s: menu %s during the session%s |" % [
		_yn(bool(r["menu_opened"])), "opened" if r["menu_opened"] else "never opened",
		"; opened by " + ", ".join(PackedStringArray(openers)) if not openers.is_empty() else ""])
	lines.append("")
	lines.append("## Reach and cabin")
	lines.append("| # | Check | Pass? | Notes |")
	lines.append("|---|---|---|---|")
	lines.append("| R1 | Command-pilot panels reachable from strapped-in posture | | tester |")
	lines.append("| R2 | Pilot-side plates appropriately out of reach from left seat | | tester |")
	lines.append("| R3 | Windows aligned; no headset clipping | | tester |")
	lines.append("| R4 | Primary XR switches usable without desktop head movement | | tester |")
	lines.append("")
	lines.append("## Actuation")
	lines.append("| # | Check | Pass? | Notes |")
	lines.append("|---|---|---|---|")
	var actuation: Dictionary = r["ace_power"]
	lines.append("| A1 | ACE POWER (centre pedestal) flips on a fingertip crossing, never on hover | | %s: switched ON at %.1f s %s, ACE powered after: %s; hover-no-flip is the tester's |" % [
		_yn(float(actuation["on_at_s"]) >= 0.0 and bool(actuation["by_touch"])), actuation["on_at_s"], "by touch" if actuation["by_touch"] else "NOT by touch (far-field or scripted)", str(actuation["powered_after"])])
	lines.append("| A2 | Same lever with a controller tip | | tester |")
	lines.append("| A3 | ACE POWER on, RATE CMD, right stick pitches the FDAI | | %s: RATE CMD at %.1f s, max pitch stick %.2f, max pitch rate %.2f deg/s |" % [
		_yn(float(rc["selected_at_s"]) >= 0.0 and float(rc["max_pitch_stick"]) > 0.5 and float(rc["max_pitch_rate_deg_s"]) > 0.5), rc["selected_at_s"], rc["max_pitch_stick"], rc["max_pitch_rate_deg_s"]])
	lines.append("| A4 | Left stick rolls, no player translation | | %s: max roll stick %.2f, max roll rate %.2f deg/s, origin moves outside recenter %d |" % [
		_yn(float(rc["max_roll_stick"]) > 0.5 and float(rc["max_roll_rate_deg_s"]) > 0.5 and int(r["origin_moves_outside_recenter"]) == 0), rc["max_roll_stick"], rc["max_roll_rate_deg_s"], r["origin_moves_outside_recenter"]])
	var sf: Dictionary = record["suit_fan_throw"]
	lines.append("| A5 | Pinch the SUIT FANS 1 lever switch/breaker (overhead) and throw it to the other position; it latches on release and the suit fan load follows | | %s: %d SUIT FANS 1 throws by pinch (%d lever throws in all), latched after release: %s, fan load changed: %s |" % [
		_yn(int(sf["throws"]) > 0 and bool(sf["latched"]) and bool(sf["load_changed"])), int(sf["throws"]), int(record["lever_throws"]),
		"yes" if sf["latched"] else "no", "yes" if sf["load_changed"] else "no"])
	lines.append("| A6 | Rotary steps by detent under a grab-and-twist, not by twist noise | | %s: %d detent steps by twist; holding still or small wobble must not step (tester) |" % [
		_yn(int(record["rotary_twist_steps"]) > 0), int(record["rotary_twist_steps"])])
	var gr: Dictionary = record["grab"]
	lines.append("| A7 | Grab the console hand controller; it follows the hand and springs back | | %s: %d grabs, max held deflection %.2f |" % [
		_yn(int(gr["count"]) > 0 and float(gr["max_held_deflection"]) > 0.5), gr["count"], gr["max_held_deflection"]])
	lines.append("| A8 | Maneuver T-handle: left-hand grab fires forward/aft/left/right/up/down and stops on release | | tester |")
	var hp: Dictionary = record["haptics"]
	lines.append("| A9 | Controller pulses on a switch crossing, on a grab, and at the stick breakout / T-handle detents; felt strength is the tester's | | %s: pulses sent: %d touch, %d grab, %d detent |" % [
		_yn(int(hp["touch"]) > 0 and int(hp["grab"]) > 0 and int(hp["detent"]) > 0), hp["touch"], hp["grab"], hp["detent"]])
	lines.append("")
	lines.append("## Comfort / pacing")
	lines.append("| # | Check | Pass? | Notes |")
	lines.append("|---|---|---|---|")
	lines.append("| C1 | Cabin fixed; only window world moves | | tester |")
	lines.append("| C2 | Vignette reduces window FOV at high rates; rig unchanged | | tester |")
	lines.append("| C3 | Horizon aid optional and off with default settings | | tester |")
	lines.append("| C4 | Attitude input locked above 10x | | tester |")
	lines.append("| C5 | Ten minutes coast at 1x; record comfort and symptoms | | tester |")
	lines.append("| pacing | frames over %.1fx the %.1f ms budget | | %d of %d frames (%.1f %%), worst %.1f ms |" % [DROP_FACTOR, fr["budget_ms"], fr["dropped"], fr["count"], drop_pct, fr["worst_ms"]])
	return "\n".join(lines) + "\n"
