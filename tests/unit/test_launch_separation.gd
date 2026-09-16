## SEDR 300 IV 4-10..4-12, Fig. 4-4, 4-47, 4-53: normal SEP SPCFT
## command and powered sensor indication. Pre-SECO abort dynamics and the
## physical two-of-three separation sensors remain outside this runtime.
extends GutTest

var rt: SimRuntime
var seq: Node
var elec: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = SimRuntime.build(self, "", false)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	for k in rt.systems:
		autofree(rt.systems[k])
	seq = rt.systems["sequence_control"]
	elec = rt.systems["electrical"]


func _insertion_conditions() -> void:
	Bus.set_value("mission.phase", "insertion")
	Bus.set_value("mission.event.seco", true)
	Bus.set_value("ctl.seq.boost_insert_arm", 1)


func _press() -> void:
	Bus.set_value("ctl.seq.sep_spcft", true)
	seq.tick(0.02)
	Bus.set_value("ctl.seq.sep_spcft", false)
	seq.tick(0.02)


func _clear_selection() -> void:
	seq.restore({"latched": {}})
	seq.publish_state()


func test_bia_arm_switches_three_independent_real_bus_feeds() -> void:
	# Main->BUS-TIE 1 can power squib 1 without Common Control. That valid
	# source topology must not become an invented common-control interlock.
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.elec.bus_tie_1", 1)
	elec.tick(0.0)
	seq.publish_state()
	assert_true(Bus.get_value("elec.bus.oams_squib_1.powered"))
	assert_false(Bus.get_value("seq.bia.squib_1_powered"), "SAFE opens BIA even with source voltage")
	Bus.set_value("ctl.seq.boost_insert_arm", 1)
	seq.publish_state()
	assert_true(Bus.get_value("seq.bia.squib_1_powered"))
	assert_false(Bus.get_value("seq.bia.squib_2_powered"))
	assert_false(Bus.get_value("seq.bia.common_control_powered"))
	Bus.set_value("ctl.elec.squib_batt_3", 1)
	elec.tick(0.0)
	seq.publish_state()
	assert_true(Bus.get_value("seq.bia.common_control_powered"), "third squib battery feeds only Common Control")
	assert_false(Bus.get_value("seq.bia.squib_2_powered"))
	Bus.set_value("ctl.seq.boost_insert_arm", 0)
	seq.publish_state()
	for feed in ["squib_1", "squib_2", "common_control"]:
		assert_false(Bus.get_value("seq.bia.%s_powered" % feed), "SAFE removes %s feed" % feed)


func test_sep_rejects_safe_dead_feeds_and_held_press_cannot_fire_when_armed() -> void:
	_insertion_conditions()
	_press()
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "ARM alone supplies no squib power")
	Bus.set_value("elec.bus.common_control.powered", true)
	_press()
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "Common Control alone cannot fire the squibs")
	Bus.set_value("elec.bus.oams_squib_1.powered", true)
	Bus.set_value("ctl.seq.boost_insert_arm", 0)
	Bus.set_value("ctl.seq.sep_spcft", true)
	seq.tick(0.02)
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "SAFE rejects the press")
	Bus.set_value("ctl.seq.boost_insert_arm", 1)
	seq.tick(0.02)
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "arming must not resurrect a rejected held press")
	Bus.set_value("ctl.seq.sep_spcft", false)
	seq.tick(0.02)
	_press()
	assert_true(Bus.get_value("seq.cmd.sep_spcft"))


func test_each_redundant_squib_path_can_accept_sep_without_common_control() -> void:
	_insertion_conditions()
	for path in [1, 2]:
		_clear_selection()
		Bus.set_value("elec.bus.oams_squib_1.powered", path == 1)
		Bus.set_value("elec.bus.oams_squib_2.powered", path == 2)
		Bus.set_value("elec.bus.common_control.powered", false)
		_press()
		assert_true(Bus.get_value("seq.cmd.sep_spcft"), "independent BIA squib path %d" % path)
		assert_false(Bus.get_value("seq.bia.common_control_powered"))


func test_normal_insertion_scope_requires_both_phase_and_seco() -> void:
	_insertion_conditions()
	Bus.set_value("elec.bus.oams_squib_1.powered", true)
	Bus.set_value("mission.event.seco", false)
	_press()
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "no implemented pre-SECO abort separation")
	Bus.set_value("mission.event.seco", true)
	for phase in ["prelaunch", "launch", "orbit_coast", "retrofire"]:
		Bus.set_value("mission.phase", phase)
		_press()
		assert_false(Bus.get_value("seq.cmd.sep_spcft"), "%s is outside normal insertion" % phase)
	Bus.set_value("mission.phase", "insertion")
	_press()
	assert_true(Bus.get_value("seq.cmd.sep_spcft"))


