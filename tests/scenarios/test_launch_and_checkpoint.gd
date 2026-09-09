## M4B: scripted ascent with insertion handoff (PHYSICS row 6), phase
## transactions with one-shot events, checkpoint/restore and deterministic
## replay (row 8), time-acceleration invariance (row 7).
extends GutTest

var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = _build()


## Build a headless runtime whose nodes GUT frees at the end of the test.
func _build() -> SimRuntime:
	var r := SimRuntime.build(self, "", false)
	autofree(r.dynamics)
	autofree(r.sequencer)
	for k in r.systems:
		autofree(r.systems[k])
	return r


func test_ascent_profile_ends_on_documented_insertion_orbit() -> void:
	# PHYSICS row 6: the scripted state at SECO must be the documented orbit.
	var s: Dictionary = rt.mission.ascent_state(rt.mission.insertion_get())
	var el := Orbit.state_to_elements(s["r"], s["v"])
	var rp: float = el["a"] * (1.0 - el["e"]) - Orbit.RE
	var ra: float = el["a"] * (1.0 + el["e"]) - Orbit.RE
	gut.p("insertion: perigee %.1f km apogee %.1f km i %.3f deg" % [rp / 1000.0, ra / 1000.0, rad_to_deg(el["i"])])
	assert_almost_eq(rp / 1000.0, 162.0, 3.0)
	assert_almost_eq(ra / 1000.0, 282.0, 3.0)
	assert_almost_eq(rad_to_deg(el["i"]), 32.53, 0.1)


func test_launch_to_insertion_handoff_is_continuous() -> void:
	rt.sequencer.start("prelaunch", 5.0)
	assert_eq(Bus.get_value("mission.phase"), "prelaunch")
	assert_true(rt.dynamics.driven)
	assert_almost_eq(Bus.get_value("dyn.alt_m"), 0.0, 50.0)
	SimClock.advance(5.0)
	assert_eq(Bus.get_value("mission.phase"), "prelaunch", "no liftoff without the event")
	rt.sequencer.inject_event("liftoff")
	assert_eq(Bus.get_value("mission.phase"), "launch")
	assert_almost_eq(SimClock.get_seconds, 0.0, 1e-9)
	SimClock.advance(157.0)
	assert_true(Bus.get_value("mission.event.beco"))
	assert_false(Bus.get_value("mission.event.seco", false))
	assert_gt(Bus.get_value("dyn.accel_g"), 0.0)
	# Just before SECO: record scripted state; step through the handoff.
	SimClock.advance(338.0 - 157.0 - 0.02)
	var r_before: Vec3d = rt.dynamics.orbit.r
	var v_before: Vec3d = rt.dynamics.orbit.v
	SimClock.advance(0.04)
	assert_eq(Bus.get_value("mission.phase"), "insertion")
	assert_true(Bus.get_value("mission.event.seco"))
	assert_false(rt.dynamics.driven, "propagator took over")
	# Continuity: first propagated state within 0.04 s of motion of the scripted one.
	var moved: float = rt.dynamics.orbit.r.distance_to(r_before)
	assert_lt(moved, v_before.length() * 0.05)
	assert_almost_eq(rt.dynamics.orbit.v.length() / v_before.length(), 1.0, 1e-3)
	# Coast to orbit_coast; booster separation fired exactly once.
	SimClock.advance(25.0)
	assert_eq(Bus.get_value("mission.phase"), "orbit_coast")
	assert_true(Bus.get_value("mission.event.sep_booster"))
	assert_eq(rt.dynamics.config, "orbit")
	# The orbit after handoff is the documented one.
	assert_almost_eq(rt.dynamics.orbit.altitude() / 1000.0, 162.0, 5.0)


func test_one_shot_events_do_not_duplicate_across_restore() -> void:
	rt.sequencer.start("orbit_coast")
	var count := {"n": 0}
	rt.sequencer.event_fired.connect(func(_id): count["n"] += 1)
	Bus.set_value("ctl.seq.retro_arm", 1)
	SimClock.advance(0.1)
	assert_eq(Bus.get_value("mission.phase"), "retro_prep")
	Bus.set_value("ctl.seq.sep_adapt", true)
	SimClock.advance(0.1)
	Bus.set_value("ctl.seq.sep_adapt", false)
	assert_true(Bus.get_value("mission.event.sep_equip"))
	Bus.set_value("ctl.seq.retro_fire", 1)
	SimClock.advance(0.1)
	assert_eq(Bus.get_value("mission.phase"), "retrofire")
	assert_eq(rt.dynamics.config, "retro")
	assert_true(Bus.get_value("mission.event.retro_1"))
	SimClock.advance(6.0)
	assert_true(Bus.get_value("mission.event.retro_3"), "motor 3 is second in the sourced Gemini IV firing sequence")
	var fired_before: int = count["n"]
	var snap := rt.snapshot()
	# Restore after motors 1 and 3, then continue through motor 2; prior events must not duplicate.
	rt.restore(snap)
	SimClock.advance(6.0)
	assert_true(Bus.get_value("mission.event.retro_2"))
	assert_eq(count["n"], fired_before + 1, "only motor 2 fired after restore")


