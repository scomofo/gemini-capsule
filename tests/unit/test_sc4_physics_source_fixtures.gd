extends GutTest

const RETRO_FIXTURE := "res://reference/te385_retro_motor.json"
const ACE_FIXTURE := "res://reference/gemini_ace_rate_command.json"
const RETRO_RUNTIME := "res://assets/data/spacecraft/retro.json"
const ENTRY_PROC := "res://assets/data/missions/gemini_4/procedures/entry_zero_lift_manual.json"

func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, "open " + path)
	return JSON.parse_string(f.get_as_text())

func test_te385_runtime_uses_source_backed_nominal_thrust_and_representative_burn() -> void:
	var src := _json(RETRO_FIXTURE)
	var rt := _json(RETRO_RUNTIME)
	assert_almost_eq(float(src["runtime_policy"]["thrust_lbf"]), 2500.0, 1e-9)
	assert_almost_eq(float(src["sources"][0]["values"]["nominal_thrust_lbf"]), 2500.0, 1e-9)
	assert_almost_eq(float(src["sources"][1]["values"]["thrust_lbf"]), 2580.0, 1e-9)
	assert_eq(src["sources"][1]["values"]["burn_duration_s_range"], [5.4, 5.7])
	var expected_n := 2500.0 * Units.LBF_IN_N
	for m in rt["motors"]:
		assert_almost_eq(float(m["thrust_n"]), expected_n, 1e-6, m["id"] + " TE-385 nominal thrust")
		assert_almost_eq(float(m["burn_s"]), 5.5, 1e-9, m["id"] + " representative burn")
		assert_eq(m["thrust_status"], "sourced_nominal")
	assert_eq(rt["burn_duration_s_range"], [5.4, 5.7])
	assert_eq(rt["burn_duration_runtime_status"], "sourced_representative")
	assert_true(str(rt["_isp_note"]).contains("[estimated]"), "Isp remains explicit calibration debt")

func test_sc4_roll_command_fraction_follows_sedr_linear_rate_command_law() -> void:
	var ace := _json(ACE_FIXTURE)
	var proc := _json(ENTRY_PROC)
	assert_almost_eq(float(ace["law"]["full_scale_rate_deg_s"]["roll"]), 15.0, 1e-9)
	assert_almost_eq(float(ace["law"]["full_scale_rate_deg_s"]["pitch"]), 10.0, 1e-9)
	assert_almost_eq(float(ace["law"]["full_scale_rate_deg_s"]["yaw"]), 10.0, 1e-9)
	var want := float(ace["gemini_iv_flown_mapping"]["normalized_electronic_command_fraction"])
	var found := false
	for step in proc["steps"]:
		if step.get("action", "") == "set_hand_controller" and step.has("roll") and absf(float(step["roll"])) > 0.01:
			assert_almost_eq(float(step["roll"]), want, 1e-9)
			found = true
	assert_true(found, "flown-entry procedure contains the sourced/derived roll command fraction")

func test_aero_manifest_keeps_numeric_runtime_migration_gated() -> void:
	var aero := _json("res://reference/gemini_entry_aero_sources.json")
	assert_eq(aero["sources"][0]["id"], "NASA-TMX-58100")
	assert_eq(aero["sources"][0]["priority"], 1)
	assert_true(str(aero["runtime_disposition"]).contains("Do not replace"))
	assert_true(aero["required_extraction"]["minimum_table_axes"].has("Mach"))
	assert_true(aero["required_extraction"]["minimum_table_axes"].has("L_over_D"))