func test_sep_green_requires_confirmation_and_bia_sensor_feed_never_amber() -> void:
	_insertion_conditions()
	Bus.set_value("elec.bus.oams_squib_1.powered", true)
	SimClock.get_seconds = 400.0
	Bus.set_value("mission.event_get.seco", 338.0)
	seq.publish_state()
	assert_eq(Bus.get_value("seq.ind.sep_spcft"), 0, "no fabricated timed amber cue")
	_press()
	assert_eq(Bus.get_value("seq.ind.sep_spcft"), 0, "accepted pyro command is not separation confirmation")
	Bus.set_value("mission.event.sep_booster", true)
	seq.publish_state()
	assert_eq(Bus.get_value("seq.ind.sep_spcft"), 2)
	Bus.set_value("elec.bus.oams_squib_1.powered", false)
	seq.publish_state()
	assert_eq(Bus.get_value("seq.ind.sep_spcft"), 0, "sensor relay loses BIA power")
	Bus.set_value("elec.bus.oams_squib_2.powered", true)
	seq.publish_state()
	assert_eq(Bus.get_value("seq.ind.sep_spcft"), 2, "redundant sensor feed restores green")
	Bus.set_value("ctl.seq.boost_insert_arm", 0)
	seq.publish_state()
	assert_eq(Bus.get_value("seq.ind.sep_spcft"), 0)
	assert_true(Bus.get_value("mission.event.sep_booster"), "SAFE does not reattach spacecraft")
	assert_true(Bus.get_value("seq.cmd.sep_spcft"), "accepted command remains replay state")


func test_insertion_waits_indefinitely_for_crew_without_a_twenty_second_interlock() -> void:
	rt.sequencer.start("insertion")
	assert_almost_eq(SimClock.get_seconds, 338.0, 1e-9)
	assert_true(Bus.get_value("mission.event.seco"))
	assert_false(Bus.get_value("mission.event.sep_booster", false))
	assert_eq(rt.dynamics.config, "launch")
	assert_false(rt.dynamics.driven)
	assert_between(float(Bus.get_value("dyn.alt_m")), 155000.0, 170000.0, "direct insertion publishes SECO altitude immediately")
	assert_eq(rt.sequencer.next_scheduled_get(), -1.0, "no automatic twenty-second transition")
	SimClock.advance(21.0)
	assert_eq(rt.sequencer.phase, "insertion")
	assert_false(Bus.get_value("mission.event.sep_booster", false))
	Bus.set_value("ctl.elec.squib_batt_2", 2)
	Bus.set_value("ctl.seq.boost_insert_arm", 1)
	Bus.set_value("ctl.seq.sep_spcft", true)
	SimClock.advance(0.04)
	assert_eq(rt.sequencer.phase, "orbit_coast")
	assert_eq(rt.dynamics.config, "orbit")
	assert_true(Bus.get_value("mission.event.sep_booster"))
	assert_eq(Bus.get_value("seq.ind.sep_spcft"), 2)


func test_command_accepted_immediately_after_seco_survives_checkpoint_before_consumption() -> void:
	rt.sequencer.start("insertion")
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	Bus.set_value("ctl.seq.boost_insert_arm", 1)
	Bus.set_value("ctl.seq.sep_spcft", true)
	SimClock.advance(0.02)
	assert_true(Bus.get_value("seq.cmd.sep_spcft"), "20 s thrust-decay wait is procedural, not a relay interlock")
	assert_false(Bus.get_value("mission.event.sep_booster", false), "accepted in SYSTEMS; consumed at next MISSION stage")
	var snap := rt.snapshot()
	assert_true(rt.restore(snap), rt.last_checkpoint_error)
	assert_true(Bus.get_value("seq.cmd.sep_spcft"))
	var events: Array[String] = []
	rt.sequencer.event_fired.connect(func(id: String): events.append(id))
	var r_before: Vec3d = rt.dynamics.orbit.r
	var v_before: Vec3d = rt.dynamics.orbit.v
	SimClock.advance(0.02)
	assert_eq(events, ["sep_booster"])
	assert_eq(rt.sequencer.phase, "orbit_coast")
	assert_lt(rt.dynamics.orbit.r.distance_to(r_before), v_before.length() * 0.025)
	assert_lt(rt.dynamics.orbit.v.sub(v_before).length(), 0.3, "no invented separation impulse")
	var completed := rt.snapshot()
	assert_true(rt.restore(completed), rt.last_checkpoint_error)
	SimClock.advance(0.1)
	assert_eq(events, ["sep_booster"], "restore cannot duplicate separation")


