## The headset-gate evidence recorder runs on the desktop rig too, so the
## record format and the objective-row logic are checked here without
## hardware: a far-field (scripted) OAMS CONTROL POWER flip is recorded as not by
## touch, a fingertip crossing is, RATE CMD stick response is measured, the
## desktop rig is reported as such, and the Markdown tables are written.
extends GutTest

const MAIN := preload("res://scenes/main.tscn")
const OUT := "user://vr_acceptance_test"

var _main: Node
var _rec: VrAcceptanceRecorder


## No actual headset. Exercise Godot's play-area getter and the same signal
## the OpenXR interface emits when a runtime shuts its session down.
class FakeRuntime extends XRInterfaceExtension:
	signal session_stopping
	var mode := XRInterface.XR_PLAY_AREA_SITTING

	func _is_initialized() -> bool:
		return true

	func _get_play_area_mode() -> XRInterface.PlayAreaMode:
		return mode


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_main = MAIN.instantiate()
	_main.start_phase = "orbit_coast"
	add_child_autofree(_main)
	_rec = _main.get_node("Presentation/VrAcceptanceRecorder")
	_rec.out_dir = OUT
	await get_tree().process_frame


func test_desktop_rig_records_s1_fail_and_scripted_ace_not_by_touch() -> void:
	assert_eq(_rec.record["rig"], "desktop")
	assert_eq(int(_rec.record["reference_space"]), 0, "LOCAL reference space requested")
	assert_eq(_rec.record["play_area_modes"], [])
	assert_string_contains(_row("S4"), "evidence: FAIL")
	# Scripted startup/clicks cannot satisfy a physical crossing check.
	var scripted: ControlBase = _main._controls["CtlPwrOams"]
	scripted.set_position_index(0)
	scripted.set_position_index(1)
	await get_tree().process_frame
	assert_gte(float(_rec.record["ace_power"]["on_at_s"]), 0.0)
	assert_false(bool(_rec.record["ace_power"]["by_touch"]))
	var md := _rec.markdown()
	assert_true(md.contains("| S1 |") and md.contains("evidence: FAIL (`player.rig` = desktop)"))
	assert_true(md.contains("NOT by touch"))


func _row(id: String) -> String:
	for line in _rec.markdown().split("\n"):
		if line.begins_with("| " + id + " |"):
			return line
	fail_test("missing acceptance row " + id)
	return ""


func _use_runtime(runtime: FakeRuntime) -> void:
	Bus.set_value("player.rig", "xr")
	_rec = VrAcceptanceRecorder.new()
	_rec.rig = _main._rig
	_rec.xr_interface = runtime
	_rec.out_dir = OUT
	add_child_autofree(_rec)


func _remove_pair(base: String) -> void:
	if base == "":
		return
	for extension in [".json", ".md"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(base + extension))


func test_s4_requires_observed_seated_mode_across_flights() -> void:
	var runtime := FakeRuntime.new()
	_use_runtime(runtime)
	Bus.set_value("player.xr_session", true)
	Bus.set_value("player.xr_focus", true)
	assert_string_contains(_row("S4"), "evidence: FAIL", "no runtime sample yet")
	_rec._process(0.01)
	assert_eq(_rec.record["play_area_modes"], ["SITTING"])
	assert_string_contains(_row("S4"), "evidence: pass")
	_rec.record["reference_space"] = 1
	assert_string_contains(_row("S4"), "evidence: FAIL", "a LOCAL fallback cannot hide a STAGE request")
	_rec.record["reference_space"] = 0
	runtime.mode = XRInterface.XR_PLAY_AREA_STAGE
	_rec._process(0.01)
	assert_string_contains(_row("S4"), "evidence: FAIL")
	var state := _rec.carry_state()
	_use_runtime(runtime)
	_rec.adopt(state)
	runtime.mode = XRInterface.XR_PLAY_AREA_SITTING
	_rec._process(0.01)
	assert_eq(_rec.record["play_area_modes"], ["SITTING", "STAGE"])
	assert_string_contains(_row("S4"), "evidence: FAIL", "a later seated flight cannot erase the stage observation")


