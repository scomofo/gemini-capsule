## SC-4 SEDR 300 IV 4-35..48. Exercise actual runtime owners and source circuits.
extends GutTest

const FEEDS := preload("res://src/systems/sequence_feeds.gd")
var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	var holder: Node = add_child_autofree(Node.new())
	rt = SimRuntime.build(holder, "", false)
	rt.sequencer.start("prelaunch")


func _launch() -> void:
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	Bus.set_value("ctl.seq.boost_insert_arm", 1)
	for i in range(1, 5):
		Bus.set_value("ctl.seq.retro_squib_%d" % i, 1)
	rt.sequencer.inject_event("liftoff")
	SimClock.get_seconds = 100.0
	SimClock.advance(0.02)


func _abort() -> void:
	Bus.set_value("ctl.seq.abort_handle", 2)
	SimClock.advance(0.06)


func test_shutdown_exits_scripted_ascent_without_separation_or_engine_restart() -> void:
	_launch()
	Bus.set_value("ctl.seq.abort_handle", 1)
	SimClock.advance(0.06)
	assert_eq(rt.sequencer.phase, "launch_shutdown")
	assert_false(rt.dynamics.driven)
	assert_true(rt.sequencer.fired.has("boost_shutdown"))
	assert_false(rt.sequencer.fired.has("sep_equip"))
	assert_eq(rt.dynamics.config, "launch")
	assert_eq(rt.dynamics.accel_g, 0.0)
	Bus.set_value("ctl.seq.abort_handle", 0)
	SimClock.get_seconds = 339.0
	SimClock.advance(0.02)
	assert_eq(rt.sequencer.phase, "launch_shutdown", "nominal SECO cannot silently resume launch")
	assert_false(rt.sequencer.fired.has("seco"))
	assert_false(rt.dynamics.driven)


func test_shutdown_either_redundant_feed_works_both_open_block() -> void:
	_launch()
	Bus.set_value("ctl.elec.cb.boost_cutoff_1", false)
	Bus.set_value("ctl.elec.cb.boost_cutoff_2", false)
	Bus.set_value("ctl.seq.abort_handle", 1)
	SimClock.advance(0.06)
	assert_eq(rt.sequencer.phase, "launch")
	var saved := rt.snapshot()
	for circuit in ["boost_cutoff_1", "boost_cutoff_2"]:
		assert_true(rt.restore(saved), rt.last_checkpoint_error)
		Bus.set_value("ctl.elec.cb." + circuit, true)
		SimClock.advance(0.06)
		assert_eq(rt.sequencer.phase, "launch_shutdown", "maintained contact picks up through " + circuit)


func test_abort_separates_z70_activates_rcs_and_salvo_fires_with_retro_power_safe() -> void:
	_launch()
	var before_prop: float = rt.dynamics.propellant["RETRO"]
	_abort()
	assert_eq(rt.sequencer.phase, "abort_retrofire")
	assert_eq(rt.dynamics.config, "retro")
	assert_false(rt.dynamics.driven)
	for id in ["abort_initiated", "sep_oams_line", "sep_elec", "sep_equip", "abort_separation", "abort_salvo"]:
		assert_true(rt.sequencer.fired.has(id), id)
	assert_false(rt.sequencer.fired.has("sep_booster"), "abort Z70 is not normal Z13 separation")
	assert_true(Bus.get_value("seq.rcs_activated"))
	assert_false(rt.dynamics.system_available("OAMS"))
	assert_false(Bus.get_value("elec.adapter.interface_connected"))
	var at: float = rt.sequencer.fired["retro_1"]
	for i in range(1, 5):
		assert_eq(rt.sequencer.fired["retro_%d" % i], at, "all four ignition GETs must match")
		assert_true(Bus.get_value("retro.motor.retro_%d.on" % i))
	assert_lt(rt.dynamics.propellant["RETRO"], before_prop)
	assert_gt(rt.dynamics.last_force_body.length(), 0.0, "motors exert actual force")
	assert_false(FEEDS.armed("landing"), "SC-4 abort relays do not arm LANDING")


func test_blocked_bia_prevents_abort_then_held_contact_picks_up() -> void:
	_launch()
	Bus.set_value("ctl.elec.cb.boost_insert_1", false)
	Bus.set_value("ctl.elec.cb.boost_insert_2", false)
	_abort()
	assert_eq(rt.sequencer.phase, "launch_shutdown", "independent shutdown feed still works")
	assert_false(Bus.get_value("seq.rcs_activated"))
	Bus.set_value("ctl.elec.cb.boost_insert_1", true)
	SimClock.advance(0.06)
	assert_eq(rt.sequencer.phase, "abort_retrofire")


