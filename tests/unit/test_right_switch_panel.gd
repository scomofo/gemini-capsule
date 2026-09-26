## The pilot's right switch/circuit breaker panel as drawn on SEDR 300
## Fig. 3-5 sheet 4 (S/C 4): ACME INV, AC POWER IGS / OFF / ACME and the
## pilot's ATT IND at their drawn positions.
extends GutTest

const ELECTRICAL := preload("res://src/systems/electrical.gd")
const FlightDirector := preload("res://src/systems/flight_director.gd")
const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _powered_main() -> Node:
	var elec: Node = ELECTRICAL.new()
	add_child_autofree(elec)
	for i in range(1, 5):
		Bus.set_value("ctl.elec.main_batt_%d" % i, 1)
	return elec


func test_platform_needs_ac_power_at_igs() -> void:
	var elec := _powered_main()
	Bus.set_value("ctl.platform.mode", 2)
	for pos in [[1, true, "IGS"], [0, false, "OFF"], [2, false, "ACME"]]:
		Bus.set_value("ctl.elec.ac_power", pos[0])
		elec.tick(0.0)
		assert_eq(Bus.get_value("elec.load.platform.powered"), pos[1], "AC POWER " + pos[2])
	Bus.set_value("ctl.elec.ac_power", 1)
	Bus.set_value("ctl.platform.mode", 0)
	elec.tick(0.0)
	assert_false(Bus.get_value("elec.load.platform.powered"), "the PLATFORM selector still switches it")


func test_pilot_att_ind_centres_only_the_pilot_needles() -> void:
	var elec := _powered_main()
	var fd: Node = FlightDirector.new()
	add_child_autofree(fd)
	elec.tick(0.0)
	Bus.set_value("guid.rate.pitch", 5.0)
	Bus.set_value("ctl.att_ind.plt", FlightDirector.AttInd.WITHOUT_FDI)
	fd.tick(0.02)
	assert_false(Bus.get_value("guid.fdi.plt.valid"))
	assert_eq(float(Bus.get_value("guid.fdi.plt.pitch")), 0.0)
	assert_almost_eq(float(Bus.get_value("guid.fdi.cmd.pitch")), 0.5, 1e-6, "the command needles are the left switch's")


func test_drawn_rows_and_passive_levers() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var layout := CockpitLayout.load_default()
	layout.build(cabin)
	var by_id := {}
	for r in layout.rows:
		by_id[r["id"]] = r
	for id in ["CbAce", "AcPower", "AttIndPlt", "BusTie1", "BusTie2"]:
		assert_eq(by_id[id]["panel"], "RightCircuitBreakerPanel", id)
	assert_eq(by_id["CbAce"]["type"], "switch_breaker", "ACME INV is a lever switch/breaker")
	assert_eq(float(by_id["AcPower"]["y_mm"]), float(by_id["AttIndPlt"]["y_mm"]), "AC POWER beside ATT IND")
	assert_lt(float(by_id["MainBatt1"]["x_mm"]), float(by_id["SquibBatt1"]["x_mm"]), "MAIN BATTERIES then SQUIB BATTERIES")
	assert_eq(CabinSideEquipment.RIGHT_PASSIVE.size(), 25, "drawn switches with unmodelled circuits")
	# Sheet scale (2026-09-26): MAIN and SQUIB BATTERIES ~25-30 mm apart, as
	# drawn and as S65-18695 shows them; ACME INV on the second CB row ~42 mm
	# above the third.
	assert_almost_eq(float(by_id["MainBatt2"]["x_mm"]) - float(by_id["MainBatt1"]["x_mm"]), 24.8, 1.0)
	assert_almost_eq(float(by_id["SquibBatt2"]["x_mm"]) - float(by_id["SquibBatt1"]["x_mm"]), 25.8, 1.0)
	assert_almost_eq(float(by_id["CbAce"]["y_mm"]) - float(by_id["AcPower"]["y_mm"]), 41.5, 1.0)
	# Plate re-fit: the battery row is on the same plate, 41.3 mm below the
	# third CB row, as drawn and as S65-18695 shows it.
	assert_almost_eq(float(by_id["AcPower"]["y_mm"]) - float(by_id["MainBatt1"]["y_mm"]), 41.3, 1.0, "battery row below the CB rows as drawn")
	for id in ["MainBatt1", "MainBatt2", "MainBatt3", "MainBatt4", "SquibBatt1", "SquibBatt2", "SquibBatt3"]:
		assert_eq(by_id[id]["panel"], "RightCircuitBreakerPanel", id + ": on the one drawn plate")
		assert_almost_eq(float(by_id[id]["y_mm"]), CabinSideEquipment.RIGHT_BATTERY_Y * 1000.0, 1e-6, id + ": on the drawn battery row")