func test_s4_does_not_trust_a_missing_or_unknown_runtime_or_origin_drift() -> void:
	var runtime := FakeRuntime.new()
	_use_runtime(runtime)
	Bus.set_value("player.xr_session", true)
	Bus.set_value("player.xr_focus", true)
	_rec.record["origin_moves_outside_recenter"] = 1
	_rec._process(0.01)
	assert_string_contains(_row("S4"), "evidence: FAIL")
	_rec.record["origin_moves_outside_recenter"] = 0
	runtime.mode = XRInterface.XR_PLAY_AREA_UNKNOWN
	_rec._process(0.01)
	assert_string_contains(_row("S4"), "UNKNOWN")
	assert_string_contains(_row("S4"), "evidence: FAIL")
	_use_runtime(null)
	_rec._process(0.01)
	assert_string_contains(_row("S4"), "evidence: FAIL")


func test_s5_desktop_close_writes_without_claiming_session_shutdown() -> void:
	_rec.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(_rec.record["close_requested"])
	assert_false(_rec.record["clean_stop"])
	assert_false(_row("S5").contains("evidence: pass"))
	assert_true(FileAccess.file_exists(_rec._output_base + ".md"))
	_remove_pair(_rec._output_base)


func test_s5_stop_before_session_cannot_pass() -> void:
	var runtime := FakeRuntime.new()
	_use_runtime(runtime)
	runtime.session_stopping.emit()
	assert_true(_rec.record["session_stopping_seen"])
	assert_false(_rec.record["clean_stop"])
	assert_string_contains(_row("S5"), "evidence: FAIL")
	_remove_pair(_rec._output_base)


func test_s5_close_then_stop_updates_one_record_after_a_focused_session() -> void:
	var runtime := FakeRuntime.new()
	_use_runtime(runtime)
	Bus.set_value("player.xr_session", true)
	Bus.set_value("player.xr_focus", true)
	_rec.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	var base := _rec._output_base
	assert_false(_rec.record["clean_stop"])
	assert_false(_row("S5").contains("evidence: pass"))
	# Main clears the live bus values before the recorder receives the signal.
	Bus.set_value("player.xr_session", false)
	Bus.set_value("player.xr_focus", false)
	runtime.session_stopping.emit()
	assert_eq(_rec._output_base, base)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	assert_true(saved["session_stopping_seen"])
	assert_true(saved["clean_stop"])
	assert_string_contains(_row("S5"), "evidence: pass")
	assert_string_contains(FileAccess.get_file_as_string(base + ".md"), _row("S5"))
	_remove_pair(base)


func test_write_failure_is_retryable() -> void:
	var path := "user://vr_acceptance_blocking_file_%d" % Time.get_ticks_usec()
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.close()
	_rec.out_dir = path
	assert_eq(_rec.write(), "")
	assert_false(_rec._written)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_rec.out_dir = OUT
	var base := _rec.write()
	assert_ne(base, "")
	_remove_pair(base)


func test_fingertip_crossing_counts_as_touch() -> void:
	var control: ControlBase = _main._controls["CtlPwrOams"]
	control.set_position_index(0)
	assert_eq(int(Bus.get_value("player.touch_actuations", 0)), 0)
	# A fingertip interactor moving up through the lever.
	var finger := Interactor.new()
	_main.add_child(finger)
	autofree(finger)
	finger.global_position = control.global_position
	finger.velocity = control.global_transform.basis * Vector3(0, 0.5, 0)
	control._on_area_entered(finger)
	assert_eq(int(Bus.get_value("player.touch_actuations", 0)), 1)
	assert_eq(Bus.get_value("player.last_touch_channel"), "ctl.ctlpwr.oams")
	assert_eq(control.position_index, 1)
	assert_true(bool(_rec.record["ace_power"]["by_touch"]), "flip after a crossing is recorded as touch")
	control.set_position_index(2)
	control.set_position_index(1)
	assert_true(bool(_rec.record["ace_power"]["by_touch"]), "the A8 setup must preserve A1")
	assert_string_contains(_row("A1"), "OAMS CONTROL POWER")