func test_retro_sequence_breaker_failure_allows_rcs_but_blocks_z70() -> void:
	_launch()
	Bus.set_value("ctl.elec.cb.retro_seq_1", false)
	Bus.set_value("ctl.elec.cb.retro_seq_2", false)
	_abort()
	assert_true(Bus.get_value("seq.rcs_activated"))
	assert_false(rt.sequencer.fired.has("sep_equip"))
	assert_false(rt.sequencer.fired.has("retro_1"))
	Bus.set_value("ctl.elec.cb.retro_seq_1", true)
	SimClock.advance(0.06)
	assert_true(rt.sequencer.fired.has("sep_equip"))


func test_auto_feed_and_each_motor_arm_are_not_bypassed_by_abort() -> void:
	_launch()
	Bus.set_value("ctl.elec.cb.retro_auto", false)
	Bus.set_value("ctl.seq.retro_squib_2", 0)
	_abort()
	assert_true(rt.sequencer.fired.has("sep_equip"))
	assert_false(rt.sequencer.fired.has("abort_salvo"))
	assert_false(rt.sequencer.fired.has("retro_1"))
	Bus.set_value("ctl.elec.cb.retro_auto", true)
	SimClock.advance(0.06)
	assert_true(rt.sequencer.fired.has("retro_1"))
	assert_false(rt.sequencer.fired.has("retro_2"))
	SimClock.advance(20.0)
	assert_false(rt.sequencer.fired.has("retro_2"), "normal staggered schedule must not fire a SAFE motor")
	Bus.set_value("ctl.seq.retro_squib_2", 1)
	SimClock.advance(0.06)
	assert_true(rt.sequencer.fired.has("retro_2"))


func test_no_common_control_allows_abort_separation_but_not_salvo() -> void:
	_launch()
	Bus.set_value("ctl.elec.squib_batt_1", 0)
	Bus.set_value("ctl.elec.bus_tie_1", 1)
	_abort()
	assert_false(rt.sequencer.fired.has("boost_shutdown"))
	assert_true(rt.sequencer.fired.has("sep_equip"))
	assert_true(Bus.get_value("seq.rcs_activated"))
	assert_false(rt.sequencer.fired.has("retro_1"))
	Bus.set_value("ctl.elec.squib_batt_3", 1)
	SimClock.advance(0.06)
	assert_true(rt.sequencer.fired.has("retro_1"))


func test_pending_abort_and_mid_burn_checkpoints_replay_without_duplicate_pyros() -> void:
	_launch()
	Bus.set_value("ctl.seq.abort_handle", 2)
	SimClock.advance(0.02)
	assert_false(rt.sequencer.fired.has("sep_equip"), "accepted command is pending mission stage")
	var pending := rt.snapshot()
	SimClock.advance(0.1)
	var expected := rt.snapshot()
	assert_true(rt.restore(pending), rt.last_checkpoint_error)
	SimClock.advance(0.1)
	assert_eq(rt.snapshot(), expected)
	var burn := rt.snapshot()
	SimClock.advance(0.2)
	expected = rt.snapshot()
	assert_true(rt.restore(burn), rt.last_checkpoint_error)
	SimClock.advance(0.2)
	assert_eq(rt.snapshot(), expected, "no double firing or propellant consumption on restore")


func test_mode_iii_shutdown_then_normal_separation_keeps_current_state() -> void:
	_launch()
	Bus.set_value("ctl.seq.abort_handle", 1)
	SimClock.advance(0.06)
	Bus.set_value("ctl.seq.sep_spcft", true)
	SimClock.advance(0.06)
	assert_eq(rt.sequencer.phase, "orbit_coast")
	assert_true(rt.sequencer.fired.has("sep_booster"))
	assert_false(rt.sequencer.fired.has("retro_1"))
	assert_lt(SimClock.get_seconds, 101.0, "manual abort mode III does not reseed nominal insertion GET")


func test_all_feed_definitions_gate_their_own_breaker_and_source() -> void:
	for bus in ["main", "common_control", "oams_squib_1", "oams_squib_2"]:
		Bus.set_value("elec.bus." + bus + ".powered", true)
	for arm in ["boost_insert_arm", "retro_power_arm", "landing_arm"]:
		Bus.set_value("ctl.seq." + arm, 1)
	for id in FEEDS.definitions():
		var feed: Dictionary = FEEDS.definitions()[id]
		assert_true(FEEDS.powered(id), id)
		Bus.set_value(feed["breaker"], false)
		assert_false(FEEDS.powered(id), id + " opened")
		Bus.set_value(feed["breaker"], true)
		Bus.set_value("elec.bus." + feed["bus"] + ".powered", false)
		assert_false(FEEDS.powered(id), id + " dead source")
		Bus.set_value("elec.bus." + feed["bus"] + ".powered", true)


