## The headset-gate evidence recorder runs on the desktop rig too, so the
## record format and the objective-row logic are checked here without
## hardware: a far-field (scripted) ACE POWER flip is recorded as not by
## touch, a fingertip crossing is, RATE CMD stick response is measured, the
## desktop rig is reported as such, and the Markdown tables are written.
extends GutTest

const MAIN := preload("res://scenes/main.tscn")
const OUT := "user://vr_acceptance_test"

var _main: Node
var _rec: VrAcceptanceRecorder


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
	assert_eq(int(_rec.record["reference_space"]), 1, "LOCAL reference space configured")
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
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base + ".json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base + ".md"))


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
