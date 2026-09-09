## M3B: the cockpit is generated from controls.csv; malformed rows fail.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()


func test_shipped_layout_validates_clean() -> void:
	var layout := CockpitLayout.load_default()
	assert_gt(layout.rows.size(), 10)
	assert_gt(layout.spec_ids.size(), 20, "spec ids parsed from COCKPIT_SPEC.md")
	var ok := layout.validate(CabinDatum.new())
	for e in layout.errors:
		gut.p(e)
	assert_true(ok, "controls.csv has validation errors")


func test_bad_rows_are_each_reported() -> void:
	var layout := CockpitLayout.new()
	layout.load_channels(CockpitLayout.CHANNELS_PATH)
	layout.load_spec_ids(CockpitLayout.SPEC_PATH)
	layout.load_controls("res://tests/fixtures/bad_controls.csv")
	assert_false(layout.validate(CabinDatum.new()))
	var joined := "\n".join(layout.errors)
	for expected in ["duplicate id", "unknown panel 'NoSuchPanel'", "unknown type 'lever'",
			"channel 'ctl.nope.missing' not in channels.csv", "outside LeftSwitchPanel",
			"has no property 'no_such_prop'", "confidence must be", "spec_id 'NOT_A_SPEC_ID' not found",
			"status must be", "spacecraft applicability is required"]:
		assert_true(joined.contains(expected), "expected error: " + expected)
	assert_eq(layout.errors.size(), 10)


func test_channel_wildcards() -> void:
	var layout := CockpitLayout.new()
	layout.load_channels(CockpitLayout.CHANNELS_PATH)
	assert_true(layout.channel_known("prop.thruster.oams_pitch_up.cmd"))
	assert_false(layout.channel_known("prop.thruster.oams_pitch_up.bogus"))
	assert_false(layout.channel_known("prop.thruster.cmd"))


func test_build_round_trips_row_to_node_to_bus() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	assert_true(layout.validate(cabin.datum))
	var made := layout.build(cabin)
	assert_eq(made.size(), layout.rows.size())
	for r in layout.rows:
		var node: Node3D = made[r["id"]]
		assert_eq(node.get_parent().name, r["panel"], r["id"])
		assert_almost_eq(node.position.x, float(r["x_mm"]) / 1000.0, 1e-6)
		assert_almost_eq(node.position.y, float(r["y_mm"]) / 1000.0, 1e-6)
		assert_eq(node.get("channel"), r["channel"], r["id"])
		assert_eq(node.get_meta("cockpit_id"), r["id"])
		if CockpitLayout.TYPES[r["type"]]["kind"] == "control":
			assert_true(Bus.has_channel(r["channel"]), "%s published its initial state" % r["id"])
	# Params were applied with the right types.
	assert_eq(made["AttControl"].positions, 6)
	assert_eq(made["AttControl"].labels, PackedStringArray(["DIRECT", "PULSE", "RATE CMD", "RE-ENT RATE CMD", "RE-ENT", "PLATFORM"]))
	assert_true(made["FdaiOffFlag"].inverted)
	assert_almost_eq(made["PitchRate"].min_value, -10.0, 1e-9)
	assert_eq(made["MeterSel"].positions, 5)
	# Actuating a generated control reaches the bus.
	made["AttControl"].actuate(1)
	assert_eq(Bus.get_value("ctl.ace.mode"), 1)
	# Lettering exists for controls and gauges, not lamps.
	assert_not_null(cabin.panel_node("LeftSwitchPanel").get_node_or_null("MainBatt1Label"))
	assert_null(cabin.panel_node("LeftSwitchPanel").get_node_or_null("MainBusLampLabel"))


func test_every_runtime_bus_channel_is_registered() -> void:
	SimClock.reset()
	var layout := CockpitLayout.new()
	layout.load_channels(CockpitLayout.CHANNELS_PATH)
	add_child_autofree(preload("res://src/systems/electrical.gd").new())
	var dyn := Dynamics.new()
	add_child_autofree(dyn)
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(dyn)
	add_child_autofree(preload("res://src/systems/ace.gd").new())
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.ace.power", 1)
	SimClock.advance(0.1)
	var unknown := []
	for c in Bus.channels():
		if not layout.channel_known(c):
			unknown.append(c)
	assert_eq(unknown, [], "unregistered channels: %s" % [unknown])
