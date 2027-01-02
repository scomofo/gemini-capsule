## User-armed scenarios. The original three scripted drills remain available.
extends VBoxContainer

const UI := preload("res://src/operations/kit.gd")
const REPORT := preload("res://src/mission/flight_report.gd")
const MODES := ["Training", "Operational", "Expert"]
# Exercise, trigger phase, observable symptom, recovery, first useful control.
const CASES := {
	"uhf_1_loss": ["UHF 1 receiver loss", "orbit_coast", "Primary radio silent", "Select UHF NO.2 and verify the backup has power.", "UhfSel"],
	"computer_halt": ["Guidance computer halt", "orbit_coast", "Computer has stopped", "Switch COMPUTER off to reset, then ON and press START COMP.", "ComputerOn"],
	"platform_loss": ["Inertial platform failure", "orbit_coast", "No attitude reference", "Verify platform power. Put PLATFORM in CAGE, then press RESET. Return to BEF.", "PlatformMode"],
	"oams_thruster_runaway": ["Stuck attitude thruster", "orbit_coast", "Uncommanded rotation", "Centre both sticks and select ATT CONTROL DIRECT to isolate the disturbance. Return to RATE CMD.", "AttControl"],
	"electrical_bus_overload": ["ACME inverter overload", "orbit_coast", "ACE power lost", "Wait for the ACME INV breaker to trip. Reset after the overload clears.", "CbAce"],
	"ecs_cabin_leak": ["Cabin pressure loss", "orbit_coast", "Cabin pressure falling", "Select O2 HI RATE, verify flow and then use RECOCK.", "O2HiRate"],
	"retro_3_out": ["Retro motor 3 misfire", "retro_prep", "Motor 3 has no thrust", "Compare final velocity change with the nominal 100–112 m/s. Jettison at the cue. Review your ground track or retry.", "RetroJettArm"],
	"retro_3_partial": ["Retro motor 3 at half thrust", "retro_prep", "Motor 3 underperformance", "Monitor the burn and jettison cue. Review the changed orbit or retry from the checkpoint.", "RetroJettArm"],
	"drogue_circuit": ["Drogue deployment failure", "reentry", "Primary deployment circuit open", "Keep LANDING armed. At the 10.6K indication use EMERG 10.6K DROGUE, then verify the main canopy.", "EmergDrogue"],
	"booster_cutoff": ["Launch abort", "launch", "Unexpected booster shutdown", "Arm RETRO SQUIB 1–4. Verify BOOST-INSERT and squib power. Move ABORT CONTROL through SHUTDOWN to ABORT, then verify RCS and separation.", "AbortHandle"]
}
var main: Node
var faults: FaultInjection
var level := 0
var pending := ""
var current := ""
var last := ""
var started := 0.0
var _original_mode := ""
var _choice: OptionButton
var _difficulty: OptionButton
var _brief: Label
var _status: Label
var _response: Label
var _arm: Button
var _cancel: Button
var _locate: Button
var _reveal: Button
var _index := 0
var _delay := 0.0
var _hidden_case := false
var _computer_off := false
var recovering := false
const RESTORE := {
	"platform_loss": ["Restore PLATFORM to BEF. Check attitude reference.", "PlatformMode"],
	"computer_halt": ["Power restored. Press START COMP and verify the lamp.", "StartComp"],
	"electrical_bus_overload": ["Overload isolated. Reset ACME INV and verify power.", "CbAce"],
	"ecs_cabin_leak": ["Leak isolated. Pull O2 HI RATE RECOCK to close the valve.", "O2Recock"],
	"oams_thruster_runaway": ["Disturbance isolated. Return ATT CONTROL to RATE CMD.", "AttControl"]
}