func test_abort_rcs_control_feed_is_an_interlock_before_separation() -> void:
	_launch()
	Bus.set_value("ctl.elec.cb.rcs_squib_1", false)
	Bus.set_value("ctl.elec.cb.rcs_squib_2", false)
	_abort()
	assert_false(Bus.get_value("seq.rcs_activated"))
	assert_false(rt.sequencer.fired.has("sep_equip"))
	Bus.set_value("ctl.elec.cb.rcs_squib_1", true)
	SimClock.advance(0.06)
	assert_true(rt.sequencer.fired.has("sep_equip"))


func test_normal_manual_auto_and_landing_commands_use_separate_feeds() -> void:
	_launch()
	var seq: Node = rt.systems["sequence_control"]
	Bus.set_value("ctl.seq.retro_power_arm", 1)
	Bus.set_value("ctl.elec.cb.retro_man", false)
	Bus.set_value("ctl.seq.man_fire_retro", true)
	seq.tick(0.0)
	assert_false(Bus.get_value("seq.cmd.retro_fire"))
	Bus.set_value("ctl.seq.arm_auto_retro", true)
	seq.tick(0.0)
	assert_true(Bus.get_value("seq.auto_retro_armed"), "AUTO does not depend on the manual breaker")
	Bus.set_value("ctl.elec.cb.retro_auto", false)
	seq.publish_state()
	assert_false(Bus.get_value("seq.auto_retro_armed"), "opening AUTO removes the effective timer path")
	Bus.set_value("ctl.seq.landing_arm", 1)
	Bus.set_value("ctl.elec.cb.landing_seq_1", false)
	Bus.set_value("ctl.elec.cb.landing_seq_2", false)
	Bus.set_value("ctl.seq.hi_alt_drogue", true)
	seq.tick(0.0)
	assert_false(Bus.get_value("seq.cmd.drogue"))
	Bus.set_value("ctl.seq.hi_alt_drogue", false)
	seq.tick(0.0)
	Bus.set_value("ctl.elec.cb.landing_seq_1", true)
	Bus.set_value("ctl.elec.squib_batt_1", 0)
	Bus.set_value("ctl.elec.bus_tie_1", 1)
	rt.systems["electrical"].tick(0.0)
	assert_false(FEEDS.bus("common_control"))
	Bus.set_value("ctl.seq.hi_alt_drogue", true)
	seq.tick(0.0)
	assert_true(Bus.get_value("seq.cmd.drogue"), "documented squib path has no invented Common Control series interlock")


func test_o2_and_tr5_breakers_are_independent_and_retained_latches_survive() -> void:
	_launch()
	var ecs: Node = rt.systems["environmental_control"]
	Bus.set_value("mission.retrofire_get_s", SimClock.get_seconds + 299.0)
	Bus.set_value("ctl.elec.cb.tr5", false)
	Bus.set_value("ctl.seq.o2_hi_rate", true)
	ecs.tick(0.0)
	assert_true(ecs.valve_open)
	assert_false(ecs.reentry_mode)
	Bus.set_value("ctl.elec.cb.tr5", true)
	ecs.tick(0.0)
	assert_true(ecs.disconnect_latched)
	Bus.set_value("ctl.elec.cb.o2_hi_rate", false)
	Bus.set_value("ctl.ecs.o2_recock", true)
	ecs.tick(0.0)
	assert_false(ecs.valve_open, "mechanical cable works with breaker open")
	assert_true(ecs.disconnect_latched, "electrical reset cannot operate through an open O2 breaker")
	Bus.set_value("ctl.elec.cb.o2_hi_rate", true)
	ecs.tick(0.0)
	assert_false(ecs.disconnect_latched)


func test_cb6_1_normal_light_feed_is_separate_from_main_bus_lamp_test() -> void:
	_launch()
	Bus.set_value("ctl.elec.cb.seq_lights", false)
	rt.systems["electrical"].tick(0.0)
	assert_false(Bus.get_value("elec.feed.seq_lights.powered"))
	assert_true(Bus.get_value("elec.bus.main.powered"), "test supply remains available")
	Bus.set_value("ctl.seq.landing_arm", 1)
	Bus.set_value("dyn.alt_m", 3000.0)
	rt.systems["sequence_control"].publish_state()
	assert_false(Bus.get_value("seq.ind.40k"))
	Bus.set_value("ctl.elec.cb.seq_lights", true)
	Bus.set_value("ctl.elec.cb.para_control", false)
	rt.systems["sequence_control"].publish_state()
	assert_false(Bus.get_value("seq.ind.40k"), "CB5-80 arms the barostat relay")
	Bus.set_value("ctl.elec.cb.para_control", true)
	rt.systems["sequence_control"].publish_state()
	assert_true(Bus.get_value("seq.ind.40k"))


