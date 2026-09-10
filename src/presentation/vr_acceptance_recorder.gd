## Evidence recorder for the headset gate (docs/VR_ACCEPTANCE.md, issue
## #49). Watches the bus while the tester works through the checklist and,
## on session end or exit, writes a JSON record plus a pre-filled Markdown
## copy of the acceptance tables to user://vr_acceptance/. Objective rows
## (runtime detected, session up, recenter on the eye point, reference
## space, clean stop, fingertip actuation of MAIN BATT 1, RATE CMD response
## to the sticks, origin drift, frame pacing) carry measured evidence; the
## subjective rows are left for the tester. Presentation only: reads the
## bus and the rig, never writes a ctl.* channel.
##
## Reads:  player.*, ctl.elec.main_batt_1, ctl.ace.power, ctl.ace.mode,
##         ctl.hand_controller.*, guid.rate.*, perf.*, elec.bus.main.volts
## Writes: player.touch_actuations is written by ControlBase; this node
##         writes nothing to the bus.
class_name VrAcceptanceRecorder
extends Node

const OUT_DIR := "user://vr_acceptance"
## Frames slower than this fraction over the headset frame budget count as dropped.
const DROP_FACTOR := 1.5
const RATE_CMD_MODE := 2

var rig: Node3D
var xr_interface: XRInterface
var out_dir: String = OUT_DIR

var record := {
	"started_utc": "",
	"godot": Engine.get_version_info().get("string", ""),
	"rig": "",
	"reference_space": -1,
	"session_begun_after_s": -1.0,
	"focus_seen": false,
	"refresh_hz": 0.0,
	"recenters": [],
	"origin_moves_outside_recenter": 0,
	"main_batt_1": {"on_at_s": -1.0, "by_touch": false, "bus_live_after": false},
	"rate_cmd": {"selected_at_s": -1.0, "max_pitch_stick": 0.0, "max_pitch_rate_deg_s": 0.0,
		"max_roll_stick": 0.0, "max_roll_rate_deg_s": 0.0},
	"frames": {"count": 0, "dropped": 0, "worst_ms": 0.0, "budget_ms": 0.0},
	"clean_stop": false,
	"menu_opened": false,
	"written_utc": "",
}

var _t0_ms := 0
var _last_origin := Vector3.INF
var _ignore_origin_until_ms := 0
var _touch_count_at_batt := 0
var _written := false


func _ready() -> void:
	_t0_ms = Time.get_ticks_msec()
	record["started_utc"] = Time.get_datetime_string_from_system(true)
	record["rig"] = str(Bus.get_value("player.rig", ""))
	record["reference_space"] = int(ProjectSettings.get_setting("xr/openxr/reference_space", -1))
	Bus.subscribe("player.xr_session", _on_session)
	Bus.subscribe("player.xr_focus", func(v): if bool(v): record["focus_seen"] = true)
	Bus.subscribe("player.xr_refresh_hz", func(v): record["refresh_hz"] = float(v))
	Bus.subscribe("player.recenter_count", _on_recenter)
	Bus.subscribe("ctl.elec.main_batt_1", _on_main_batt)
	Bus.subscribe("ctl.ace.mode", _on_ace_mode)
	Bus.subscribe("present.menu.visible", func(v): if bool(v): record["menu_opened"] = true)
	if xr_interface:
		xr_interface.session_stopping.connect(_on_session_stopping)


func _elapsed_s() -> float:
	return float(Time.get_ticks_msec() - _t0_ms) / 1000.0


func _on_session(up) -> void:
	if bool(up) and float(record["session_begun_after_s"]) < 0.0:
		record["session_begun_after_s"] = _elapsed_s()


## S3 evidence: right after a recenter the tracked head must sit on the
## anchor, i.e. the camera's position in rig-parent space is ~0.
func _on_recenter(count) -> void:
	var residual := -1.0
	if rig:
		var cam: Node3D = rig.get_node_or_null("XRCamera3D")
		if cam == null:
			cam = rig.get_node_or_null("Camera3D")
		if cam:
			residual = (rig.transform * cam.position).length()
		_last_origin = rig.position
	_ignore_origin_until_ms = Time.get_ticks_msec() + 500
	record["recenters"].append({"n": int(count), "at_s": _elapsed_s(), "head_offset_m": residual})


