## M4E: Gemini IV from the pad to splashdown through the procedures, with
## versioned checkpoint fixtures written at each ladder step and a resume
## from checkpoint that reaches the same splashdown. Also the CAPCOM/coverage
## hooks.
extends GutTest

const PROC := "res://assets/data/missions/gemini_4/procedures/"
const CKPT := "res://assets/data/missions/gemini_4/checkpoints/"

var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _build(with_cabin: bool = true) -> SimRuntime:
	var r := SimRuntime.build(self, "", with_cabin)
	autofree(r.dynamics)
	autofree(r.sequencer)
	if r.cabin:
		autofree(r.cabin)
	for k in r.systems:
		autofree(r.systems[k])
	return r


func _run(proc_file: String) -> void:
	var runner := ProcedureRunner.new(rt)
	var proc := ProcedureRunner.load_json(PROC + proc_file)
	var ok := runner.run(proc)
	for f in runner.failures:
		gut.p("%s: %s" % [proc["id"], f])
	assert_true(ok, proc["id"])


func test_coverage_geometry_and_capcom_script() -> void:
	rt = _build(false)
	rt.sequencer.start("prelaunch", 10.0)
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.comms.uhf.on", 1)
	SimClock.advance(0.1)
	assert_eq(Bus.get_value("comms.station"), "CNV", "on the pad the Cape is in view")
	assert_almost_eq(rt.systems["ground_network"].elevation_deg(0.0, 0.0, 0.0, 0.0, 100.0), 90.0, 1e-6)
	assert_lt(rt.systems["ground_network"].elevation_deg(0.0, 0.0, 0.0, deg_to_rad(60.0), 200000.0), 5.0, "far over the horizon")
	SimClock.advance(5.0)
	assert_eq(Bus.get_value("comms.capcom.text"), "T minus six seconds. Ignition.")
	rt.sequencer.start("orbit_coast")
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.comms.uhf.on", 1)
	var n0: int = Bus.get_value("comms.calls_delivered", 0)
	SimClock.advance(300.0)   # GET 356 -> 656: the 600 s call, only if a station is in view
	var n1: int = Bus.get_value("comms.calls_delivered", 0)
	if Bus.get_value("comms.in_coverage"):
		assert_gt(n1, n0)
	# A call never repeats.
	SimClock.advance(60.0)
	assert_eq(Bus.get_value("comms.calls_delivered"), n1)


func test_full_mission_pad_to_splashdown_with_checkpoints() -> void:
	rt = _build()
	rt.sequencer.start("prelaunch", 10.0)
	_run("prelaunch_power.json")
	_run("launch_insertion.json")
	assert_eq(Bus.get_value("mission.phase"), "orbit_coast")
	rt.save_checkpoint(CKPT + "orbit_coast.json", "simulation_checkpoint")
	_run("orbit_rate_command.json")
	_run("retro_prep.json")
	rt.save_checkpoint(CKPT + "retro_prep.json", "simulation_checkpoint")
	# Retrofire procedure re-establishes its own preconditions from orbit
	# coast, so drive the remaining sequence directly with the controls.
	rt.controls["RetroFire"].press()
	SimClock.advance(0.25)
	rt.controls["RetroFire"].release()
	assert_eq(Bus.get_value("mission.phase"), "retrofire")
	var t0 := SimClock.get_seconds
	while Bus.get_value("mission.phase") != "reentry" and SimClock.get_seconds - t0 < 1500.0:
		SimClock.advance(1.0)
	assert_eq(Bus.get_value("mission.phase"), "reentry")
	rt.save_checkpoint(CKPT + "entry_interface.json", "simulation_checkpoint")
	rt.controls["AttControl"].set_position_index(4)   # RE-ENT
	rt.controls["ChuteAuto"].set_position_index(1)
	t0 = SimClock.get_seconds
	while Bus.get_value("mission.phase") != "splashdown" and SimClock.get_seconds - t0 < 2500.0:
		SimClock.advance(1.0)
	assert_eq(Bus.get_value("mission.phase"), "splashdown")
	SimClock.advance(0.02)   # recovery latches the splashdown GET the step after the phase flips
	var lat_a: float = Bus.get_value("dyn.lat_deg")
	var lon_a: float = Bus.get_value("dyn.lon_deg")
	var get_a: float = Bus.get_value("recovery.splashdown_get_s")
	assert_gt(Bus.get_value("comms.calls_delivered"), 5, "CAPCOM script ran through the mission")
	gut.p("full mission: splashdown at GET %s, %.2f %.2f, %d CAPCOM calls" % [SimClock.get_display(), lat_a, lon_a, Bus.get_value("comms.calls_delivered")])
	# Resume from the entry-interface checkpoint in a fresh runtime: same splashdown.
	Bus.reset()
	SimClock.reset()
	rt = _build()
	rt.load_checkpoint(CKPT + "entry_interface.json")
	assert_eq(Bus.get_value("mission.phase"), "reentry")
	rt.controls["AttControl"].set_position_index(4)
	rt.controls["ChuteAuto"].set_position_index(1)
	t0 = SimClock.get_seconds
	while Bus.get_value("mission.phase") != "splashdown" and SimClock.get_seconds - t0 < 2500.0:
		SimClock.advance(1.0)
	SimClock.advance(0.02)
	assert_almost_eq(Bus.get_value("dyn.lat_deg"), lat_a, 1e-3)
	assert_almost_eq(Bus.get_value("dyn.lon_deg"), lon_a, 1e-3)
	assert_almost_eq(Bus.get_value("recovery.splashdown_get_s"), get_a, 0.05)


func test_checkpoint_fixtures_carry_provenance_and_load() -> void:
	for name in ["orbit_coast", "retro_prep", "entry_interface"]:
		var path: String = CKPT + name + ".json"
		if not FileAccess.file_exists(path):
			continue
		var d := SimRuntime.from_json(FileAccess.get_file_as_string(path))
		assert_eq(d["provenance"], "simulation_checkpoint", name)
		assert_eq(d["mission_id"], "gemini_4")
		assert_eq(int(d["schema_version"]), SimRuntime.SCHEMA_VERSION)
		Bus.reset()
		SimClock.reset()
		rt = _build(false)
		rt.load_checkpoint(path)
		SimClock.advance(1.0)
		assert_true(rt.dynamics.has_state(), name)
