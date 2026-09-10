extends GutTest

const ATTITUDES := "res://reference/gemini4_stationkeeping_attitudes.csv"
const LEDGER := "res://reference/gemini4_stationkeeping_maneuvers.csv"
const ANOMALY := "res://reference/gemini4_oams_tca9_anomaly.json"

func _read_csv(path: String) -> Array[Dictionary]:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	var header := f.get_csv_line()
	var rows: Array[Dictionary] = []
	while not f.eof_reached():
		var cols := f.get_csv_line()
		if cols.is_empty() or (cols.size() == 1 and cols[0].strip_edges() == ""):
			continue
		if cols.size() < header.size():
			cols.resize(header.size())
		var row: Dictionary = {}
		for i in range(header.size()):
			row[header[i].strip_edges()] = cols[i].strip_edges()
		rows.append(row)
	return rows

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

func test_attitude_fixture_covers_all_71_ledger_rows_one_for_one() -> void:
	var attitudes := _read_csv(ATTITUDES)
	var ledger := _read_csv(LEDGER)
	assert_eq(attitudes.size(), 71)
	assert_eq(ledger.size(), 71)
	for i in range(71):
		assert_eq(attitudes[i]["row_id"], ledger[i]["row_id"], "row identity " + str(i + 1))
		assert_almost_eq(float(attitudes[i]["get_s"]), float(ledger[i]["get_s"]), 1e-6, attitudes[i]["row_id"])

func test_66_post_alignment_rows_are_numeric_reported_gimbals() -> void:
	var rows := _read_csv(ATTITUDES)
	var numeric := 0
	for row in rows:
		if row["attitude_kind"] == "reported_gimbals":
			numeric += 1
			assert_ne(row["pitch_deg"], "")
			assert_ne(row["yaw_deg"], "")
			assert_ne(row["roll_deg"], "")
	assert_eq(numeric, 66)
	for i in range(5):
		assert_ne(rows[i]["attitude_kind"], "reported_gimbals", "first five must not contain invented gimbals")

func test_ntrs_index_resolves_two_otherwise_mangled_table_values() -> void:
	var rows := _read_csv(ATTITUDES)
	assert_eq(rows[19]["row_id"], "GT4-SK-020")
	assert_almost_eq(float(rows[19]["pitch_deg"]), 261.56, 1e-9)
	assert_eq(rows[31]["row_id"], "GT4-SK-032")
	assert_almost_eq(float(rows[31]["roll_deg"]), 65.556, 1e-9)

func test_only_known_ntrs_vs_alternate_text_conflict_is_flagged() -> void:
	var rows := _read_csv(ATTITUDES)
	var conflicts: Array[Dictionary] = []
	for row in rows:
		if row["status"] == "source_text_conflict":
			conflicts.append(row)
	assert_eq(conflicts.size(), 1)
	assert_eq(conflicts[0]["row_id"], "GT4-SK-016")
	assert_almost_eq(float(conflicts[0]["yaw_deg"]), 350.58, 1e-9)
	assert_true(str(conflicts[0]["notes"]).contains("350.85"))

func test_tca9_known_failure_window_matches_mission_report_count() -> void:
	var d := _json(ANOMALY)
	assert_eq(d["facts"]["first_failed_command_row_id"], "GT4-SK-021")
	assert_eq(int(d["facts"]["condition_persisted_for_next_forward_thrust_maneuvers"]), 12)
	assert_eq(d["facts"]["next_12_row_ids"].size(), 12)
	assert_eq(d["facts"]["next_12_row_ids"][0], "GT4-SK-022")
	assert_eq(d["facts"]["next_12_row_ids"][11], "GT4-SK-033")
	assert_eq(d["facts"]["thirteenth_subsequent_firing_row_id"], "GT4-SK-034")
	assert_eq(d["facts"]["thirteenth_subsequent_firing_get"], "01:13:37.866")
	assert_false(bool(d["facts"]["recovery_proven"]))

func test_replay_policy_refuses_to_invent_exact_tca9_recovery() -> void:
	var d := _json(ANOMALY)
	assert_eq(d["replay_policy"]["known_failed_rows"].size(), 13)
	assert_eq(d["replay_policy"]["rows_from_13th_subsequent_through_end_of_stationkeeping"], "uncertain_intermittent_or_cg_shift")
	assert_true(str(d["replay_policy"]["default_behavior_after_gt4_sk_033"]).contains("Do not silently choose"))
	assert_false(bool(d["replay_policy"]["runtime_geometry_calibration_eligible"]))
