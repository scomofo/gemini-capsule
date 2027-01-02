## Run the real guide, cockpit controls and power network. For the long
## energy check, bound adapter consumption analytically and sample the
## low-charge end state with the ordinary 1 s electrical solver.
extends GutTest

const MAIN := preload("res://scenes/main.tscn")
const COAST := preload("res://src/operations/coast.gd")
const FIXTURE := "res://assets/data/missions/gemini_4/checkpoints/orbit_coast.json"
var main: Node
var assist: Node
var warp: Node
var path: String


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true
	path = "user://historical-test-%s" % Time.get_ticks_usec()
	DirAccess.make_dir_absolute(ProjectSettings.globalize_path(path))
	main = MAIN.instantiate()
	main._checkpoint_path = path.path_join("flight.json")
	main._starting_preferences = {"mode":"assisted"}
	add_child_autofree(main)
	assist = main._guide.assist
	warp = main._ops.warp
	SimClock.advance(0.04)


func after_each() -> void:
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path.path_join(file)))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _pilot_step() -> void:
	var step: Dictionary = assist.current()
	if step.get("action") != "set_control":
		fail_test("Expected an actionable switch, got " + str(step))
		return
	var control: Node = main._controls[step.target]
	var position: int = control.labels.find(step.value)
	assert_gte(position,0,step.target)
	control.set_position_index(position)
	SimClock.advance(0.04)


func _from_separation(duration: int) -> void:
	assert_true(main._load_flight(FIXTURE))
	warp.restore({"duration":duration})
	main._guide.select_index(main.CHECKLISTS.find(main.FULL_FLIGHT))
	SimClock.advance(0.04)


func test_historical_switches_are_observed_and_warp_hands_back_to_retro() -> void:
	_from_separation(2)
	var index: int = assist.step
	assert_true(assist.coast_pending())
	assert_eq(assist.current().target,"BusTie1")
	assert_false(assist.can_fast_forward())
	var row := {"at":warp.assist.coast_until,"label":"Retro preparation"}
	assert_false(warp.start(row))
	assert_eq(SimClock.rate,1.0)
	assert_eq(int(Bus.get_value("ctl.elec.bus_tie_1")),0)
	for id in ["BusTie1","MainBatt1","MainBatt2","MainBatt3","CtlPwrOams","PlatformMode"]:
		assert_eq(assist.current().target,id)
		_pilot_step()
	assert_eq(assist.current().target,"time.get_s")
	assert_eq(assist.step,index,"The prompt must not renumber saved full-flight steps")
	assert_eq(warp.blocked(),"")
	assert_true(warp.start(row))
	assert_eq(SimClock.rate,1000.0)
	SimClock.advance(2.1)
	assert_true(warp.active())
	var saved: Dictionary = assist.guide_state()
	warp.cancel("")
	main._guide.select_index(main.CHECKLISTS.find(main.FULL_FLIGHT))
	assert_true(assist.resume_guide(saved))
	assert_eq(assist.current().target,"time.get_s")
	assert_eq(assist.step,index)
	# Put the simulated clock just before the end of the planned coast.
	SimClock.get_seconds = row.at - 1.0
	assert_true(warp.start(row))
	SimClock.advance(1.1)
	assert_false(warp.active())
	assert_eq(SimClock.rate,1.0)
	assert_eq(assist.current().target,"MainBatt1")
	assert_eq(assist.current().value,"ON")
	for i in 4:
		_pilot_step()
	assert_eq(assist.current().target,"Stack1A","Mains before adapter shutdown")


func test_direct_orbit_can_open_setup_from_event_picker() -> void:
	main._ops.open("Missions")
	var page: Node = main._ops.pages.Missions
	var selected := -1
	for i in page._warps.size():
		if page._warps[i].label == "Historical retro preparation":
			selected = i
	assert_gte(selected,0)
	if selected < 0:
		return
	var row: Dictionary = page._warps[selected]
	assert_false(warp.start(row))
	page._destination.select(selected)
	page._update_warp()
	assert_true(page._power.visible)
	assert_true(page._warp.disabled)
	page._power.pressed.emit()
	assert_eq(assist.proc.id,assist.FLIGHT.PREP)
	assert_eq(assist.current().target,"BusTie1")
	assert_eq(assist.step,0)
	for i in COAST.LONG_COAST.size():
		if assist.current().action == "wait_until":
			break
		_pilot_step()
	assert_eq(assist.current().target,"time.get_s")
	assert_eq(warp.blocked(row.at),"")
	main._ops.open("Missions")
	assert_eq(page._warps[page._destination.selected].label,"Retro preparation")
	page._warp.pressed.emit()
	assert_true(warp.active())
	main._controls.BusTie1.set_position_index(0)
	SimClock.advance(0.04)
	assert_false(warp.active())
	assert_eq(assist.current().target,"BusTie1")


