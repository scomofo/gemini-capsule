## The overhead LIGHTS ATT IND and OAMS CNTL PROP lever switch/breakers
## (SEDR 300 Fig. 3-5 sheet 4, owner decisions 2026-09-26). LIGHTS ATT IND
## gates only the attitude-indicator lighting load split out of instrument
## lighting; OAMS CNTL PROP arms the pedestal PROPELLANT OAMS switch
## (inferred from the legend: Section VIII is not available). Both default
## closed, so the missions are unchanged.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")
const ELECTRICAL := preload("res://src/systems/electrical.gd")
const MANEUVER := preload("res://src/systems/maneuver_control.gd")
const OAMS_PROPELLANT := preload("res://src/systems/oams_propellant.gd")
const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _elec() -> Node:
	var elec: Node = ELECTRICAL.new()
	add_child_autofree(elec)
	Bus.set_value("ctl.elec.main_batt_1", 1)
	elec.tick(0.0)
	return elec


func test_lights_att_ind_gates_only_the_attitude_indicator_lighting() -> void:
	var elec := _elec()
	assert_true(Bus.get_value("elec.load.att_ind_light.powered"), "an unpublished breaker reads closed")
	var closed_amps := float(Bus.get_value("elec.bus.main.amps"))
	Bus.set_value("ctl.elec.cb.att_ind_lights", false)
	elec.tick(0.0)
	assert_false(Bus.get_value("elec.load.att_ind_light.powered"), "open breaker: no attitude-indicator lighting")
	assert_true(Bus.get_value("elec.load.instr.powered"), "the rest of instrument lighting stays on the main bus")
	assert_true(Bus.get_value("elec.load.att_ind.powered"), "the indicators themselves keep their own switch")
	assert_almost_eq(closed_amps - float(Bus.get_value("elec.bus.main.amps")), 0.4, 1e-6,
		"only the split lighting current leaves the bus")
	Bus.set_value("ctl.elec.cb.att_ind_lights", true)
	elec.tick(0.0)
	assert_true(Bus.get_value("elec.load.att_ind_light.powered"), "closed again after the restores")


func test_the_split_keeps_the_instrument_lighting_budget() -> void:
	var elec := _elec()
	var amps := {}
	for l in elec.config["loads"]:
		amps[l["id"]] = float(l["amps"])
	assert_almost_eq(amps["instr"] + amps["att_ind_light"], 2.0, 1e-9,
		"instr (1.6 A) plus the attitude-indicator lighting (0.4 A) is the former 2.0 A instr load")
	assert_almost_eq(float(Bus.get_value("elec.load.instr.demand_amps")) + float(Bus.get_value("elec.load.att_ind_light.demand_amps")), 2.0, 1e-9)
	assert_almost_eq(float(elec.config["protection"]["ratings_amps"]["att_ind_light"]), 5.0, 1e-9,
		"the lighting-breaker convention (LIGHTS CABIN)")


func test_oams_cntl_prop_open_removes_oams_propellant_even_with_the_switch_on() -> void:
	var ace: Node = ACE.new()
	add_child_autofree(ace)
	var maneuver: Node = MANEUVER.new()
	add_child_autofree(maneuver)
	Bus.set_value("ctl.ctlpwr.oams", ACE.OamsPower.MANUVR_ATT)
	Bus.set_value("ctl.prop.oams", 1)
	Bus.set_value("ctl.maneuver.x", 1.0)
	assert_true(OAMS_PROPELLANT.on(), "unpublished breaker reads closed")
	assert_eq(ace.active_systems(ACE.Mode.RATE_CMD), ["OAMS"])
	assert_eq(maneuver.commanded_groups(), ["trans_x+"])
	Bus.set_value("ctl.elec.cb.oams_cntl_prop", false)
	assert_false(OAMS_PROPELLANT.on())
	assert_eq(ace.active_systems(ACE.Mode.RATE_CMD), [], "PROPELLANT OAMS ON has no effect with the breaker open")
	assert_eq(maneuver.commanded_groups().size(), 0, "no translation either")
	Bus.set_value("elec.load.ace.powered", true)
	Bus.set_value("ctl.ace.mode", ACE.Mode.RATE_CMD)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	ace.tick(0.02)
	for id in ace.table.thrusters:
		assert_eq(float(Bus.get_value("prop.thruster.%s.duty" % id, 0.0)), 0.0, id + " stays shut")
	Bus.set_value("ctl.elec.cb.oams_cntl_prop", true)
	assert_eq(ace.active_systems(ACE.Mode.RATE_CMD), ["OAMS"])
	Bus.set_value("ctl.prop.oams", 0)
	assert_eq(ace.active_systems(ACE.Mode.RATE_CMD), [], "the switch still works with the breaker closed")


