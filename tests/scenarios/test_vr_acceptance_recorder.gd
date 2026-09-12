## The headset-gate evidence recorder runs on the desktop rig too, so the
## record format and the objective-row logic are checked here without
## hardware: a far-field (scripted) MAIN BATT 1 flip is recorded as not by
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


func test_desktop_rig_records_s1_fail_and_scripted_batt_not_by_touch() -> void:
	assert_eq(_rec.record["rig"], "desktop")
	assert_eq(int(_rec.record["reference_space"]), 1, "LOCAL reference space configured")
	# The scripted flip is performed here rather than leaned on as a side
	# effect of the orbit start. mission.json's orbit_start_controls follow
	# the SC-4 adapter-module topology (SEDR 300 V 5-7/5-11): the Main Bus is
	# carried by SECT 1/2 PWR+CNTL and the stack controls, and the four
	# re-entry MAIN BATTERIES stay conserved until retro preparation. A test
	# of the recorder should not depend on a battery being on at orbit start,
	# because historically it is not.
	var scripted: ControlBase = _main._controls["MainBatt1"]
	scripted.set_position_index(1)
	await get_tree().process_frame
	assert_gte(float(_rec.record["main_batt_1"]["on_at_s"]), 0.0)
	assert_false(bool(_rec.record["main_batt_1"]["by_touch"]))
	var md := _rec.markdown()
	assert_true(md.contains("| S1 |") and md.contains("evidence: FAIL (`player.rig` = desktop)"))
	assert_true(md.contains("NOT by touch"))


func test_fingertip_crossing_counts_as_touch() -> void:
	var batt: ControlBase = _main._controls["MainBatt1"]
	batt.set_position_index(0)
	assert_eq(int(Bus.get_value("player.touch_actuations", 0)), 0)
	# A fingertip interactor moving up through the lever.
	var finger := Interactor.new()
	_main.add_child(finger)
	autofree(finger)
	finger.global_position = batt.global_position
	finger.velocity = batt.global_transform.basis * Vector3(0, 0.5, 0)
	batt._on_area_entered(finger)
	assert_eq(int(Bus.get_value("player.touch_actuations", 0)), 1)
	assert_eq(Bus.get_value("player.last_touch_channel"), "ctl.elec.main_batt_1")
	assert_eq(batt.position_index, 1)
	assert_true(bool(_rec.record["main_batt_1"]["by_touch"]), "flip after a crossing is recorded as touch")


func test_rate_cmd_stick_response_is_measured() -> void:
	assert_eq(_main._controls["AttControl"].position_index, 2, "RATE CMD from the orbit start")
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


func test_write_produces_json_and_markdown() -> void:
	Bus.set_value("present.menu.visible", true)
	assert_true(bool(_rec.record["menu_opened"]))
	var base := _rec.write()
	assert_true(FileAccess.file_exists(base + ".json"))
	assert_true(FileAccess.file_exists(base + ".md"))
	var d = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	assert_eq(d["rig"], "desktop")
	assert_true(d["frames"]["count"] > 0)
	var md := FileAccess.get_file_as_string(base + ".md")
	for row in ["| S1 |", "| S5 |", "| S6 |", "| A1 |", "| A4 |", "| pacing |"]:
		assert_true(md.contains(row), row)
	assert_eq(_rec.write(), "", "second write is a no-op")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base + ".json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base + ".md"))