func test_same_runtime_insertion_start_clears_prior_separation_event_and_green() -> void:
	rt.sequencer.start("orbit_coast")
	Bus.set_value("ctl.seq.boost_insert_arm", 1)
	Bus.set_value("elec.bus.oams_squib_1.powered", true)
	seq.publish_state()
	assert_true(Bus.get_value("mission.event.sep_booster"))
	assert_eq(Bus.get_value("seq.ind.sep_spcft"), 2)
	rt.sequencer.start("insertion")
	seq.publish_state()
	assert_false(rt.sequencer.fired.has("sep_booster"))
	assert_false(Bus.get_value("mission.event.sep_booster"))
	assert_null(Bus.get_value("mission.event_get.sep_booster"))
	assert_eq(Bus.get_value("seq.ind.sep_spcft"), 0)
	assert_true(Bus.get_value("mission.event.seco"))
	assert_almost_eq(Bus.get_value("mission.event_get.seco"), 338.0, 1e-9)


func test_restore_preserves_rejected_held_sep_and_unconsumed_fresh_press() -> void:
	rt.sequencer.start("insertion")
	Bus.set_value("ctl.seq.sep_spcft", true)
	SimClock.advance(0.02)
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "unpowered press rejected")
	var held := rt.snapshot()
	assert_true(rt.restore(held), rt.last_checkpoint_error)
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	Bus.set_value("ctl.seq.boost_insert_arm", 1)
	SimClock.advance(0.04)
	assert_false(Bus.get_value("seq.cmd.sep_spcft"), "restore + arm cannot replay rejected held input")
	assert_false(Bus.get_value("mission.event.sep_booster", false))
	# Optional history from older snapshots must also suppress held commands.
	var legacy := rt.snapshot()
	legacy["systems"]["sequence_control"].erase("previous_inputs")
	assert_true(rt.restore(legacy), rt.last_checkpoint_error)
	SimClock.advance(0.02)
	assert_false(Bus.get_value("seq.cmd.sep_spcft"))
	Bus.set_value("ctl.seq.sep_spcft", false)
	SimClock.advance(0.02)
	Bus.set_value("ctl.seq.sep_spcft", true)
	# Snapshot after physical input, before SequenceControl has sampled it.
	var fresh := rt.snapshot()
	assert_true(rt.restore(fresh), rt.last_checkpoint_error)
	SimClock.advance(0.04)
	assert_true(Bus.get_value("mission.event.sep_booster"), "fresh pending edge survives restore")
	assert_eq(rt.sequencer.phase, "orbit_coast")


func test_malformed_sequence_input_history_is_rejected_before_mutation() -> void:
	rt.sequencer.start("insertion")
	var saved_get := SimClock.get_seconds
	for invalid in [[], {"ctl.seq.sep_spcft": 1}, {"ctl.seq.sep_spcft": "true"}]:
		var snap := rt.snapshot()
		snap["systems"]["sequence_control"]["previous_inputs"] = invalid
		assert_false(rt.restore(snap))
		assert_string_contains(rt.last_checkpoint_error, "previous_inputs")
		assert_almost_eq(SimClock.get_seconds, saved_get, 1e-9)
		assert_eq(rt.sequencer.phase, "insertion")


func test_o2_early_selection_is_retained_but_green_waits_for_tr_minus_five() -> void:
	var ecs: Node = rt.systems["environmental_control"]
	Bus.set_value("ctl.elec.squib_batt_3", 1)
	elec.tick(0.0)
	Bus.set_value("mission.retrofire_get_s", 1000.0)
	SimClock.get_seconds = 699.0
	Bus.set_value("ctl.seq.o2_hi_rate", true)
	ecs.tick(0.02)
	seq.tick(0.02)
	Bus.set_value("ctl.seq.o2_hi_rate", false)
	ecs.tick(0.02)
	seq.tick(0.02)
	assert_true(Bus.get_value("seq.o2_hi_rate_selected"), "VI 6-27 permits early selection")
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 0, "VI 6-28 inhibits green before TR-5")
	SimClock.get_seconds = 700.0
	ecs.tick(0.02)
	seq.publish_state()
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 2, "open valve transfers to the powered confirmation latch at TR-5")
	Bus.set_value("ctl.ecs.o2_recock", true)
	ecs.tick(0.02)
	seq.publish_state()
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 1, "unselected TR-5 cue stays amber")
	Bus.set_value("mission.retrofire_get_s", -1.0)
	seq.publish_state()
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 0)