func test_one_orbit_and_practice_avoid_long_coast_switches() -> void:
	_from_separation(1)
	assert_almost_eq(assist.coast_until, float(Bus.get_value("mission.event_get.sep_booster")) + 5400.0,0.001)
	assert_eq(assist.current().target,"time.get_s")
	assert_eq(warp.blocked(),"")
	warp.restore({"duration":0})
	assert_false(assist.coast_pending())
	assert_eq(assist.current().section,"Retro preparation")


func test_recovery_after_the_injected_fault_clears_still_blocks_warp() -> void:
	var drill: Node = main._ops.pages.Emergencies
	assert_true(drill.arm("electrical_bus_overload"))
	SimClock.advance(0.04)
	assert_true(drill.recovering)
	assert_eq(Bus.get_value("sim.faults.count"),0)
	assert_false(warp.start({"at":100.0,"label":"Test"}))
	main._controls.CbAce.set_closed(true)
	SimClock.advance(0.04)
	assert_eq(warp.blocked(),"")


func test_electrical_supply_during_long_coast_and_transfer_to_reentry_batteries() -> void:
	_from_separation(2)
	for i in COAST.LONG_COAST.size():
		if assist.current().action == "wait_until":
			break
		_pilot_step()
	var electrical: Node = main._runtime.systems.electrical
	var hours: float = (assist.coast_until - SimClock.get_seconds)/3600.0
	# Conservatively place the entire connected demand on the six adapter
	# stacks. The tied squib battery also supplies some of this load.
	var demand := float(Bus.get_value("elec.bus.main.amps")) + float(Bus.get_value("elec.bus.common_control.amps"))
	assert_gt(demand, 10.0)
	var ah: Dictionary = electrical.charge_ah
	for i in range(1,7):
		var key := "adapter_batt_%d"%i
		ah[key] -= hours*demand/6
		assert_gt(float(ah[key]),80.0,"Above the adapter discharge knee")
	# Evaluate the powered diode path even with no usable squib charge.
	for i in range(1,4):
		ah["squib_batt_%d"%i] = 0.0
	electrical.tick(1.0)
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_true(Bus.get_value("elec.bus.oams_squib_1.powered"))
	for i in range(1,5):
		assert_gt(float(ah["main_batt_%d"%i]),44.0)
		main._controls["MainBatt%d"%i].set_position_index(2)
	Bus.set_value("seq.config","retro")
	electrical.tick(1.0)
	assert_true(Bus.get_value("elec.bus.main.powered"))
	assert_true(Bus.get_value("elec.bus.common_control.powered"))
	assert_true(Bus.get_value("elec.bus.oams_squib_1.powered"))


func test_crew_separation_enters_power_setup_and_reloads_the_automatic_save() -> void:
	main._sequencer.start("insertion")
	main._controls.BoostInsertArm.set_position_index(1)
	SimClock.get_seconds += 20.1
	warp.restore({"duration":2})
	main._guide.select_index(main.CHECKLISTS.find(main.FULL_FLIGHT))
	SimClock.advance(0.04)
	assert_eq(assist.current().target,"SepSpcft")
	Bus.set_value("ctl.seq.sep_spcft",true)
	SimClock.advance(0.04)
	Bus.set_value("ctl.seq.sep_spcft",false)
	assert_eq(main._sequencer.phase,"orbit_coast")
	assert_eq(assist.current().target,"BusTie1")
	assert_true(assist.coast_pending())
	var save_path: String = main._flight._path("orbit_coast")
	assert_true(FileAccess.file_exists(save_path))
	warp.restore({"duration":0})
	assert_true(main._load_flight(save_path))
	assert_eq(warp.duration,2)
	assert_eq(assist.current().target,"BusTie1")
	assert_eq(assist.current().section,"Long coast · Preserve power")
