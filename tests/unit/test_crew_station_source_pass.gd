extends GutTest

const PASS := "res://reference/incoming/sc4/crew_station_source_pass.json"
const PASS_MD := "res://reference/incoming/sc4/crew_station_source_pass.md"
const SHEET := "res://reference/datum_sheet.md"


func _json() -> Dictionary:
	var f := FileAccess.open(PASS, FileAccess.READ)
	assert_not_null(f, "open crew-station source pass")
	return JSON.parse_string(f.get_as_text())


func _text(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return f.get_as_text()


func test_report_8635_still_unacquired() -> void:
	var d := _json()
	assert_false(bool(d["report_8635"]["fulltext_acquired"]))


func test_m1c_geometry_gates_remain_closed() -> void:
	var g: Dictionary = _json()["m1c_m3c_gate"]
	assert_true(bool(g["seat_orientation_eligible"]))
	assert_false(bool(g["seat_structural_reference_point_eligible"]))
	assert_false(bool(g["command_pilot_design_eye_point_eligible"]))
	assert_false(bool(g["primary_panel_planes_eligible"]))
	assert_false(bool(g["hatch_window_envelope_eligible"]))
	assert_false(bool(g["quantitative_overlay_eligible"]))
	assert_false(bool(g["existing_seat_back_angle_promotable_from_this_source"]))


func test_tn_d_4031_fixture_angles_are_rejected() -> void:
	var rejected: Array = _json()["explicitly_rejected"]
	var found := false
	for row in rejected:
		if str(row["item"]).begins_with("Seat back angle from TN D-4031"):
			found = true
			assert_true(str(row["printed_values"]).contains("34"))
			assert_false(bool(row["promotes_runtime"]))
	assert_true(found, "TN D-4031 fixture rejection recorded")


func test_cabin_section_length_corroborates_drawing() -> void:
	var found := false
	for row in _json()["extracted"]:
		if str(row["item"]).begins_with("Cabin section length"):
			found = true
			assert_eq(str(row["value"]), "70.53 in")
			assert_false(bool(row["promotes_runtime"]))
	assert_true(found)


func test_copilot_pane_thickness_is_not_window_clear_opening() -> void:
	var found := false
	for row in _json()["extracted"]:
		if str(row["item"]).begins_with("Copilot inner window pane"):
			found = true
			assert_true(str(row["notes"]).contains("window_size"))
			assert_false(bool(row["promotes_runtime"]))
	assert_true(found)


func test_pass_ledger_and_blocked_datum_rows() -> void:
	var md := _text(PASS_MD)
	assert_true(md.contains("2026-09-11 crew-station source pass"))
	var text := _text(SHEET)
	assert_true(text.contains("| Design eye point, command pilot, relative to seat reference | TBD |"))
	assert_true(text.contains("| Seat back angle | TBD |"))
	assert_true(text.contains("| Distance eye point to centre panel plane | TBD |"))
	assert_true(text.contains("| Centre panel tilt from vertical | TBD |"))
	assert_true(text.contains("| Left/right panel tilt and toe-in | TBD |"))
	assert_true(text.contains("| Hatch window, clear opening | TBD |"))
