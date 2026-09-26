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
			"channel 'ctl.nope.missing' not in channels.csv", "outside LeftCircuitBreakerPanel",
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
	assert_eq(made["AttControl"].positions, 7)
	# SEDR 300 Fig. 3-5 sheet 3: clockwise from lower left, 45 deg apart, the
	# knob drawn at PULSE straight up. The 7th detent is drawn PARA; PLATFORM
	# is kept there by owner decision. Channel values keep ACE's mode order.
	assert_eq(made["AttControl"].labels, PackedStringArray(["HORIZ SCAN", "RATE CMD", "DIRECT", "PULSE", "RE-ENT RATE CMD", "RE-ENT", "PLATFORM"]))
	assert_eq(made["AttControl"].values, PackedInt32Array([5, 2, 0, 1, 3, 4, 6]))
	assert_eq(made["AttControl"].labels[made["AttControl"].position_index], "DIRECT", "starts in DIRECT")
	# ace.gd: 0 DIRECT, 1 PULSE, 2 RATE CMD, 3 RE-ENT RATE CMD, 4 RE-ENT, 5 HORIZ SCAN, 6 PLATFORM
	var mode_of := {"DIRECT": 0, "PULSE": 1, "RATE CMD": 2, "RE-ENT RATE CMD": 3, "RE-ENT": 4, "HORIZ SCAN": 5, "PLATFORM": 6}
	for i in 7:
		made["AttControl"].set_position_index(i)
		assert_eq(Bus.get_value("ctl.ace.mode"), mode_of[made["AttControl"].labels[i]],
			"detent %d publishes the ACE mode it is labelled" % i)
	made["AttControl"].set_position_index(made["AttControl"].labels.find("PULSE"))
	assert_almost_eq(made["AttControl"].knob_angle_deg(), 0.0, 1e-4, "PULSE straight up, as drawn")
	made["AttControl"].set_position_index(0)
	assert_almost_eq(made["AttControl"].knob_angle_deg(), -135.0, 1e-4, "HORIZ SCAN at lower left")
	made["AttControl"].set_position_index(made["AttControl"].labels.find("DIRECT"))
	assert_eq(made["AttControl"].get_parent().name, "Pedestal", "FAM IV 4-22 places ATT CONTROL on pedestal")
	assert_eq(made["MainBatt1"].get_parent().name, "RightCircuitBreakerPanel", "FAM V 5-7 places MAIN BATTERIES with right switch/CB controls, on the one drawn plate")
	assert_eq(made["SepOamsLine"].get_parent().name, "CentreInstrumentPanel", "Sequence Panel is on left side of Center Panel")
	assert_eq(made["SepOamsLine"].state_channel, "seq.ind.sep_oams")
	assert_eq(made["MainBatt1"].labels, PackedStringArray(["TEST", "OFF", "ON"]))
	assert_eq(made["SquibBatt1"].labels, PackedStringArray(["UMB", "OFF", "ON"]))
	assert_true(made["FdaiOffFlag"].inverted)
	assert_false(made.has("PitchRate"), "S/C 4 has no separate rate gauge; rates are on the FDAI needles")
	assert_eq(made["FdiModeCmd"].labels, PackedStringArray(["RATE", "MIX", "ATT"]))
	assert_eq(made["FdiRefPlt"].labels, PackedStringArray(["RDR", "PLAT", "CMP"]))
	assert_eq(made["FdaiPilot"].needle_prefix, "guid.fdi.plt")
	assert_eq(made["MeterSel"].positions, 11)
	# SEDR sheet 3: separate voltmeter and ammeter selectors, full-circle dials.
	assert_eq(made["MeterSel"].labels[made["MeterSel"].position_index], "M", "voltmeter starts on the main bus")
	assert_eq(Bus.get_value("ctl.elec.meter_sel"), 0)
	assert_eq(made["AmpSel"].positions, 7)
	assert_eq(made["AmpSel"].labels[made["AmpSel"].position_index], "BT")
	assert_eq(Bus.get_value("ctl.elec.amp_sel"), 4, "BT is meter position 4")
	made["AttControl"].actuate(1)
	assert_eq(Bus.get_value("ctl.ace.mode"), 1)
	assert_not_null(cabin.panel_node("RightCircuitBreakerPanel").get_node_or_null("MainBatt1Label"))
	assert_null(cabin.panel_node("CentreInstrumentPanel").get_node_or_null("BtryPwrLabel"), "display-only telelight carries face legend, no external Label3D")


