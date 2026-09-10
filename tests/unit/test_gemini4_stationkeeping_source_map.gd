extends GutTest

const MAP_PATH := "res://reference/gemini_oams_translation_fire_map.json"
const LEDGER_PATH := "res://reference/gemini4_stationkeeping_maneuvers.csv"

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

## JSON numbers parse as floats; compare the TCA lists as ints.
func _tcas(v: Array) -> Array:
	var out := []
	for x in v:
		out.append(int(x))
	return out

func test_nasa_cr_115313_locks_translation_tca_identities() -> void:
	var src := _json(MAP_PATH)
	var m: Dictionary = src["report_label_to_tca"]
	assert_eq(_tcas(m["Aft"]), [9, 10])
	assert_eq(_tcas(m["Forward"]), [11, 12])
	assert_eq(_tcas(m["Left"]), [13])
	assert_eq(_tcas(m["Right"]), [14])
	assert_eq(_tcas(m["Down"]), [15])
	assert_eq(_tcas(m["Up"]), [16])
	assert_eq(src["source"]["document_id"], "19720007192")
	assert_true(str(src["source"]["locator"]).contains("Table VII"))

func test_every_gemini_iv_stationkeeping_component_has_a_historical_tca_map() -> void:
	var src := _json(MAP_PATH)
	var m: Dictionary = src["report_label_to_tca"]
	var f := FileAccess.open(LEDGER_PATH, FileAccess.READ)
	assert_not_null(f, "open stationkeeping ledger")
	var lines := f.get_as_text().strip_edges().split("\n", false)
	assert_eq(lines.size() - 1, 71, "Mission Report Table 4-IV maneuver rows")
	var component_burns := 0
	for i in range(1, lines.size()):
		var cols := lines[i].strip_edges().split(",", false)
		assert_true(cols.size() >= 6, "ledger row has expected columns: " + lines[i])
		var labels := str(cols[3]).split("|", false)
		for label in labels:
			assert_true(m.has(label), "source label maps to a historical OAMS TCA: " + label)
		component_burns += int(cols[5])
	assert_eq(component_burns, 74, "Table 4-V component-burn aggregate")

func test_stationkeeping_runtime_remains_gated_on_gimbal_kinematics() -> void:
	var src := _json(MAP_PATH)
	var sk: Dictionary = src["gemini_iv_stationkeeping"]
	assert_eq(sk["mapping_status"], "resolved")
	assert_eq(sk["attitude_transform_status"], "resolved_for_post_alignment_rows")
	assert_true(bool(sk["source_replay_plan_eligible"]))
	assert_false(bool(sk["free_dynamics_historical_validation_eligible"]), "free-dynamics validation still gated")
	assert_true(str(sk["validation_gate"]).contains("without re-imposing"))
	assert_true(str(sk["attitude_source"]).contains("66 of the 71"))
