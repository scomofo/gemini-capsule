## Locks mission-specific Gemini IV facts that have direct primary-source
## locators. These are data/provenance regressions, not claims that every
## dependent physical model is historically validated.
extends GutTest


func test_gemini_iv_retrofire_and_zero_lift_reference_values() -> void:
	var m := Mission.load_default()
	# data_version 6: launch-vehicle separation now follows the crew SEP SPCFT
	# command after SECO, per SEDR 300 IV 4-53, instead of an automatic event.
	# Retro/landing command semantics introduced in version 5 remain intact.
	assert_eq(int(m.data["data_version"]), 6)
	assert_almost_eq(float(m.data["retrofire_get_s"]), 351600.7, 1e-6, "actual retrofire GET 97:40:00.7")
	var events: Dictionary = m.data["phases"]["retrofire"]["events"]
	assert_almost_eq(float(events["retro_1"]), 0.0, 1e-9)
	assert_almost_eq(float(events["retro_3"]), 5.5, 1e-9, "motor 3 was second")
	assert_almost_eq(float(events["retro_2"]), 10.7, 1e-9, "motor 2 was third")
	assert_almost_eq(float(events["retro_4"]), 16.5, 1e-9)
	# sep_retro is no longer a timed event: data_version 5 latches it on
	# seq.cmd.sep_retro so the crew commands it. The flown 46.3 s stays a
	# guarded number rather than prose, because it is still the historical
	# comparison target the phase note says it is.
	assert_eq(m.data["phases"]["retrofire"]["events_on_control"]["sep_retro"], "seq.cmd.sep_retro")
	var retro_flown: Dictionary = m.data["retrofire_flown"]
	assert_almost_eq(float(retro_flown["sep_retro_s"]), 46.3, 1e-9)
	assert_almost_eq(float(retro_flown["motor_1_get_s"]), 351600.7, 1e-6)
	assert_eq(retro_flown["source"], "MR")
	assert_false(str(retro_flown["locator"]).contains("TODO"))
	var flown: Dictionary = m.data["reentry_flown"]
	assert_almost_eq(float(flown["roll_rate_deg_s"]), -6.5, 1e-9)
	assert_almost_eq(float(flown["roll_start_get_s"]), 351772.5, 1e-6)
	assert_almost_eq(float(flown["roll_start_alt_ft"]), 400000.0, 1e-9)
	assert_almost_eq(float(flown["roll_end_alt_ft"]), 100000.0, 1e-9)
	assert_eq(flown["source"], "MR")
	assert_false(str(flown["locator"]).contains("TODO"))


func test_gemini_iv_rcs_table_5_1_viii_is_transcribed_as_reference_data() -> void:
	var f := FileAccess.open("res://assets/data/spacecraft/thruster_flight_cases.json", FileAccess.READ)
	assert_not_null(f)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	var c: Dictionary = {}
	for item in data["cases"]:
		if item["id"] == "THR-SC4-02":
			c = item
			break
	assert_false(c.is_empty())
	assert_eq(c["status"], "sourced")
	assert_eq(c["condition"], "orbit", "checkout at GET 96:35:40 with the adapter attached")
	var table: Array = c["report_table_rows"]
	assert_eq(table.size(), 5)
	var expected := [
		["B", [5, 6], [2.1, -0.8, 0.02]],
		["A", [5, 6], [3.9, 0.13, 0.0]],
		["B", [1, 2], [-3.7, -0.16, 0.03]],
		["A", [1, 2], [-3.6, -0.18, 0.0]],
		["A+B", [5, 6], [5.3, -0.65, -0.45]],
	]
	for i in range(expected.size()):
		assert_eq(table[i]["ring"], expected[i][0])
		# JSON numbers parse as floats; compare TCA numbers as ints.
		var tcas: Array = []
		for t in table[i]["tca"]:
			tcas.append(int(t))
		assert_eq(tcas, expected[i][1])
		var got: Array = table[i]["expected_deg_s2"]
		var want: Array = expected[i][2]
		for axis in range(3):
			assert_almost_eq(float(got[axis]), float(want[axis]), 1e-9, "Table 5.1-VIII row %d axis %d" % [i, axis])