func test_every_runtime_bus_channel_is_registered() -> void:
	SimClock.reset()
	var layout := CockpitLayout.new()
	layout.load_channels(CockpitLayout.CHANNELS_PATH)
	add_child_autofree(preload("res://src/systems/electrical.gd").new())
	add_child_autofree(preload("res://src/systems/sequence_control.gd").new())
	var dyn := Dynamics.new()
	add_child_autofree(dyn)
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(dyn)
	add_child_autofree(preload("res://src/systems/ace.gd").new())
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.ctlpwr.oams", 1)
	SimClock.advance(0.1)
	var unknown := []
	for c in Bus.channels():
		if not layout.channel_known(c):
			unknown.append(c)
	assert_eq(unknown, [], "unregistered channels: %s" % [unknown])


func test_inventory_roles_and_completeness_report() -> void:
	var layout := CockpitLayout.load_default()
	assert_true(layout.validate(CabinDatum.new()))
	var by_id := {}
	for r in layout.rows:
		by_id[r["id"]] = r["role"]
	assert_eq(by_id["CabinLights"], "historical", "the overhead CTR LIGHT WHT/OFF/RED switch")
	assert_eq(by_id["UhfSel"], "historical", "UHF is the drawn NO.1/OFF/NO.2 toggle")
	assert_eq(by_id["AbortHandle"], "historical", "the S/C 3/4 gated abort handle of SEDR Fig. 4-1")
	assert_eq(by_id["MainBatt1"], "historical", "OFF/ON/TEST main-battery control is source-backed")
	assert_eq(by_id["Sect1Pwr"], "historical", "SC-4 adapter batteries use section/stack control topology")
	assert_eq(by_id["SepOamsLine"], "historical", "sequence telelight/switch source-backed")
	# Traced from SEDR 300 Fig. 3-5 sheets 3-4 to their drawn controls.
	assert_eq(by_id["PlatformMode"], "historical", "the drawn seven-position PLATFORM selector")
	for id in ["AttIndCmd", "CbUhf1", "CbUhf2", "AttIndPlt", "AcPower", "CbAce", "CbCabinLights", "CbSuitFan"]:
		assert_eq(by_id[id], "historical", id + " at its drawn side-panel or overhead position")
	for id in by_id:
		assert_true(by_id[id] in ["historical", "dev"], id + " is neither a proxy nor untraced any more (%s)" % by_id[id])
	for id in ["CbComputer", "CbInstr", "CbSequencer"]:
		assert_false(by_id.has(id), id + " retired: no SC-4 breaker is drawn for it")
	for id in ["BankMode", "BlackoutLamp"]:
		assert_false(by_id.has(id), id + " retired: nothing is drawn at its LeftConsole spot")
	assert_eq(by_id["CbEventTimer"], "historical", "CB8-14 on its drawn second-row switch")
	assert_eq(by_id["AltitudeFt"], "historical")
	assert_eq(by_id["OamsQty"], "historical")
	var rep := layout.coverage()
	gut.p("inventory completeness: %d/%d spec rows historical, %d proxied, %d missing; %d untraced, %d dev rows" % [
		rep["historical"].size(), rep["spec_total"], rep["proxy"].size(), rep["missing"].size(), rep["untraced"], rep["dev"]])
	for sid in ["L_FDI_REF", "L_FDI_MODE"]:
		assert_true(rep["historical"].has(sid), sid + " is the drawn FDI switch")
	assert_true(rep["historical"].has("L_CABIN_LIGHTS"), "CTR LIGHT is the drawn switch")
	assert_true(rep["historical"].has("R_MAIN_BATTERIES"))
	assert_true(rep["historical"].has("C_SEP_OAMS"))
	assert_true(rep["historical"].has("P_LDG_ATT"))
	assert_true(rep["missing"].has("C_MDIU"), "MDIU still has no runtime row")
	assert_true(rep["missing"].has("L_EJECT_D_RING"), "seat D-ring remains a separate missing mechanical control")
	for sid in ["L_GET", "L_EVT_TIMER", "C_COMP_MODE", "C_START_COMP"]:
		assert_true(rep["historical"].has(sid), sid + " is realised")
	assert_eq(rep["historical"].size() + rep["proxy"].size() + rep["missing"].size(), rep["spec_total"])
	assert_eq(rep["dev"], 0, "no development helper rows remain")
	for sid in ["C_JETT_FAIRING", "L_SEC_GUIDANCE", "C_OAMS_REG"]:
		assert_true(rep["historical"].has(sid), sid + " is drawn")