func test_checkpoint_round_trip_and_deterministic_replay() -> void:
	# PHYSICS row 8.
	rt.sequencer.start("orbit_coast")
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.ace.power", 1)
	Bus.set_value("ctl.ace.mode", 2)
	Bus.set_value("ctl.hand_controller.pitch", 0.3)
	SimClock.advance(10.0)
	var snap := rt.snapshot()
	var text := SimRuntime.to_json(snap)
	assert_gt(text.length(), 200)
	# Continue 20 s and record truth.
	SimClock.advance(20.0)
	var ref := rt.dynamics.snapshot()
	var ref_charge: float = rt.systems["electrical"].charge_ah["main_batt_1"]
	# Fresh runtime, restore from JSON, run the same 20 s.
	Bus.reset()
	SimClock.reset()
	var rt2 := _build()
	rt2.restore(SimRuntime.from_json(text))
	assert_eq(Bus.get_value("mission.phase"), "orbit_coast")
	assert_almost_eq(SimClock.get_seconds, float(snap["clock"]["get_s"]), 1e-9)
	assert_eq(Bus.get_value("ctl.hand_controller.pitch"), 0.3, "command channels restored")
	SimClock.advance(20.0)
	var got := rt2.dynamics.snapshot()
	for k in ["r_eci", "v_eci", "q", "omega_body"]:
		for i in range(got[k].size()):
			assert_almost_eq(float(got[k][i]), float(ref[k][i]), 1e-6 * maxf(1.0, absf(float(ref[k][i]))), "%s[%d]" % [k, i])
	assert_almost_eq(float(got["propellant"]["OAMS"]), float(ref["propellant"]["OAMS"]), 1e-9)
	assert_almost_eq(rt2.systems["electrical"].charge_ah["main_batt_1"], ref_charge, 1e-9)


func test_time_acceleration_invariance() -> void:
	# PHYSICS row 7: at 1000x the coast-step policy takes 1 s steps while the
	# vehicle reports coast_ok; the result must agree with 1x (0.02 s steps)
	# within the validated tolerance.
	rt.sequencer.start("orbit_coast")
	var r0: Vec3d = rt.dynamics.orbit.r
	var v0: Vec3d = rt.dynamics.orbit.v
	SimClock.rate = 1.0
	for _i in range(20):
		SimClock.frame(30.0)
	var a := rt.dynamics.snapshot()
	Bus.reset()
	SimClock.reset()
	var rt2 := _build()
	rt2.sequencer.start("orbit_coast")
	SimClock.rate = 1000.0
	for _i in range(20):
		SimClock.frame(0.03)   # 30 s of mission time per frame, under the step cap
	assert_almost_eq(SimClock.get_seconds, float(a["r_eci"].size()) * 0.0 + 600.0 + rt2.mission.data["insertion"]["get_s"], 1e-6)
	var b := rt2.dynamics.snapshot()
	assert_lt(SimClock.step_count, 1000, "coarse coast steps were used at 1000x (%d steps)" % SimClock.step_count)
	var rb := Vec3d.new(float(b["r_eci"][0]), float(b["r_eci"][1]), float(b["r_eci"][2]))
	var ra0 := Vec3d.new(float(a["r_eci"][0]), float(a["r_eci"][1]), float(a["r_eci"][2]))
	gut.p("1000x vs 1x after 600 s: %.3f m apart in %d steps" % [rb.distance_to(ra0), SimClock.step_count])
	assert_lt(rb.distance_to(ra0), 2.0, "accelerated coast within 2 m of the 1x reference")
	# The fixed 0.02 s step agrees with a 1 s coast step to sub-metre,
	# documenting the tolerance available to a coarser coast policy.
	var o := Orbit.new()
	o.r = r0
	o.v = v0
	o.propagate(600.0, 1.0)
	var ra := Vec3d.new(float(a["r_eci"][0]), float(a["r_eci"][1]), float(a["r_eci"][2]))
	assert_lt(o.r.distance_to(ra), 1.0)


func test_event_timer() -> void:
	Bus.set_value("ctl.timer.count_down", 1)
	Bus.set_value("ctl.timer.preset_s", 30.0)
	Bus.set_value("ctl.timer.reset", true)
	SimClock.advance(0.02)
	Bus.set_value("ctl.timer.reset", false)
	assert_almost_eq(Bus.get_value("time.event_timer_s"), 30.0, 1e-9)
	Bus.set_value("ctl.timer.start", true)
	SimClock.advance(10.0)
	assert_almost_eq(Bus.get_value("time.event_timer_s"), 20.0, 0.05)
	Bus.set_value("ctl.timer.stop", true)
	SimClock.advance(5.0)
	assert_almost_eq(Bus.get_value("time.event_timer_s"), 20.0, 0.05)
	assert_false(Bus.get_value("time.event_timer_running"))
