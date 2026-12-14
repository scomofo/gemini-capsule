## Evidence recorder for the headset gate (docs/VR_ACCEPTANCE.md, issue
## #49). Watches the bus while the tester works through the checklist and,
## on session end or exit, writes a JSON record plus a pre-filled Markdown
## copy of the acceptance tables to user://vr_acceptance/. Objective rows
## (runtime detected, session up, recenter on the eye point, reference
## space, session stop, fingertip actuation of OAMS CONTROL POWER, RATE CMD response
## to the sticks, a pinch-and-throw of the SUIT FANS 1 lever breaker,
## grabbing the console hand controller, origin drift, frame pacing) carry
## measured evidence; the
## subjective rows are left for the tester. Presentation only: reads the
## bus and the rig, never writes a ctl.* channel.
##
## Reads:  player.*, ctl.ctlpwr.oams, ctl.ace.mode,
##         ctl.hand_controller.*, guid.rate.*, guid.indicator.valid, maneuver.firing,
##         elec.load.ace.powered,
##         ctl.elec.cb.suit_fan, elec.load.suit_fan.powered
## Writes: player.touch_actuations is written by ControlBase; this node
##         writes nothing to the bus.
class_name VrAcceptanceRecorder
extends Node

const OUT_DIR := "user://vr_acceptance"
## Frames slower than this fraction over the headset frame budget count as dropped.
const DROP_FACTOR := 1.5
const RATE_CMD_MODE := 2
const PLAY_AREAS := {
	XRInterface.XR_PLAY_AREA_SITTING: "SITTING",
	XRInterface.XR_PLAY_AREA_STAGE: "STAGE",
	XRInterface.XR_PLAY_AREA_ROOMSCALE: "ROOMSCALE",
	XRInterface.XR_PLAY_AREA_3DOF: "3DOF",
}
## A5 target: the overhead SUIT FANS 1 lever switch/breaker (CbSuitFan) and
## the suit fan load it feeds.
const A5_CHANNEL := "ctl.elec.cb.suit_fan"
const A5_LOAD := "elec.load.suit_fan.powered"

var rig: Node3D
var xr_interface: XRInterface
var out_dir: String = OUT_DIR

var record := {
	"format_version": 9,
	"started_utc": "",
	"godot": Engine.get_version_info().get("string", ""),
	"rig": "",
	"reference_space": -1,
	"play_area_modes": [],
	"session_begun_after_s": -1.0,
	"focus_seen": false,
	"refresh_hz": 0.0,
	"recenters": [],
	"origin_moves_outside_recenter": 0,
	"ace_power": {"on_at_s": -1.0, "by_touch": false, "powered_after": false},
	"rate_cmd": {"selected_at_s": -1.0, "max_pitch_stick": 0.0, "max_pitch_rate_deg_s": 0.0,
		"indicator_valid_at_pitch": false, "max_roll_stick": 0.0, "max_roll_rate_deg_s": 0.0},
	"grab": {"count": 0, "max_held_deflection": 0.0},
	"maneuver_firing": [],
	"haptics": {"touch": 0, "grab": 0, "detent": 0},
	"lever_throws": 0,
	"suit_fan_throw": {"throws": 0, "latched": false, "load_changed": false},
	"rotary_twist_steps": 0,
	"frames": {"count": 0, "dropped": 0, "worst_ms": 0.0, "budget_ms": 0.0},
	"clean_stop": false,
	"close_requested": false,
	"session_stopping_seen": false,
	"menu_opened": false,
	"menu_opened_by": [],
	"flights": 1,
	"written_utc": "",
}

var _t0_ms := 0
var _last_origin := Vector3.INF
var _ignore_origin_until_ms := 0
var _touch_count_at_control := 0
var _oams_power := -1
var _written := false
var _output_base := ""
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
	Bus.subscribe("player.xr_focus", _on_focus)
	Bus.subscribe("player.xr_refresh_hz", func(v): record["refresh_hz"] = float(v))
	Bus.subscribe("player.recenter_count", _on_recenter)
	Bus.subscribe("ctl.ctlpwr.oams", _on_ace_power)
	Bus.subscribe("ctl.ace.mode", _on_ace_mode)
	Bus.subscribe("maneuver.firing", _on_maneuver_firing)
	Bus.subscribe("present.menu.visible", func(v): if bool(v): record["menu_opened"] = true)
	Bus.subscribe("present.menu.opened_by", _on_menu_opened_by)
	if xr_interface:
		xr_interface.session_stopping.connect(_on_session_stopping)


## State to hand to the recorder of a replacing flight (phase jump, new
## flight): the same headset session keeps one record.
func carry_state() -> Dictionary:
	return {"record": record.duplicate(true), "t0_ms": _t0_ms, "written": _written, "output_base": _output_base}