func test_the_live_levers_take_their_drawn_heads() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var built := CockpitLayout.load_default().build(cabin)
	var positions := CabinOverheadEquipment.live_breaker_positions_mm()
	for case in [["CbAttIndLights", Vector2i(2, 1), "ctl.elec.cb.att_ind_lights", 5.0],
			["CbOamsCntlProp", Vector2i(3, 4), "ctl.elec.cb.oams_cntl_prop", 0.0]]:
		var id: String = case[0]
		var breaker: Node3D = built[id]
		assert_eq(CabinOverheadEquipment.LIVE_BREAKER_HEADS.get(case[1]), id)
		assert_eq(breaker.get("channel"), case[2])
		assert_eq(breaker.get("face_style"), "overhead")
		assert_almost_eq(float(breaker.get("rated_amps")), case[3], 1e-9)
		assert_true(breaker.get("closed"), id + " starts closed")
		var at: Vector2 = positions[id] / 1000.0
		assert_almost_eq(Vector2(breaker.position.x, breaker.position.y).distance_to(at), 0.0, 0.0005, id + " at its drawn head")


func test_defaults_leave_the_mission_starts_unchanged_and_survive_sparse_restore() -> void:
	var holder: Node = add_child_autofree(Node.new())
	var runtime := SimRuntime.build(holder, "", true)
	for start in ["orbit_coast", "retro_prep", "entry_interface"]:
		runtime.sequencer.start(start)
		runtime.controls["MainBatt1"].set("position_index", 2)
		SimClock.advance(0.02)
		assert_true(Bus.get_value("elec.load.instr.powered"), start + ": main bus up")
		assert_true(runtime.controls["CbAttIndLights"].closed, start)
		assert_true(runtime.controls["CbOamsCntlProp"].closed, start)
		assert_true(OAMS_PROPELLANT.on(), start + ": OAMS propellant as before")
		assert_eq(Bus.get_value("elec.load.att_ind_light.powered"), Bus.get_value("elec.load.instr.powered"),
			start + ": attitude-indicator lighting follows instrument lighting by default")
	runtime.sequencer.start("orbit_coast")
	runtime.controls["MainBatt1"].set("position_index", 2)
	SimClock.advance(0.02)
	for id in ["CbAttIndLights", "CbOamsCntlProp"]:
		var breaker: Node = runtime.controls[id]
		breaker.actuate(-1)
		SimClock.advance(0.02)
		var saved := runtime.snapshot()
		saved.controls.erase(id)
		breaker.actuate(1)
		assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
		assert_false(breaker.closed, id + ": a sparse save restores the handle from the bus")
		saved.bus.erase(breaker.channel)
		breaker.actuate(-1)
		assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
		assert_true(breaker.closed, id + ": a save that predates the breaker restores it closed")
		assert_true(bool(Bus.get_value(breaker.channel)))
	assert_true(OAMS_PROPELLANT.on())
	SimClock.advance(0.02)
	assert_true(Bus.get_value("elec.load.att_ind_light.powered"), "closed again after the restores")
