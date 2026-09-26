## The command pilot's left switch/circuit breaker panel as drawn on SEDR 300
## Fig. 3-5 sheet 4 (S/C 4): lever switch/breakers at their drawn positions,
## the ATT IND WITH FDI / OFF / W/O FDI switch and AUDIO & UHF T/R 1 and 2.
extends GutTest

const SWITCH_BREAKER := preload("res://scenes/controls/switch_breaker.tscn")
const ELECTRICAL := preload("res://src/systems/electrical.gd")
const FlightDirector := preload("res://src/systems/flight_director.gd")
const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func test_lever_up_closes_down_opens_and_a_trip_drops_it() -> void:
	var sw: Node3D = SWITCH_BREAKER.instantiate()
	sw.channel = "ctl.elec.cb.test"
	add_child_autofree(sw)
	assert_true(Bus.get_value("ctl.elec.cb.test"), "closed by default")
	var up: float = sw.get_node("Lever").rotation.x
	sw.actuate(-1)
	assert_false(Bus.get_value("ctl.elec.cb.test"))
	assert_gt(sw.get_node("Lever").rotation.x, up, "lever thrown down")
	sw.actuate(1)
	assert_true(sw.closed)
	Bus.set_value("ctl.elec.cb.test", false)
	assert_false(sw.closed, "an automatic trip drops the lever")
	assert_almost_eq(sw.get_node("Lever").rotation.x, -up, 1e-6)


func _powered_main() -> Node:
	var elec: Node = ELECTRICAL.new()
	add_child_autofree(elec)
	for i in range(1, 5):
		Bus.set_value("ctl.elec.main_batt_%d" % i, 1)
	return elec


func test_each_uhf_set_needs_its_own_audio_and_uhf_breaker() -> void:
	var elec := _powered_main()
	Bus.set_value("ctl.comms.uhf.on", 1)
	elec.tick(0.0)
	assert_true(Bus.get_value("elec.load.uhf_1.powered"), "NO.1 through T/R 1")
	assert_false(Bus.get_value("elec.load.uhf_2.powered"))
	Bus.set_value("ctl.elec.cb.uhf_1", false)
	elec.tick(0.0)
	assert_false(Bus.get_value("elec.load.uhf_1.powered"), "T/R 1 open silences NO.1")
	Bus.set_value("ctl.comms.uhf.on", 2)
	elec.tick(0.0)
	assert_true(Bus.get_value("elec.load.uhf_2.powered"), "NO.2 does not need T/R 1")


func test_att_ind_powers_the_indicators_with_or_without_the_needles() -> void:
	var elec := _powered_main()
	var fd: Node = FlightDirector.new()
	add_child_autofree(fd)
	for value in [FlightDirector.AttInd.WITH_FDI, FlightDirector.AttInd.WITHOUT_FDI]:
		Bus.set_value("ctl.att_ind.cmd", value)
		elec.tick(0.0)
		assert_true(Bus.get_value("elec.load.att_ind.powered"), "either ON position powers the indicators")
	Bus.set_value("guid.rate.pitch", 5.0)
	fd.tick(0.02)
	assert_false(Bus.get_value("guid.fdi.cmd.valid"), "W/O FDI centres the command needles")
	assert_eq(float(Bus.get_value("guid.fdi.cmd.pitch")), 0.0)
	Bus.set_value("ctl.att_ind.cmd", FlightDirector.AttInd.WITH_FDI)
	fd.tick(0.02)
	assert_almost_eq(float(Bus.get_value("guid.fdi.cmd.pitch")), 0.5, 1e-6)
	Bus.set_value("ctl.att_ind.cmd", FlightDirector.AttInd.OFF)
	elec.tick(0.0)
	assert_false(Bus.get_value("elec.load.att_ind.powered"))


func test_drawn_rows_and_passive_levers_fill_the_panel() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	layout.build(cabin)
	var by_id := {}
	for r in layout.rows:
		by_id[r["id"]] = r
	# Drawn rows: T/R 1-2 in the top row, the sequence feeds below, ATT IND
	# at the right end of the third row.
	assert_eq(float(by_id["CbUhf1"]["y_mm"]), float(by_id["CbUhf2"]["y_mm"]))
	assert_gt(float(by_id["CbUhf1"]["y_mm"]), float(by_id["CbSeqFeed1"]["y_mm"]))
	assert_gt(float(by_id["CbSeqFeed1"]["y_mm"]), float(by_id["CbSeqFeed3"]["y_mm"]))
	assert_eq(float(by_id["AttIndCmd"]["y_mm"]), float(by_id["CbSeqFeed3"]["y_mm"]))
	for id in ["CbSeqFeed1", "CbSeqFeed13", "CbUhf1"]:
		assert_eq(by_id[id]["type"], "switch_breaker", id + " is a lever switch/breaker")
	# Sheet scale (2026-09-26): ~24 mm lever pitch and ~42 mm between CB
	# rows, as drawn; the third row and the arming row keep their datum.
	assert_almost_eq(float(by_id["CbSeqFeed2"]["x_mm"]) - float(by_id["CbSeqFeed1"]["x_mm"]), 24.5, 1.5, "lever pitch at the sheet scale")
	assert_almost_eq(float(by_id["CbUhf1"]["y_mm"]) - float(by_id["CbSeqFeed1"]["y_mm"]), 42.1, 1.0, "CB row spacing from the sheet")
	assert_almost_eq(float(by_id["CbSeqFeed1"]["y_mm"]) - float(by_id["CbSeqFeed3"]["y_mm"]), 43.2, 1.0, "CB row spacing from the sheet")
	assert_eq(float(by_id["CbSeqFeed3"]["y_mm"]), -105.0, "the third row stays at the fit datum")
	assert_almost_eq(float(by_id["RetroSquib4"]["x_mm"]) - float(by_id["BoostInsertArm"]["x_mm"]), 250.6, 1.0, "arming row re-spaced along the row")
	assert_eq(float(by_id["RetroSquib4"]["y_mm"]), 0.0, "the switch plate row keeps its y")
	var detail: MeshInstance3D = cabin.get_node("SideEquipment")
	assert_eq(CabinSideEquipment.LEFT_PASSIVE.size(), 13, "drawn switches with unmodelled circuits (the second ELECT TIMER is the live CB8-14)")
	assert_gt(int(detail.get_meta("passive_circuit_caps", 0)), 14)
