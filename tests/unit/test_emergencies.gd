extends GutTest

const MAIN := preload("res://scenes/main.tscn")
var main: Node
var drill: Node
var c: Dictionary
var path := ""


func _start(phase := "orbit_coast") -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true
	path = "user://emergency-%s" % Time.get_ticks_usec()
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(path))
	main = MAIN.instantiate()
	main.start_phase = "prelaunch" if phase == "prelaunch" else "orbit_coast"
	main._checkpoint_path = path.path_join("flight.json")
	main._starting_preferences = {"mode": "assisted"}
	if phase != "orbit_coast":
		main._starting_checklist_path = main.FULL_FLIGHT
		main._starting_checkpoint = main.PHASE_JUMPS[phase][1]
	var screen := SubViewport.new()
	screen.size = Vector2i(1280, 720)
	add_child_autofree(screen)
	screen.add_child(main)
	drill = main._ops.pages.Emergencies
	c = main._controls
	SimClock.advance(0.08)


func after_each() -> void:
	await get_tree().process_frame
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _press(item: Node) -> void:
	if "guarded" in item and item.guarded:
		item.set_guard_open(true)
	item.press()
	SimClock.advance(0.06)
	item.release()
	SimClock.advance(0.06)


func test_inverter_trip_needs_reset_and_thruster_needs_restored_attitude_control() -> void:
	_start()
	assert_true(drill.arm("electrical_bus_overload"))
	SimClock.advance(0.1)
	assert_false(Bus.get_value("ctl.elec.cb.ace"))
	assert_true(drill.recovering)
	assert_false(drill.arm("uhf_1_loss"))
	c.CbAce.set_closed(true)
	SimClock.advance(0.1)
	assert_eq(drill.current, "")
	assert_true(Bus.get_value("elec.load.ace.powered"))
	assert_string_contains(drill.last, "recovered")
	c.AttControl.set_position_index(2)
	assert_true(drill.arm("oams_thruster_runaway"))
	SimClock.advance(0.1)
	assert_eq(drill.pending, "oams_thruster_runaway")
	c.AttControl.set_position_index(1)
	SimClock.advance(0.06)
	assert_true(Bus.get_value("ctl.fault.thruster_runaway_active"))
	c.AttControl.set_position_index(2)
	SimClock.advance(0.06)
	assert_true(drill.recovering)
	assert_false(Bus.get_value("ctl.fault.thruster_runaway_active"))
	c.AttControl.set_position_index(1)
	SimClock.advance(0.06)
	assert_eq(drill.current, "")


func test_computer_cannot_recover_until_restarted_and_restores_mid_recovery() -> void:
	_start()
	assert_true(drill.arm("computer_halt"))
	assert_eq(drill.pending, "computer_halt")
	c.ComputerOn.set_position_index(1)
	SimClock.advance(0.1)
	_press(c.StartComp)
	assert_eq(drill.current, "computer_halt")
	assert_false(Bus.get_value("guid.comp.running"))
	c.ComputerOn.set_position_index(0)
	SimClock.advance(0.1)
	c.ComputerOn.set_position_index(1)
	SimClock.advance(0.1)
	assert_true(drill.recovering)
	assert_true(main._flight.save(main._checkpoint_path))
	drill._end()
	assert_true(main._load_flight(main._checkpoint_path))
	assert_true(drill.recovering)
	_press(c.StartComp)
	assert_true(Bus.get_value("guid.comp.running"))
	assert_eq(drill.current, "")
	assert_string_contains(drill.last, "recovered")


func test_platform_reset_and_oxygen_recock() -> void:
	_start()
	c.PlatformMode.set_position_index(4)
	SimClock.advance(0.1)
	drill.level = 2
	assert_true(drill.arm("platform_loss"))
	SimClock.advance(0.1)
	assert_false(Bus.get_value("guid.platform.valid"))
	assert_eq(main._menu.comfort.mode, "authentic")
	c.PlatformMode.set_position_index(1)
	_press(c.PlatformReset)
	assert_true(drill.recovering)
	c.PlatformMode.set_position_index(4)
	SimClock.advance(0.1)
	assert_eq(drill.current, "")
	assert_true(Bus.get_value("guid.platform.valid"))
	assert_eq(main._menu.comfort.mode, "assisted")
	drill.level = 1
	assert_true(drill.arm("ecs_cabin_leak"))
	SimClock.advance(0.1)
	assert_lt(Bus.get_value("sim.faults.cabin_pressure_psia"), 5.0)
	_press(c.O2HiRate)
	assert_true(drill.recovering)
	c.O2Recock.pull()
	SimClock.advance(0.1)
	c.O2Recock.release()
	assert_eq(drill.current, "")
	assert_string_contains(drill.last, "recovered")


