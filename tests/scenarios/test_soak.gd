## M5C soak (ROADMAP M5C, ARCHITECTURE §11.5): a long accelerated coast
## must not leak channels, tickers or memory, must keep the orbit's
## energy, and must produce a checkpoint of stable size; the fixed step
## must be cheap enough for the highest time acceleration.
extends GutTest

var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = SimRuntime.build(self, "", false)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	for k in rt.systems:
		autofree(rt.systems[k])
	rt.sequencer.start("orbit_coast")
	# Direct-orbit electrical fixture uses the source-backed S/C-4
	# section/stack adapter-battery switching topology, not invented
	# one-toggle-per-adapter-battery controls.
	for c in ["sect1_pwr", "sect1_cntl", "stack_1a", "stack_1b", "stack_1c"]:
		Bus.set_value("ctl.elec." + c, 1)
	Bus.set_value("ctl.comms.uhf.on", 1)


func _squibs_on() -> void:
	# SQUIB BATTERIES 1/2: UMB/OFF/ON; No.3: OFF/ON.
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	Bus.set_value("ctl.elec.squib_batt_2", 2)
	Bus.set_value("ctl.elec.squib_batt_3", 1)


func _retro_rocket_squibs_arm() -> void:
	for i in range(1, 5):
		Bus.set_value("ctl.seq.retro_squib_%d" % i, 1)


func _pulse(channel: String) -> void:
	Bus.set_value(channel, true)
	SimClock.advance(0.02)
	Bus.set_value(channel, false)
	SimClock.advance(0.02)


func _energy() -> float:
	var r := rt.dynamics.orbit.r.length()
	var v := rt.dynamics.orbit.v.length()
	return v * v / 2.0 - Orbit.MU / r


func test_two_hour_coast_is_stable() -> void:
	SimClock.advance(3600.0)
	var channels0 := Bus.channels().size()
	var tickers0 := SimClock.ticker_count()
	var mem0 := OS.get_static_memory_usage()
	var e0 := _energy()
	var snap0 := SimRuntime.to_json(rt.snapshot()).length()
	var t_wall := Time.get_ticks_msec()
	var steps := 0
	for _i in range(60):
		SimClock.advance(60.0)
		steps += 3000
	var wall_ms := Time.get_ticks_msec() - t_wall
	var ms_per_step := float(wall_ms) / steps
	gut.p("soak: %.3f ms per step (%.0fx real time possible at 50 Hz), memory %+.1f MB, channels %d -> %d" % [
		ms_per_step, 20.0 / maxf(ms_per_step, 1e-6), (OS.get_static_memory_usage() - mem0) / 1048576.0, channels0, Bus.channels().size()])
	assert_eq(Bus.channels().size(), channels0, "no channel growth in the second hour")
	var layout := CockpitLayout.new()
	layout.load_channels(CockpitLayout.CHANNELS_PATH)
	for c in Bus.channels():
		assert_true(layout.channel_known(c), "unregistered channel " + c)
	assert_eq(SimClock.ticker_count(), tickers0, "no ticker growth")
	assert_lt((OS.get_static_memory_usage() - mem0) / 1048576.0, 8.0, "memory growth under 8 MB over an hour")
	assert_almost_eq(_energy() / e0, 1.0, 2e-3)
	assert_gt(rt.dynamics.orbit.altitude(), 150000.0, "still in orbit")
	var snap1 := SimRuntime.to_json(rt.snapshot()).length()
	assert_lt(absf(snap1 - snap0), 512.0, "checkpoint size stable")
	assert_lt(ms_per_step, 2.0, "fixed step cost")
	assert_gt(Bus.get_value("comms.calls_delivered", 0), 0)


func test_coarse_coast_at_1000x_and_fine_steps_when_thrusting() -> void:
	SimClock.rate = 1000.0
	SimClock.advance(10.0)
	assert_true(Bus.get_value("sys.coast_ok"))
	assert_almost_eq(SimClock.step_dt(), 1.0, 1e-9)
	var n0 := SimClock.step_count
	SimClock.advance(60.0)
	assert_eq(SimClock.step_count - n0, 60, "1 s coast steps")
	Bus.set_value("ctl.ace.power", 1)
	Bus.set_value("ctl.ace.mode", 0)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(2.0)
	assert_false(Bus.get_value("sys.coast_ok"))
	assert_almost_eq(SimClock.step_dt(), 0.02, 1e-9)
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	SimClock.rate = 1.0


