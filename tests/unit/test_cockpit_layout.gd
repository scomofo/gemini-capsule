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
	assert_true(joined.contains("role must be"), "expected error: role vocabulary")
	assert_true(joined.contains("spec_id of its own"), "expected error: proxy without spec row")
	assert_eq(layout.errors.size(), 12)


func test_channel_wildcards() -> void:
	var layout := CockpitLayout.new()
	layout.load_channels(CockpitLayout.CHANNELS_PATH)
	assert_true(layout.channel_known("prop.thruster.oams_5.cmd"))
	assert_false(layout.channel_known("prop.thruster.oams_5.bogus"))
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
	assert_eq(made["AttControl"].positions, 7)
	assert_eq(made["AttControl"].labels, PackedStringArray(["DIRECT", "PULSE", "RATE CMD", "RE-ENT RATE CMD", "RE-ENT", "HORIZ SCAN", "PLATFORM"]))
	assert_true(made["FdaiOffFlag"].inverted)
	assert_almost_eq(made["PitchRate"].min_value, -10.0, 1e-9)
	assert_eq(made["MeterSel"].positions, 15)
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


func test_inventory_roles_and_completeness_report() -> void:
	# SC4_PANEL_EVIDENCE.md reconciliation: proxies and helpers never count.
	var layout := CockpitLayout.load_default()
	assert_true(layout.validate(CabinDatum.new()))
	var by_id := {}
	for r in layout.rows:
		by_id[r["id"]] = r["role"]
	assert_eq(by_id["PitchRate"], "proxy", "round pitch-rate gauge stands in for the L_ARI cross-pointer")
	assert_eq(by_id["CabinLights"], "proxy", "toggle stands in for the 0-100 lighting control")
	assert_eq(by_id["AcePowerLamp"], "dev")
	assert_eq(by_id["LampTest"], "dev")
	assert_eq(by_id["MainBatt1"], "untraced", "battery switch grouping is not sourced")
	assert_eq(by_id["CbAce"], "untraced", "breaker bank has no SC-4 schedule")
	assert_eq(by_id["AltitudeFt"], "historical", "altitude is now the L_ALT round gauge in feet")
	assert_eq(by_id["OamsQty"], "historical", "OAMS quantity is now 0-100 %")
	var rep := layout.coverage()
	gut.p("inventory completeness: %d/%d spec rows historical, %d proxied, %d missing; %d untraced, %d dev rows" % [
		rep["historical"].size(), rep["spec_total"], rep["proxy"].size(), rep["missing"].size(), rep["untraced"], rep["dev"]])
	assert_true(rep["proxy"].has("L_ARI"))
	assert_false(rep["historical"].has("L_ARI"), "a proxied spec row is not complete")
	assert_true(rep["historical"].has("L_FDAI"))
	assert_true(rep["missing"].has("C_MDIU"), "the MDIU has no row at all")
	for sid in ["L_GET", "L_EVT_TIMER", "C_COMP_MODE", "C_START_COMP"]:
		assert_true(rep["historical"].has(sid), sid + " is realised")
	assert_eq(rep["historical"].size() + rep["proxy"].size() + rep["missing"].size(), rep["spec_total"])


func test_horiz_scan_detent_exists_but_is_not_implemented() -> void:
	SimClock.reset()
	var ace = load("res://src/systems/ace.gd").new()
	add_child_autofree(ace)
	Bus.set_value("elec.load.ace.powered", true)
	Bus.set_value("ctl.ace.mode", ace.Mode.HORIZ_SCAN)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(0.1)
	assert_false(Bus.get_value("ace.mode_implemented"))
	assert_false(Bus.get_value("ace.active"), "no control law: the ACE fires nothing in HORIZ SCAN")
	Bus.set_value("ctl.ace.mode", ace.Mode.PLATFORM)
	SimClock.advance(0.1)
	assert_true(Bus.get_value("ace.mode_implemented"))


func test_clock_displays_get_and_event_timer() -> void:
	SimClock.reset()
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	var made := layout.build(cabin)
	var get_clock = made["GetClock"]
	var timer = made["EventTimer"]
	assert_eq(get_clock.format_seconds(350849.0, "hhh:mm:ss"), "097:27:29", "Gemini IV retrofire GET")
	assert_eq(timer.format_seconds(1509.0, "mm:ss"), "25:09")
	Bus.set_value("elec.bus.main.volts", 28.0)
	SimClock.get_seconds = 3661.0
	SimClock.advance(0.02)
	assert_eq(get_clock.text(), "001:01:01", "GET is published by the clock each step")
	Bus.set_value("elec.bus.main.volts", 0.0)
	assert_eq(get_clock.text(), "---:--:--", "blank when unpowered")


func test_event_timer_thumbwheels_and_computer_mode_selector() -> void:
	SimClock.reset()
	var timer: Node = load("res://src/systems/event_timer.gd").new()
	add_child_autofree(timer)
	var guid: Node = load("res://src/systems/guidance.gd").new()
	add_child_autofree(guid)
	# Thumbwheels 2 min + 30 s, count down.
	Bus.set_value("ctl.timer.set_min", 2)
	Bus.set_value("ctl.timer.set_sec10", 3)
	Bus.set_value("ctl.timer.count_down", 1)
	Bus.set_value("ctl.timer.reset", true)
	SimClock.advance(0.02)
	Bus.set_value("ctl.timer.reset", false)
	assert_almost_eq(Bus.get_value("time.event_timer_s"), 150.0, 1e-9)
	# COMPUTER MODE detents publish their label; START COMP latches only when powered.
	Bus.set_value("ctl.comp.mode", 4)
	Bus.set_value("ctl.comp.start", true)
	SimClock.advance(0.02)
	assert_eq(Bus.get_value("guid.comp.mode"), "RE-ENT")
	assert_false(Bus.get_value("guid.comp.running"), "computer unpowered")
	assert_false(Bus.get_value("guid.comp.mode_implemented"))
	Bus.set_value("ctl.comp.start", false)
	SimClock.advance(0.02)
	Bus.set_value("elec.load.computer.powered", true)
	Bus.set_value("ctl.comp.start", true)
	SimClock.advance(0.02)
	assert_true(Bus.get_value("guid.comp.running"))
	Bus.set_value("elec.load.computer.powered", false)
	SimClock.advance(0.02)
	assert_false(Bus.get_value("guid.comp.running"), "drops when power is lost")