## A1 evidence. The latest OFF->ON transition wins: an orbit start switches
## the battery on by script, and the tester then cycles it by touch.
func _on_main_batt(v) -> void:
	if int(v) == 1:
		record["main_batt_1"]["on_at_s"] = _elapsed_s()
		record["main_batt_1"]["bus_live_after"] = false
		var touches := int(Bus.get_value("player.touch_actuations", 0))
		record["main_batt_1"]["by_touch"] = touches > _touch_count_at_batt \
			and str(Bus.get_value("player.last_touch_channel", "")) == "ctl.elec.main_batt_1"
	else:
		_touch_count_at_batt = int(Bus.get_value("player.touch_actuations", 0))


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
	if float(record["main_batt_1"]["on_at_s"]) >= 0.0 and float(Bus.get_value("elec.bus.main.volts", 0.0)) > 20.0:
		record["main_batt_1"]["bus_live_after"] = true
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
		last_res = float(rec[rec.size() - 1]["head_offset_m"])
	var fr: Dictionary = r["frames"]
	var drop_pct := 100.0 * float(fr["dropped"]) / maxf(1.0, float(fr["count"]))
	var rc: Dictionary = r["rate_cmd"]
	var lines := PackedStringArray()
	lines.append("Headset run %s, Godot %s, rig `%s`, refresh %.0f Hz" % [r["started_utc"], r["godot"], r["rig"], r["refresh_hz"]])
	lines.append("")
	lines.append("## Session")
	lines.append("| # | Check | Pass? | Notes |")
	lines.append("|---|---|---|---|")
	lines.append("| S1 | OpenXR runtime detected; XR rig, not desktop | | %s (`player.rig` = %s) |" % [_yn(r["rig"] == "xr"), r["rig"]])
	lines.append("| S2 | Session start, no black eye / stuck overlay | | %s: session up after %.1f s, focus %s; black-eye check is the tester's |" % [
		_yn(float(r["session_begun_after_s"]) >= 0.0 and bool(r["focus_seen"])), r["session_begun_after_s"], "seen" if r["focus_seen"] else "never seen"])
	lines.append("| S3 | Recentre puts the head on the design eye without moving the cabin | | %s: %d recenters, head offset after last %.3f m |" % [
		_yn(rec.size() > 0 and last_res >= 0.0 and last_res < 0.02), rec.size(), last_res])
	lines.append("| S4 | Tracking origin stays seated (LOCAL) | | %s: reference_space %d (1 = LOCAL), origin moved outside recenter %d times |" % [
		_yn(int(r["reference_space"]) == 1 and int(r["origin_moves_outside_recenter"]) == 0), r["reference_space"], r["origin_moves_outside_recenter"]])
	lines.append("| S5 | Clean session end / headset removal | | %s: %s |" % [_yn(bool(r["clean_stop"])), "session_stopping or close request seen, record written" if r["clean_stop"] else "record written from exit without a session stop"])
	lines.append("| S6 | Wrist menu opens on the left Menu button; note whether the palm gesture works | | %s: menu %s during the session; which input opened it is the tester's note |" % [_yn(bool(r["menu_opened"])), "opened" if r["menu_opened"] else "never opened"])
	lines.append("")
	lines.append("## Actuation")
	lines.append("| # | Check | Pass? | Notes |")
	lines.append("|---|---|---|---|")
	var mb: Dictionary = r["main_batt_1"]
	lines.append("| A1 | MAIN BATT 1 flips on a fingertip crossing, never on hover | | %s: switched ON at %.1f s %s, bus live after: %s; hover-no-flip is the tester's |" % [
		_yn(float(mb["on_at_s"]) >= 0.0 and bool(mb["by_touch"])), mb["on_at_s"], "by touch" if mb["by_touch"] else "NOT by touch (far-field or scripted)", str(mb["bus_live_after"])])
	lines.append("| A2 | Same lever with a controller tip | | tester |")
	lines.append("| A3 | ACE POWER on, RATE CMD, right stick pitches the FDAI | | %s: RATE CMD at %.1f s, max pitch stick %.2f, max pitch rate %.2f deg/s |" % [
		_yn(float(rc["selected_at_s"]) >= 0.0 and float(rc["max_pitch_stick"]) > 0.5 and float(rc["max_pitch_rate_deg_s"]) > 0.5), rc["selected_at_s"], rc["max_pitch_stick"], rc["max_pitch_rate_deg_s"]])
	lines.append("| A4 | Left stick rolls, no player translation | | %s: max roll stick %.2f, max roll rate %.2f deg/s, origin moves outside recenter %d |" % [
		_yn(float(rc["max_roll_stick"]) > 0.5 and float(rc["max_roll_rate_deg_s"]) > 0.5 and int(r["origin_moves_outside_recenter"]) == 0), rc["max_roll_stick"], rc["max_roll_rate_deg_s"], r["origin_moves_outside_recenter"]])
	lines.append("| A5 | Circuit breaker pull is deliberate | | tester |")
	lines.append("| A6 | Rotary steps by detent | | tester |")
	lines.append("")
	lines.append("## Comfort / pacing")
	lines.append("| # | Check | Pass? | Notes |")
	lines.append("|---|---|---|---|")
	lines.append("| C1-C5 | see VR_ACCEPTANCE.md | | tester |")
	lines.append("| pacing | frames over %.1fx the %.1f ms budget | | %d of %d frames (%.1f %%), worst %.1f ms |" % [DROP_FACTOR, fr["budget_ms"], fr["dropped"], fr["count"], drop_pct, fr["worst_ms"]])
	return "\n".join(lines) + "\n"