func test_maneuver_observations_only_record_the_held_t_handle() -> void:
	Bus.set_value("maneuver.firing", "y-")
	Bus.set_value("player.maneuver_grabbed", true)
	for label in ["x+", "", "x-", "x+"]:
		Bus.set_value("maneuver.firing", label)
	assert_eq(_rec.record["maneuver_firing"], ["x+", "x-"])
	assert_string_contains(_row("A8"), "MANUVR & ATT")
	assert_string_contains(_row("A8"), "tester. Observed while grabbed: x+, x-")


func test_rate_cmd_stick_response_is_measured() -> void:
	var att: Node = _main._controls["AttControl"]
	assert_eq(att.labels[att.position_index], "RATE CMD", "RATE CMD from the orbit start")
	assert_gte(float(_rec.record["rate_cmd"]["selected_at_s"]), 0.0)
	Bus.set_value("ctl.hand_controller.pitch", 0.8)
	for i in range(3):
		SimClock.advance(1.0)
		await get_tree().process_frame
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	var rc: Dictionary = _rec.record["rate_cmd"]
	assert_gte(float(rc["max_pitch_stick"]), 0.8)
	assert_gt(float(rc["max_pitch_rate_deg_s"]), 0.5, "pitch rate followed the stick")
	assert_eq(int(_rec.record["origin_moves_outside_recenter"]), 0)
	assert_false(rc["indicator_valid_at_pitch"], "PLATFORM defaults to OFF")
	assert_string_contains(_row("A3"), "evidence: FAIL")
	_main._controls["PlatformMode"].set_position_index(2) # SEF
	Bus.set_value("ctl.hand_controller.pitch", 0.8)
	SimClock.advance(0.1)
	_rec._process(0.01)
	assert_true(rc["indicator_valid_at_pitch"])
	assert_string_contains(_row("A3"), "evidence: pass")


func test_a5_records_a_pinch_throw_of_suit_fans_1_that_latches_and_moves_the_fan_load() -> void:
	var lever: Node3D = _main._controls["CbSuitFan"]
	assert_true(lever.closed)
	for i in range(3):
		SimClock.advance(0.02)
		await get_tree().process_frame
	assert_true(Bus.get_value("elec.load.suit_fan.powered"), "the fan runs in orbit")
	var pinch := Grabber.new()
	pinch.kind = "pinch"
	pinch.side = "right"
	_main.add_child(pinch)
	autofree(pinch)
	pinch.global_position = lever.grab_point()
	pinch.update(true)
	assert_eq(pinch.held, lever, "the pinch takes the SUIT FANS 1 lever")
	# Down its own legend (the lever sits in an inverted row, rot_deg 180).
	pinch.global_position = lever.grab_point() - lever.global_basis.y * 0.012
	pinch.update(true)
	assert_false(lever.closed, "thrown OFF")
	for i in range(3):
		SimClock.advance(0.02)
		await get_tree().process_frame
	assert_true(bool(_rec.record["suit_fan_throw"]["load_changed"]), "the fan load followed the throw")
	assert_false(bool(_rec.record["suit_fan_throw"]["latched"]), "latching is judged on release")
	pinch.update(false)
	await get_tree().process_frame
	var sf: Dictionary = _rec.record["suit_fan_throw"]
	assert_eq(int(sf["throws"]), 1)
	assert_true(bool(sf["latched"]), "the lever stayed OFF after release")
	assert_eq(int(_rec.record["lever_throws"]), 1)
	assert_string_contains(_rec.markdown(), "| A5 | Pinch the SUIT FANS 1 lever")
	assert_string_contains(_rec.markdown(), "evidence: pass: 1 SUIT FANS 1 throws by pinch")