func test_restore_after_long_coast_matches() -> void:
	SimClock.advance(1800.0)
	var snap := SimRuntime.to_json(rt.snapshot())
	SimClock.advance(600.0)
	var ref := rt.dynamics.snapshot()
	Bus.reset()
	SimClock.reset()
	var rt2 := SimRuntime.build(self, "", false)
	autofree(rt2.dynamics)
	autofree(rt2.sequencer)
	for k in rt2.systems:
		autofree(rt2.systems[k])
	rt2.restore(SimRuntime.from_json(snap))
	SimClock.advance(600.0)
	var got := rt2.dynamics.snapshot()
	for i in range(3):
		assert_almost_eq(float(got["r_eci"][i]), float(ref["r_eci"][i]), 1e-3, "position after restore")


var _dts: Array[float] = []


func _record(dt: float) -> void:
	_dts.append(dt)


func test_first_step_after_a_command_is_fine_at_1000x() -> void:
	SimClock.rate = 1000.0
	Bus.set_value("ctl.ace.power", 1)
	Bus.set_value("ctl.ace.mode", 0)
	SimClock.advance(10.0)
	assert_almost_eq(SimClock.step_dt(), 1.0, 1e-9, "coasting coarsely")
	SimClock.ticked.connect(_record)
	_dts.clear()
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	SimClock.advance(0.5)
	SimClock.ticked.disconnect(_record)
	assert_almost_eq(_dts[0], 0.02, 1e-9, "first tick after the command is a fine step")
	for dt in _dts:
		assert_almost_eq(dt, 0.02, 1e-9, "every thrusting step is fine")
	assert_true(Bus.get_value("prop.thruster.oams_5.on"))
	var tq: Vector3 = rt.dynamics.table.group_torque("pitch+", "OAMS", rt.dynamics.cg)
	var expected := rad_to_deg(tq.y / rt.dynamics.attitude.inertia.y * 0.5)
	assert_almost_eq(Bus.get_value("guid.rate.pitch"), expected, 0.1 * expected)
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	SimClock.rate = 1.0


func test_auto_retrofire_lands_on_its_get_while_coasting_at_1000x() -> void:
	# The mission-event time is protected from coarse-step crossing, and the
	# S/C-4 TR-30 telelight cue is now a hard coast boundary too. AUTO is armed
	# through the source-backed RETRO PWR + four rocket squibs + ARM AUTO RETRO
	# path.
	var tr := SimClock.get_seconds + 130.0
	var tr30 := tr - 30.0
	rt.mission.data["retrofire_get_s"] = tr
	_squibs_on()
	Bus.set_value("ctl.seq.retro_power_arm", 1)
	_retro_rocket_squibs_arm()
	SimClock.rate = 1000.0
	SimClock.advance(1.0)
	assert_eq(Bus.get_value("mission.phase"), "retro_prep")
	assert_almost_eq(float(Bus.get_value("seq.next_event_get_s")), tr30, 1e-6, "sequencer advertises TR-30 cue boundary")

	# Accelerated coast must land exactly on TR-30 so the cue is not first
	# observed up to one coarse step late.
	SimClock.advance(tr30 - SimClock.get_seconds)
	assert_almost_eq(SimClock.get_seconds, tr30, 1e-9, "coast lands on TR-30")
	assert_eq(int(Bus.get_value("seq.ind.arm_auto_retro", 0)), 1, "TR-30 amber cue")
	assert_almost_eq(float(Bus.get_value("seq.next_event_get_s")), tr, 1e-6, "after TR-30 the next protected boundary is TR")
	_pulse("ctl.seq.arm_auto_retro")
	assert_eq(int(Bus.get_value("seq.ind.arm_auto_retro", 0)), 2, "crew press -> green armed")

	SimClock.ticked.connect(_record)
	_dts.clear()
	var coarse := 0
	var retro_step_dt := -1.0
	while SimClock.get_seconds < tr + 3.0:
		SimClock.advance(SimClock.step_dt())
		var dt: float = _dts[-1]
		if dt > 0.5:
			coarse += 1
		if retro_step_dt < 0.0 and float(Bus.get_value("retro.thrust_n", 0.0)) > 0.0:
			retro_step_dt = dt
	SimClock.ticked.disconnect(_record)
	assert_gt(coarse, 20, "remaining approach to TR still uses coarse coast steps")
	assert_almost_eq(Bus.get_value("mission.event_get.retro_1"), tr, 0.021, "retro_1 fires on its GET")
	assert_almost_eq(retro_step_dt, 0.02, 1e-9, "the first retrofire step is a fine step")
	SimClock.rate = 1.0