## Continue the record carried from the flight this one replaced. Bus
## counters restart with the new flight, so they add to the carried totals.
func adopt(state: Dictionary) -> void:
	record = (state["record"] as Dictionary).duplicate(true)
	_t0_ms = int(state["t0_ms"])
	_written = bool(state["written"])
	_output_base = str(state["output_base"])
	_grab_base = int(record["grab"]["count"])
	_haptic_base = (record["haptics"] as Dictionary).duplicate()
	_throw_base = int(record.get("lever_throws", 0))
	_twist_base = int(record.get("rotary_twist_steps", 0))
	record["flights"] = int(record.get("flights", 1)) + 1


func _elapsed_s() -> float:
	return float(Time.get_ticks_msec() - _t0_ms) / 1000.0


func _on_session(up) -> void:
	if bool(up) and xr_interface and record["rig"] == "xr" and float(record["session_begun_after_s"]) < 0.0:
		record["session_begun_after_s"] = _elapsed_s()


func _on_focus(focused) -> void:
	if bool(focused) and bool(Bus.get_value("player.xr_session", false)) and record["rig"] == "xr":
		record["focus_seen"] = true


func _focused_session_seen() -> bool:
	return record["rig"] == "xr" and float(record["session_begun_after_s"]) >= 0.0 and bool(record["focus_seen"])


## Godot can fall back to a different reference space from the one requested.
## Keep every mode seen while running, including any loss of tracking mode.
func _record_play_area() -> void:
	if record["rig"] != "xr" or not bool(Bus.get_value("player.xr_session", false)):
		return
	var mode := XRInterface.XR_PLAY_AREA_UNKNOWN
	if xr_interface and xr_interface.is_initialized():
		mode = xr_interface.get_play_area_mode()
	var label: String = PLAY_AREAS.get(mode, "UNKNOWN")
	var seen: Array = record["play_area_modes"]
	if not seen.has(label):
		seen.append(label)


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


func _on_menu_opened_by(v) -> void:
	var by := str(v)
	var seen: Array = record["menu_opened_by"]
	if by != "" and not seen.has(by):
		seen.append(by)


## A1 measures OFF -> ATT. Keep the crossing through scripted flight starts
## and the ATT -> MANUVR & ATT -> ATT sequence used for A8.
func _on_ace_power(v) -> void:
	var was_off := _oams_power == 0
	_oams_power = int(v)
	if _oams_power == 0:
		_touch_count_at_control = int(Bus.get_value("player.touch_actuations", 0))
		return
	if not was_off or _oams_power != 1:
		return
	var touches := int(Bus.get_value("player.touch_actuations", 0))
	var by_touch := touches > _touch_count_at_control \
		and str(Bus.get_value("player.last_touch_channel", "")) == "ctl.ctlpwr.oams"
	if not by_touch and bool(record["ace_power"]["by_touch"]):
		return
	record["ace_power"] = {"on_at_s": _elapsed_s(), "by_touch": by_touch, "powered_after": false}


## A8 shows only translation commands produced while the T-handle is held.
## The tester checks the intended direction, neutral travel and release.
func _on_maneuver_firing(v) -> void:
	var label := str(v)
	var seen: Array = record["maneuver_firing"]
	if label != "" and bool(Bus.get_value("player.maneuver_grabbed", false)) and not seen.has(label):
		seen.append(label)


func _on_ace_mode(v) -> void:
	if int(v) == RATE_CMD_MODE and float(record["rate_cmd"]["selected_at_s"]) < 0.0:
		record["rate_cmd"]["selected_at_s"] = _elapsed_s()


func _process(delta: float) -> void:
	_record_play_area()
	# A3/A4: stick deflection and the body-rate response while in RATE CMD.
	if int(Bus.get_value("ctl.ace.mode", -1)) == RATE_CMD_MODE and bool(Bus.get_value("ace.active", false)) \
			and not bool(Bus.get_value("player.hand_controller_grabbed", false)):
		var rc: Dictionary = record["rate_cmd"]
		var pitch := absf(float(Bus.get_value("ctl.hand_controller.pitch", 0.0)))
		rc["max_pitch_stick"] = maxf(rc["max_pitch_stick"], pitch)
		if pitch > 0.5 and bool(Bus.get_value("guid.indicator.valid", false)):
			rc["indicator_valid_at_pitch"] = true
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
	if record["session_stopping_seen"] and _written:
		return
	record["session_stopping_seen"] = true
	record["clean_stop"] = _focused_session_seen()
	# A window-close snapshot may precede the actual OpenXR stop. Update
	# the same pair in that case, keeping one record for this session.
	_written = false
	write()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _written:
		record["close_requested"] = true
		write()