func setup(owner_main: Node) -> void:
	main = owner_main
	faults = main._runtime.systems.fault_injection
	var card := UI.card(self)
	UI.line(card, "EMERGENCY TRAINING     /     SIMULATED FAULTS", 14, UI.MINT)
	var row := UI.row(card)
	var items := ["Surprise · orbital systems"]
	for key in CASES:
		items.append(CASES[key][0])
	_choice = UI.choice(row, items, _select)
	_difficulty = UI.choice(row, MODES, _select_level)
	_difficulty.size_flags_stretch_ratio = 0.5
	_brief = UI.line(card, "", 16, UI.DIM)
	var actions := UI.flow(card)
	_arm = UI.button(actions, "Arm exercise", _start)
	_cancel = UI.button(actions, "End exercise", _end)
	_status = UI.line(self, "", 20, UI.AMBER)
	_response = UI.line(self)
	var tools := UI.flow(self)
	_reveal = UI.button(tools, "Show recovery procedure", _reveal_response)
	_locate = UI.button(tools, "Locate", _find)
	UI.line(self, "Training explains the response. Operational gives you the indications and a procedure on request. Expert hides assistance while the fault is active. Choose Surprise to practise diagnosis without knowing the fault in advance.", 15, UI.DIM)
	UI.line(self, "These are simplified exercises. A computer halt is inspired by Gemini IV. The other failures are hypothetical for this flight. Ending a drill removes the injected fault. It cannot reverse a burn, release a parachute or undo a separation.", 15, UI.DIM)
	SimClock.ticked.connect(_tick)
	_refresh()


func _exit_tree() -> void:
	if SimClock.ticked.is_connected(_tick):
		SimClock.ticked.disconnect(_tick)


func snapshot() -> Dictionary:
	return {"next": pending, "case": current, "level": level, "original": _original_mode, "start": started,
		"off": _computer_off, "recovering": recovering, "hidden": _hidden_case, "result": last}


func restore(d: Dictionary) -> void:
	_restore_mode()
	level = clampi(int(d.level), 0, 2) if d.get("level") is float or d.get("level") is int else 0
	pending = str(d.get("next", ""))
	current = str(d.get("case", ""))
	recovering = d.get("recovering") == true and RESTORE.has(current) and not faults.is_fault_active(current)
	if not CASES.has(current) or (not recovering and not faults.is_fault_active(current)):
		current = ""
	if not CASES.has(pending) or current != "":
		pending = ""
	_hidden_case = d.get("hidden") == true
	_computer_off = d.get("off") == true
	started = float(d.start) if d.get("start") is float or d.get("start") is int else SimClock.get_seconds
	last = str(d.get("result", "")).left(300)
	_difficulty.select(level)
	var key := current if current != "" else pending
	if key != "":
		_index = 0 if _hidden_case else CASES.keys().find(key) + 1
		_choice.select(_index)
	if current != "":
		_apply_mode()
	_refresh()


func _select(index: int) -> void:
	_index = index
	_refresh()


func _select_level(index: int) -> void:
	level = index
	_refresh()


func _start() -> void:
	var id: String
	if _index == 0:
		var pool := ["uhf_1_loss", "oams_thruster_runaway", "ecs_cabin_leak", "platform_loss"]
		if Bus.get_value("elec.load.ace.powered", false):
			pool.append("electrical_bus_overload")
		if main._sequencer.phase == "orbit_coast":
			pool = pool.filter(func(key): return requirement(key).is_empty())
			if pool.is_empty():
				last = "Prepare a powered spacecraft or choose a specific exercise."
				_refresh()
				return
		id = pool.pick_random()
	else:
		id = CASES.keys()[_index - 1]
	if arm(id, _index == 0):
		_refresh()
		if current != "":
			main._ops.close()


func arm(id: String, blind := false) -> bool:
	if not CASES.has(id) or not pending.is_empty() or not current.is_empty() or not faults.active_faults.is_empty():
		return false
	if main._flight._surprise_at >= 0 or main._flight._drill != "" or main._guide.assist.proc.get("training", false):
		last = "Finish the current exercise or select a normal flight guide first."
		_refresh()
		return false
	var phase: String = main._sequencer.phase
	var order := ["prelaunch", "launch", "insertion", "orbit_coast", "retro_prep", "retrofire", "coast_to_entry", "reentry"]
	if phase not in order or order.find(phase) > order.find(CASES[id][1]) or (phase == "launch" and id == "booster_cutoff" and SimClock.get_seconds > 250):
		last = "Start " + REPORT.phase_name(CASES[id][1]) + " or an earlier phase from Missions."
		_refresh()
		return false
	pending = id
	_hidden_case = blind
	last = ""
	_tick(0.0)
	return true