func test_write_produces_json_and_markdown() -> void:
	Bus.set_value("present.menu.visible", true)
	assert_true(bool(_rec.record["menu_opened"]))
	for by in ["tracked_palm", "button", "tracked_palm"]:
		Bus.set_value("present.menu.opened_by", by)
	assert_eq(_rec.record["menu_opened_by"], ["tracked_palm", "button"], "each opener listed once")
	var base := _rec.write()
	assert_true(FileAccess.file_exists(base + ".json"))
	assert_true(FileAccess.file_exists(base + ".md"))
	var d = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	assert_eq(d["rig"], "desktop")
	assert_true(d["frames"]["count"] > 0)
	var md := FileAccess.get_file_as_string(base + ".md")
	for row in ["| S1 |", "| S2 |", "| S3 |", "| S4 |", "| S5 |", "| S6 |",
		"| R1 |", "| R2 |", "| R3 |", "| R4 |",
		"| A1 |", "| A2 |", "| A3 |", "| A4 |", "| A5 |", "| A6 |", "| A7 |", "| A8 |", "| A9 |",
		"| C1 |", "| C2 |", "| C3 |", "| C4 |", "| C5 |", "| pacing |"]:
		assert_true(md.contains(row), row)
	assert_true(md.contains("opened by tracked_palm, button"), "S6 names what opened the menu")
	assert_eq(_rec.write(), "", "second write is a no-op")
	_remove_pair(base)


func test_recenter_measures_error_from_calibrated_eye_not_zero() -> void:
	var rig: Node3D = _rec.rig
	for height in [-0.15, 0.0, 0.05, 0.15]:
		_rec.record.recenters.clear()
		rig.height_offset = height
		rig.recenter()
		_rec._on_recenter(1)
		var measured: Dictionary = _rec.record.recenters.back()
		assert_almost_eq(float(measured.target_height_m), height, 1e-9)
		assert_almost_eq(float(measured.residual_m), 0.0, 1e-6)
		assert_string_contains(_rec.markdown(), "evidence: pass: 1 recenters, calibration residual 0.000 m")
	# An actual 5cm calibration error must still fail.
	var cam: Node3D = rig.get_node("Camera3D")
	cam.position.x += 0.05
	_rec._on_recenter(2)
	assert_almost_eq(float(_rec.record.recenters.back().residual_m), 0.05, 1e-6)
	assert_string_contains(_rec.markdown(), "evidence: FAIL: 2 recenters, calibration residual 0.050 m")


func test_xr_recenter_uses_calibrated_target_with_translated_and_rotated_tracking_pose() -> void:
	var rig: Node3D = load("res://scenes/player/xr_rig.tscn").instantiate()
	add_child_autofree(rig)
	await get_tree().process_frame
	_rec.rig = rig
	var cam: Node3D = rig.get_node("XRCamera3D")
	for height in [-0.15, 0.05, 0.15]:
		_rec.record.recenters.clear()
		cam.transform = Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.2, 1.6, 0.1))
		rig.height_offset = height
		rig.recenter()
		assert_eq(_rec.record.recenters.size(), 1)
		assert_almost_eq(float(_rec.record.recenters.back().residual_m), 0.0, 1e-6)
		assert_string_contains(_rec.markdown(), "evidence: pass: 1 recenters, calibration residual 0.000 m")


func test_touching_pilot_battery_cannot_satisfy_command_pilot_actuation() -> void:
	var control: ControlBase = _main._controls["MainBatt1"]
	control.set_position_index(0)
	var finger := Interactor.new()
	_main.add_child(finger)
	autofree(finger)
	finger.velocity = control.global_transform.basis * Vector3(0, 0.5, 0)
	control._on_area_entered(finger)
	assert_eq(Bus.get_value("player.last_touch_channel"), "ctl.elec.main_batt_1")
	assert_false(bool(_rec.record.ace_power.by_touch))


func test_grab_evidence_counts_grabs_and_held_deflection() -> void:
	Bus.set_value("player.grab_actuations", 1)
	Bus.set_value("player.hand_controller_grabbed", true)
	Bus.set_value("ctl.hand_controller.yaw", -0.7)
	_rec._process(0.016)
	Bus.set_value("player.hand_controller_grabbed", false)
	Bus.set_value("ctl.hand_controller.yaw", 0.9)
	_rec._process(0.016)
	assert_eq(int(_rec.record["grab"]["count"]), 1)
	assert_almost_eq(float(_rec.record["grab"]["max_held_deflection"]), 0.7, 1e-6,
		"only deflection while held counts")
	assert_string_contains(_rec.markdown(), "| A7 |")
	assert_string_contains(_rec.markdown(), "pass: 1 grabs, max held deflection 0.70")