func test_failed_motor_reduces_impulse_and_keeps_jettison_guide() -> void:
	_start("retro_prep")
	assert_true(drill.arm("retro_3_out"))
	_press(c.ManFireRetro)
	assert_eq(main._sequencer.phase, "retrofire")
	assert_eq(drill.current, "retro_3_out")
	SimClock.advance(7)
	assert_true(Bus.get_value("mission.event.retro_3"))
	assert_false(Bus.get_value("retro.motor.retro_3.on"))
	SimClock.advance(39)
	assert_true(Bus.get_value("retro.complete"))
	assert_between(Bus.get_value("retro.delta_v_mps"), 72.0, 82.0)
	assert_eq(main._guide.assist.current().get("target"), "RetroJettArm")
	c.RetroJettArm.set_position_index(1)
	_press(c.JettRetro)
	assert_eq(drill.current, "")
	assert_eq(main._sequencer.phase, "coast_to_entry")
	assert_string_contains(drill.last, "Δv")
	assert_string_contains(main._flight.debrief(), "Outside the nominal")
	assert_string_contains(main._flight.debrief(), "misfire")


func test_half_thrust_motor_still_fires() -> void:
	_start("retro_prep")
	assert_true(drill.arm("retro_3_partial"))
	_press(c.ManFireRetro)
	SimClock.advance(7)
	assert_true(Bus.get_value("retro.motor.retro_3.on"))
	SimClock.advance(25)
	assert_true(Bus.get_value("retro.complete"))
	assert_between(Bus.get_value("retro.delta_v_mps"), 87.0, 98.0)


func test_shutdown_and_abort_guide_uses_actual_interlocks() -> void:
	_start("prelaunch")
	assert_true(drill.arm("booster_cutoff"))
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	c.BoostInsertArm.set_position_index(1)
	main._sequencer.inject_event("liftoff")
	SimClock.get_seconds = 120
	SimClock.advance(0.12)
	assert_eq(main._sequencer.phase, "launch_shutdown")
	assert_eq(drill.response()[1], "RetroSquib1")
	for i in range(1, 5):
		c["RetroSquib%d" % i].set_position_index(1)
	c.AbortHandle.set_position_index(1)
	SimClock.advance(0.04)
	c.AbortHandle.set_position_index(2)
	SimClock.advance(0.12)
	assert_eq(main._sequencer.phase, "abort_retrofire")
	assert_eq(drill.current, "")
	assert_true(Bus.get_value("mission.event.abort_salvo", false))
	assert_eq(main._guide.assist.current().get("target"), "seq.ind.jett_retro")
	main._update_messages(0.0)
	assert_true(main._guide.assist.can_fast_forward())
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_F4
	main._ops._input(key)
	assert_true(main._guide.assist.fast_forwarding)
	main._ops._input(key)
	assert_eq(SimClock.rate, 1.0)


func test_drogue_path_uses_separate_emergency_circuit_and_resumes_at_canopy() -> void:
	_start("entry_interface")
	c.LandingArm.set_position_index(1)
	main._sequencer._enter("reentry")
	assert_true(drill.arm("drogue_circuit"))
	Bus.set_value("dyn.alt_m", 12000.0)
	drill._tick(0.0)
	assert_eq(drill.current, "drogue_circuit")
	_press(c.HiAltDrogue)
	assert_false(Bus.get_value("seq.cmd.drogue"))
	assert_eq(main._sequencer.phase, "reentry")
	_press(c.EmergDrogue)
	assert_eq(main._sequencer.phase, "emergency_main_descent")
	assert_eq(drill.current, "")
	assert_eq(main._guide.assist.warning(), "")
	assert_eq(main._guide.assist.current().get("target"), "recovery.main_full_open")