func _apply_mode() -> void:
	_original_mode = main._menu.comfort.mode
	if level == 0:
		main._menu.comfort.mode = "guided"
		main._menu.comfort.update_from_bus()
	elif level == 2:
		main._menu.comfort.mode = "authentic"
		main._menu.comfort.update_from_bus()
	elif level == 1:
		main._menu.comfort.mode = "assisted"
		main._menu.comfort.update_from_bus()


func _restore_mode() -> void:
	if _original_mode in ["guided", "assisted", "authentic"]:
		main._menu.comfort.mode = _original_mode
		main._menu.comfort.update_from_bus()
	_original_mode = ""


func requirement(id: String) -> String:
	match id:
		"computer_halt":
			if not Bus.get_value("guid.comp.running", false):
				return "Turn COMPUTER on, then press START COMP to arm the fault."
		"platform_loss":
			if not Bus.get_value("guid.platform.valid", false):
				return "Select PLATFORM BEF with platform power for this drill."
		"oams_thruster_runaway":
			if Bus.get_value("ctl.ace.mode") != 2:
				return "Select ATT CONTROL RATE CMD to start."
		"uhf_1_loss":
			if not Bus.get_value("elec.load.uhf_1.powered", false):
				return "Power UHF NO.1 to start."
		"electrical_bus_overload":
			if not Bus.get_value("elec.load.ace.powered", false):
				return "Power ACME INV to start."
		"ecs_cabin_leak":
			if Bus.get_value("ecs.o2.high_rate_open", false):
				return "Recock the O2 HI RATE valve before starting."
	return ""


func response() -> Array:
	if recovering:
		return RESTORE[current]
	if current == "booster_cutoff":
		for i in range(1, 5):
			if Bus.get_value("ctl.seq.retro_squib_%d" % i, 0) != 1:
				return ["Arm RETRO SQUIB %d for the abort salvo. Check BOOST-INSERT before ABORT." % i, "RetroSquib%d" % i]
	return [CASES[current][3], CASES[current][4]]


func _recovered() -> bool:
	match current:
		"platform_loss": return Bus.get_value("ctl.platform.mode") == 4 and Bus.get_value("guid.platform.valid", false)
		"computer_halt": return Bus.get_value("guid.comp.running", false)
		"oams_thruster_runaway": return Bus.get_value("ctl.ace.mode") == 2
		"electrical_bus_overload": return Bus.get_value("ctl.elec.cb.ace", false) and Bus.get_value("elec.load.ace.powered", false)
		"ecs_cabin_leak": return not Bus.get_value("ecs.o2.high_rate_open", false)
	return false


func _tick(_dt: float) -> void:
	if pending != "" and (main._sequencer.phase == CASES[pending][1] or (pending.begins_with("retro_") and main._sequencer.phase == "retrofire")) and faults.active_faults.is_empty():
		if not requirement(pending).is_empty():
			return
		if pending == "booster_cutoff" and SimClock.get_seconds < 120:
			return
		if pending == "drogue_circuit" and float(Bus.get_value("dyn.alt_m", INF)) > 15240:
			return
		if pending.begins_with("retro_") and main._sequencer.phase != "retrofire" and not Bus.get_value("seq.cmd.retro_fire", false) \
				and not (Bus.get_value("seq.auto_retro_armed", false) and SimClock.get_seconds >= float(Bus.get_value("mission.retrofire_get_s", INF)) - 2):
			return
		if not faults.inject_fault(pending):
			return
		current = pending
		pending = ""
		_computer_off = false
		started = SimClock.get_seconds
		_apply_mode()
		main._guide.assist.cancel_fast_forward()
		main._ops.warp.cancel("")
		SimClock.rate = 1.0
		main._flight.notify("Training anomaly · F3 → Emergencies" if level != 0 else str(CASES[current][2]) + " · F3 → Emergencies")
		return
	if current.is_empty():
		return
	if recovering:
		if _recovered():
			_finish(true)
		return
	if not faults.is_fault_active(current):
		_finish(false)
		return
	var ok := false
	match current:
		"computer_halt":
			if Bus.get_value("ctl.comp.on", 0) == 0:
				_computer_off = true
			ok = _computer_off and Bus.get_value("ctl.comp.on", 0) == 1
		"uhf_1_loss":
			ok = Bus.get_value("ctl.comms.uhf.on") == 2 and Bus.get_value("elec.load.uhf_2.powered", false)
		"platform_loss":
			ok = Bus.get_value("ctl.platform.mode") == 1 and Bus.get_value("ctl.platform.reset", false)
		"ecs_cabin_leak": ok = Bus.get_value("ecs.o2.high_rate_open", false)
		"oams_thruster_runaway":
			ok = Bus.get_value("ctl.ace.mode") == 0
			for axis in main._guide.assist.FLIGHT_AXES:
				ok = ok and absf(float(Bus.get_value(axis, 0))) < 0.025
		"electrical_bus_overload": ok = Bus.get_value("ctl.elec.cb.ace") == false
		"drogue_circuit": ok = Bus.get_value("mission.event.emergency_drogue", false)
		"booster_cutoff": ok = Bus.get_value("mission.event.abort_separation", false)
		"retro_3_out", "retro_3_partial": ok = Bus.get_value("mission.event.sep_retro", false)
	if ok and RESTORE.has(current):
		recovering = true
		faults.clear_fault(current)
		if level == 0:
			main._flight.notify(response()[0])
	elif ok:
		_finish(true)