## Only a complete pair counts as written. A failed attempt can be retried.
func write() -> String:
	if _written:
		return ""
	var dir := ProjectSettings.globalize_path(out_dir)
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		push_warning("VrAcceptanceRecorder: cannot create %s (%s)" % [dir, error_string(err)])
		return ""
	record["written_utc"] = Time.get_datetime_string_from_system(true)
	if _output_base == "" or _output_base.get_base_dir() != out_dir:
		var stamp: String = str(record["written_utc"]).replace(":", "-").replace("T", "_")
		_output_base = out_dir.path_join(stamp)
		var suffix := 1
		while FileAccess.file_exists(_output_base + ".json") or FileAccess.file_exists(_output_base + ".md"):
			_output_base = out_dir.path_join("%s_%d" % [stamp, suffix])
			suffix += 1
	if not _write_file(_output_base + ".json", JSON.stringify(record, "  ")) \
			or not _write_file(_output_base + ".md", markdown()):
		record["written_utc"] = ""
		return ""
	_written = true
	print("VrAcceptanceRecorder: wrote %s.{json,md}" % ProjectSettings.globalize_path(_output_base))
	return _output_base


static func _write_file(path: String, contents: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("VrAcceptanceRecorder: cannot open %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return false
	var stored := file.store_string(contents)
	file.flush()
	var err := file.get_error()
	file.close()
	if not stored or err != OK:
		push_warning("VrAcceptanceRecorder: failed to write %s (%s)" % [path, error_string(err)])
		return false
	return true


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
		_yn(_focused_session_seen()), r["session_begun_after_s"], "seen" if r["focus_seen"] else "never seen"])
	lines.append("| S3 | Recentre puts the head on the calibrated design eye without moving the cabin | | %s: %d recenters, calibration residual %.3f m |" % [
		_yn(rec.size() > 0 and last_res >= 0.0 and last_res < 0.02), rec.size(), last_res])
	var modes: Array = r["play_area_modes"]
	var seated := _focused_session_seen() and int(r["reference_space"]) == 0 \
		and modes == ["SITTING"] and int(r["origin_moves_outside_recenter"]) == 0
	lines.append("| S4 | Tracking origin stays seated (LOCAL) | | %s: requested setting %d (0 = LOCAL), runtime mode(s) %s, origin moved outside recenter %d times |" % [
		_yn(seated), r["reference_space"], ", ".join(PackedStringArray(modes)) if not modes.is_empty() else "unobserved", r["origin_moves_outside_recenter"]])
	var stop_evidence := "tester: no OpenXR stop observed"
	if r["session_stopping_seen"]:
		stop_evidence = _yn(bool(r["clean_stop"])) + ": session_stopping received"
	elif r["close_requested"]:
		stop_evidence = "tester: close requested without an observed OpenXR stop"
	lines.append("| S5 | Clean session end / headset removal | | %s. Confirm removal, recovery and shutdown manually |" % stop_evidence)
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
	lines.append("| A1 | OAMS CONTROL POWER (centre pedestal) flips on a fingertip crossing, never on hover | | %s: OFF to ATT at %.1f s %s, ACE powered after: %s. Check hover manually |" % [
		_yn(float(actuation["on_at_s"]) >= 0.0 and bool(actuation["by_touch"])), actuation["on_at_s"], "by touch" if actuation["by_touch"] else "NOT by touch (far-field or scripted)", str(actuation["powered_after"])])
	lines.append("| A2 | Same lever with a controller tip | | tester |")
	lines.append("| A3 | OAMS CONTROL POWER at ATT, PLATFORM at SEF, RATE CMD, right stick pitches the FDAI | | %s: RATE CMD at %.1f s, max pitch stick %.2f, max pitch rate %.2f deg/s, indicator valid during input: %s. Confirm FDAI movement manually |" % [
		_yn(float(rc["selected_at_s"]) >= 0.0 and bool(rc["indicator_valid_at_pitch"]) and float(rc["max_pitch_rate_deg_s"]) > 0.5), rc["selected_at_s"], rc["max_pitch_stick"], rc["max_pitch_rate_deg_s"], str(rc["indicator_valid_at_pitch"])])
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
	var firing: Array = r["maneuver_firing"]
	lines.append("| A8 | OAMS CONTROL POWER at MANUVR & ATT. Grab the T-handle with the left hand and check all six directions, deadband and release | | tester. Observed while grabbed: %s |" % [
		", ".join(PackedStringArray(firing)) if not firing.is_empty() else "none"])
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