func test_abort_jettison_is_manual_then_enters_existing_recovery_path() -> void:
	_launch()
	_abort()
	var at: float = rt.sequencer.fired["abort_salvo"]
	Bus.set_value("ctl.seq.retro_jett_arm", 1)
	Bus.set_value("ctl.seq.jett_retro", true)
	SimClock.advance(0.06)
	assert_false(rt.sequencer.fired.has("sep_retro"))
	Bus.set_value("ctl.seq.jett_retro", false)
	SimClock.advance(0.02)
	SimClock.get_seconds = at + 45.1
	SimClock.advance(0.02)
	assert_false(rt.sequencer.fired.has("sep_retro"), "cue alone does not jettison")
	Bus.set_value("ctl.seq.jett_retro", true)
	SimClock.advance(0.1)
	assert_true(rt.sequencer.fired.has("sep_retro"))
	assert_eq(rt.dynamics.config, "reentry")
	assert_true(rt.sequencer.phase in ["coast_to_entry", "reentry"])
	assert_false(rt.dynamics.system_available("RETRO"))


func test_low_abort_jettison_delay_and_invalid_checkpoint_value() -> void:
	_launch()
	Bus.set_value("dyn.alt_m", 6000.0)
	Bus.set_value("ctl.seq.abort_handle", 2)
	rt.systems["sequence_control"].tick(0.0)
	assert_eq(rt.systems["sequence_control"].abort_jett_delay_s, 7.0)
	var saved := rt.snapshot()
	var corrupt := saved.duplicate(true)
	corrupt.systems.sequence_control.abort_jett_delay_s = -1.0
	assert_false(rt.restore(corrupt))
	assert_eq(rt.snapshot(), saved)
	SimClock.advance(0.06)
	assert_true(rt.restore(saved), rt.last_checkpoint_error)
	assert_eq(rt.systems["sequence_control"].abort_jett_delay_s, 7.0)
	SimClock.advance(0.06)
	var at: float = rt.sequencer.fired["abort_salvo"]
	Bus.set_value("ctl.seq.retro_jett_arm", 1)
	SimClock.get_seconds = at + 6.9
	Bus.set_value("ctl.seq.jett_retro", true)
	SimClock.advance(0.06)
	assert_false(rt.sequencer.fired.has("sep_retro"), "early mode I-II press remains inhibited")
	Bus.set_value("ctl.seq.jett_retro", false)
	SimClock.advance(0.02)
	SimClock.get_seconds = at + 7.1
	Bus.set_value("ctl.seq.jett_retro", true)
	SimClock.advance(0.06)
	assert_true(rt.sequencer.fired.has("sep_retro"), "mode I-II permits a fresh press after seven seconds")


func test_fresh_runtime_restore_of_abort_does_not_repeat_separation_or_salvo() -> void:
	_launch()
	_abort()
	var saved := rt.snapshot()
	SimClock.advance(0.2)
	var expected := rt.snapshot()
	Bus.reset()
	SimClock.reset()
	var holder: Node = add_child_autofree(Node.new())
	var fresh := SimRuntime.build(holder, "", false)
	assert_true(fresh.restore(saved), fresh.last_checkpoint_error)
	SimClock.advance(0.2)
	assert_eq(fresh.snapshot(), expected)


func test_installed_breakers_and_sparse_restore_use_the_source_channels() -> void:
	var holder: Node = add_child_autofree(Node.new())
	var installed := SimRuntime.build(holder, "", true)
	installed.sequencer.start("orbit_coast")
	installed.controls["MainBatt1"].set("position_index", 1)
	installed.controls["SquibBatt1"].set("position_index", 2)
	installed.controls["SquibBatt2"].set("position_index", 2)
	for control in ["BoostInsertArm", "RetroPowerArm", "LandingArm"]:
		installed.controls[control].set("position_index", 1)
	installed.systems["electrical"].tick(0.0)
	var index := 0
	for id in FEEDS.definitions():
		index += 1
		var control: Node = installed.controls["CbSeqFeed%d" % index]
		assert_eq(control.channel, FEEDS.definitions()[id]["breaker"])
		assert_eq(control.rated_amps, 0.0, "rating remains unknown")
		assert_true(FEEDS.powered(id), id)
		# Lever switch/breakers open downward; push-pull breakers open by pulling.
		var opens := -1 if control.get_script().resource_path.ends_with("switch_breaker.gd") else 1
		control.actuate(opens)
		assert_false(FEEDS.powered(id), id + " cockpit breaker opening interrupts its feed")
		control.actuate(-opens)
		assert_true(FEEDS.powered(id))
	var breaker: Node = installed.controls["CbSeqFeed1"]
	breaker.actuate(-1)
	var saved := installed.snapshot()
	saved.controls.erase("CbSeqFeed1")
	breaker.actuate(1)
	assert_true(installed.restore(saved), installed.last_checkpoint_error)
	assert_false(breaker.closed)
	assert_false(FEEDS.powered("boost_cutoff_1"))