func test_hinged_covers_and_drawn_guarded_controls() -> void:
	var layout := CockpitLayout.load_default()
	var by_id := {}
	for r in layout.rows:
		by_id[r["id"]] = r
	for id in ["HiAltDrogue", "Para", "LandingAtt", "ParaJett", "ManFireRetro", "JettFairing"]:
		assert_eq(CockpitLayout.parse_params(by_id[id]["params"]).get("guarded"), "true", id + " has a hinged cover")
	assert_eq(CockpitLayout.parse_params(by_id["SecGuidance"]["params"]).get("guarded"), "true")
	assert_eq(CockpitLayout.parse_params(by_id["OamsReg"]["params"]).get("channel_guard"), "true")
	for id in ["SecGuidance", "JettFairing", "OamsReg"]:
		assert_true(by_id[id]["source"].contains("channel only") or by_id[id]["source"].contains("inert"),
			id + " says plainly that nothing acts on it")


func test_overhead_breakers_are_lever_switch_breakers() -> void:
	# Sheet 4 draws every overhead head as a lever switch/breaker. Up relative
	# to the head's own legend is closed, so the inverted rows 0-2 turn 180.
	var layout := CockpitLayout.load_default()
	assert_true(layout.validate(CabinDatum.new()), str(layout.errors))
	var inverted := ["CbDcdcConv", "CbAttIndLights", "CbCabinFan", "CbCabinLights", "CbSuitFan", "CbSuitFan2", "CbSeqFeed16"]
	var overhead := 0
	for r in layout.rows:
		if r["panel"] != "OverheadPanel" or not r["id"].begins_with("Cb"):
			continue
		overhead += 1
		assert_eq(r["type"], "switch_breaker", r["id"] + " is a lever switch/breaker")
		assert_eq(CockpitLayout.parse_params(r["params"]).get("face_style"), "overhead", r["id"])
		assert_eq(float(r["rot_deg"]), 180.0 if r["id"] in inverted else 0.0, r["id"] + " stands up toward its legend")
	assert_eq(overhead, 27, "sixteen OAMS TCAs and eleven identified breakers")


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
	assert_eq(get_clock.format_seconds(350849.0, "hhh:mm:ss"), "097:27:29", "Gemini IV retrofire-era GET")
	assert_eq(timer.format_seconds(1509.0, "mm:ss"), "25:09")
	assert_eq(timer.power_channel, "elec.feed.event_timer.volts")
	Bus.set_value("time.event_timer_s", 61.0)
	Bus.set_value("elec.feed.event_timer.volts", 28.0)
	assert_eq(timer.text(), "01:01")
	Bus.set_value("elec.feed.event_timer.volts", 0.0)
	assert_eq(timer.text(), "--:--")
	Bus.set_value("elec.bus.main.volts", 28.0)
	SimClock.get_seconds = 3661.0
	SimClock.advance(0.02)
	assert_eq(get_clock.text(), "001:01:01")
	Bus.set_value("elec.bus.main.volts", 0.0)
	assert_eq(get_clock.text(), "---:--:--")


func test_event_timer_thumbwheels_and_computer_mode_selector() -> void:
	SimClock.reset()
	Bus.set_value("elec.feed.event_timer.powered", true)
	var timer: Node = load("res://src/systems/event_timer.gd").new()
	add_child_autofree(timer)
	var guid: Node = load("res://src/systems/guidance.gd").new()
	add_child_autofree(guid)
	Bus.set_value("ctl.timer.set_min", 2)
	Bus.set_value("ctl.timer.set_sec10", 3)
	Bus.set_value("ctl.timer.count_down", 1)
	Bus.set_value("ctl.timer.reset", true)
	SimClock.advance(0.02)
	Bus.set_value("ctl.timer.reset", false)
	assert_almost_eq(Bus.get_value("time.event_timer_s"), 150.0, 1e-9)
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
	assert_false(Bus.get_value("guid.comp.running"))
