## The overhead CABIN FAN lever switch/breaker (SEDR 300 Fig. 3-5 sheet 4,
## row 1 head 7) and the cabin fan load behind it. On S/C 3 and 4 the
## breaker is the fan's only switch; the O2 HI RATE equipment disconnect
## (K7-7) removes the cabin fan's power with the suit fans'. The fan runs in
## orbit (SEDR 300 VI 6-35), so the breaker defaults closed.
extends GutTest

const ELECTRICAL := preload("res://src/systems/electrical.gd")
const AUDIO := preload("res://src/presentation/audio_director.gd")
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


func test_the_breaker_runs_the_cabin_fan_and_the_disconnect_stops_it() -> void:
	var elec := _elec()
	assert_true(Bus.get_value("elec.load.cabin_fan.powered"), "an unpublished breaker reads closed: the fan runs")
	var running := float(Bus.get_value("elec.bus.main.amps"))
	Bus.set_value("ctl.elec.cb.cabin_fan", false)
	elec.tick(0.0)
	assert_false(Bus.get_value("elec.load.cabin_fan.powered"), "CABIN FAN open")
	assert_true(Bus.get_value("elec.load.suit_fan.powered"), "the suit fans have their own breakers")
	assert_almost_eq(running - float(Bus.get_value("elec.bus.main.amps")), 1.5, 1e-6, "the estimated 1.5 A leaves the bus")
	Bus.set_value("ctl.elec.cb.cabin_fan", true)
	Bus.set_value("ecs.equipment_disconnect", true)
	elec.tick(0.0)
	assert_false(Bus.get_value("elec.load.cabin_fan.powered"), "K7-7 removes power from the cabin fan power supply")
	assert_false(Bus.get_value("elec.load.suit_fan.powered"))
	assert_true(Bus.get_value("ctl.elec.cb.cabin_fan"), "the disconnect does not open the breaker")
	Bus.set_value("ecs.equipment_disconnect", false)
	elec.tick(0.0)
	assert_true(Bus.get_value("elec.load.cabin_fan.powered"), "reconnected at RECOCK")


func test_rating_follows_the_fan_breaker_convention() -> void:
	var elec := _elec()
	var amps := {}
	for l in elec.config["loads"]:
		amps[l["id"]] = float(l["amps"])
	assert_almost_eq(amps["cabin_fan"], 1.5, 1e-9, "estimated: half the estimated suit fan")
	assert_almost_eq(float(elec.config["protection"]["ratings_amps"]["cabin_fan"]), 5.0, 1e-9,
		"synthetic 5 A like SUIT FANS 1 and 2")


func test_the_cabin_fan_alone_keeps_the_fan_hum() -> void:
	var elec := _elec()
	Bus.set_value("ctl.ecs.suit_fan", 0)
	elec.tick(0.0)
	assert_false(Bus.get_value("elec.load.suit_fan.powered"))
	assert_true(Bus.get_value("elec.load.cabin_fan.powered"))
	var audio: Node = add_child_autofree(AUDIO.new())
	audio.set_process(false)
	audio._process(0.0)
	assert_gt(float(Bus.get_value("audio.fan_gain")), 0.0, "the cabin fan hums with the suit fans off")
	Bus.set_value("ctl.elec.cb.cabin_fan", false)
	elec.tick(0.0)
	audio._process(0.0)
	assert_eq(float(Bus.get_value("audio.fan_gain")), 0.0, "no fan running, no hum")


func test_the_live_lever_takes_its_drawn_head() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var built := CockpitLayout.load_default().build(cabin)
	var breaker: Node3D = built["CbCabinFan"]
	assert_eq(CabinOverheadEquipment.LIVE_BREAKER_HEADS.get(Vector2i(1, 7)), "CbCabinFan")
	assert_eq(breaker.get("channel"), "ctl.elec.cb.cabin_fan")
	assert_eq(breaker.get("face_style"), "overhead")
	assert_almost_eq(float(breaker.get("rated_amps")), 5.0, 1e-9)
	assert_almost_eq(breaker.rotation.z, PI, 1e-6, "inverted row: up toward its own legend")
	assert_true(breaker.get("closed"), "starts closed")
	var at: Vector2 = CabinOverheadEquipment.live_breaker_positions_mm()["CbCabinFan"] / 1000.0
	assert_almost_eq(Vector2(breaker.position.x, breaker.position.y).distance_to(at), 0.0, 0.0005, "at its drawn head")


func test_mission_starts_run_the_fan_and_sparse_saves_restore_the_lever() -> void:
	var holder: Node = add_child_autofree(Node.new())
	var runtime := SimRuntime.build(holder, "", true)
	for start in ["orbit_coast", "retro_prep", "entry_interface"]:
		runtime.sequencer.start(start)
		runtime.controls["MainBatt1"].set("position_index", 2)
		SimClock.advance(0.02)
		assert_true(runtime.controls["CbCabinFan"].closed, start)
		assert_eq(Bus.get_value("elec.load.cabin_fan.powered"), not bool(Bus.get_value("ecs.equipment_disconnect")),
			start + ": the cabin fan runs unless the O2 HI RATE disconnect holds it off")
	runtime.sequencer.start("orbit_coast")
	runtime.controls["MainBatt1"].set("position_index", 2)
	SimClock.advance(0.02)
	var breaker: Node = runtime.controls["CbCabinFan"]
	breaker.actuate(-1)
	SimClock.advance(0.02)
	var saved := runtime.snapshot()
	saved.controls.erase("CbCabinFan")
	breaker.actuate(1)
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_false(breaker.closed, "a sparse save restores the handle from the bus")
	saved.bus.erase(breaker.channel)
	breaker.actuate(-1)
	assert_true(runtime.restore(saved), runtime.last_checkpoint_error)
	assert_true(breaker.closed, "a save that predates the breaker restores it closed")
	SimClock.advance(0.02)
	assert_true(Bus.get_value("elec.load.cabin_fan.powered"), "running again after the restores")