func _finish(responded: bool) -> void:
	var id := current
	if id != "":
		faults.clear_fault(id)
		if responded:
			last = "%s · Response %.1f s" % [CASES[id][0], SimClock.get_seconds - started]
			if RESTORE.has(id): last += " · System recovered"
			if id.begins_with("retro_"): last += " · Δv %.1f m/s" % Bus.get_value("retro.delta_v_mps", 0)
			main._flight.notify(last)
	current = ""
	recovering = false
	pending = ""
	_restore_mode()
	if responded and id in ["drogue_circuit", "booster_cutoff", "retro_3_out", "retro_3_partial"]:
		var index: int = main.CHECKLISTS.find(main.FULL_FLIGHT)
		if id == "booster_cutoff":
			main._flight.notify("Abort separation · Arm RETRO JETT and await the amber light")
		main._guide.select_index(index)


func _end() -> void:
	if current.begins_with("retro_") and main._sequencer.phase == "retrofire" and not Bus.get_value("retro.complete", false):
		last = "Wait for the burn to end."
		_refresh()
		return
	_finish(false)
	last = "Exercise cancelled"
	_refresh()


func _reveal_response() -> void:
	if current == "":
		return
	_response.text = response()[0]
	_locate.visible = true


func _find() -> void:
	if current != "":
		main._ops.close()
		main._guide.show_view("checklist")
		main._guide.read_control(response()[1])


func _process(dt: float) -> void:
	_delay += dt
	if is_visible_in_tree() and _delay >= 0.3:
		_refresh()
		_delay = 0.0


func _refresh() -> void:
	var busy := current != "" or pending != ""
	_choice.disabled = busy
	_difficulty.disabled = busy
	_arm.visible = not busy
	_cancel.visible = busy
	_brief.text = "A random orbital fault with a real effect on the simulated systems." if _index == 0 else "Trigger phase  ·  " + REPORT.phase_name(CASES.values()[_index - 1][1])
	_status.text = last
	_status.visible = busy or last != ""
	_response.visible = current != ""
	_locate.visible = false
	_reveal.visible = false
	if pending != "":
		_status.text = "Armed · " + ("Surprise" if _hidden_case else str(CASES[pending][0])) + " · " + REPORT.phase_name(CASES[pending][1])
		if main._sequencer.phase == CASES[pending][1] and requirement(pending) != "":
			_status.text += "\n" + requirement(pending)
	if current == "":
		_response.text = ""
		return
	var row: Array = CASES[current].duplicate()
	var guidance := response()
	row[3] = guidance[0]
	row[4] = guidance[1]
	if recovering:
		row[2] = "Verify system recovery"
	_status.text = ("Exercise running" if level == 2 else str(row[2])) + "  ·  %.1f s" % (SimClock.get_seconds - started)
	if level == 2:
		_response.text = "Diagnose the fault using cockpit instruments."
	else:
		_reveal.visible = level == 1 and _response.text != row[3]
		if level == 0:
			_response.text = row[3]
		elif _reveal.visible:
			_response.text = "Use the spacecraft indications or open the procedure."
		_locate.visible = not _reveal.visible
		_locate.text = "Locate " + main._guide._control_name(row[4])
