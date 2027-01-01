## Read-only instructor for the guided and assisted checklists. The command
## owners decide acceptance. Only explain failures once they have sampled
## the controls, so a lifted guard, release or restored pose is never scored.
extends Node

const FEEDBACK := preload("res://src/mission/command_feedback.gd")
const FEEDS := preload("res://src/systems/sequence_feeds.gd")
const NOTICE_MS := 8000
const HISTORY_LIMIT := 32
const SUPPLIES := {
	"ctl.seq.sep_spcft": "boost_insert",
	"ctl.seq.jett_fairing": "boost_insert",
	"ctl.seq.ind_retro_att": "att_ind_retro",
	"ctl.seq.o2_hi_rate": "o2_hi_rate",
	"ctl.seq.rcs_activate": "rcs_squib",
	"ctl.seq.sep_oams": "retro_seq",
	"ctl.seq.sep_elec": "retro_seq",
	"ctl.seq.sep_adapt": "retro_seq",
	"ctl.seq.arm_auto_retro": "retro_auto",
	"ctl.seq.man_fire_retro": "retro_man",
	"ctl.seq.jett_retro": "retro_seq",
	"ctl.seq.hi_alt_drogue": "landing_seq",
	"ctl.seq.para": "landing_seq",
	"ctl.seq.landing_att": "landing_seq",
	"ctl.seq.para_jett": "landing_seq",
	"ctl.seq.emerg_drogue": "landing_seq",
}
## Additional detail appears only when the crew requests an explanation.
const EXPLANATIONS := {
	"BoostInsertArm": "This switch connects the booster separation feeds. Check squib power before separation.",
	"SepSpcft": "After second-stage cutoff, let residual thrust decay before separating.",
	"RetroPowerArm": "This powers the retro sequence circuits, including RCS activation.",
	"RcsActivate": "The squib feed opens both RCS rings. The green confirmation also needs ACME control power.",
	"IndRetroAtt": "Green confirms that the indicator bias was selected. Check alignment separately.",
	"ArmAutoRetro": "The timer issues the firing command at the scheduled retrofire time.",
	"ManFireRetro": "Manual firing needs common control power and all four rocket squibs armed.",
	"JettRetro": "The amber light means the delay has elapsed. The crew must still press JETT RETRO.",
	"LandingArm": "The landing buses supply the drogue and main parachute controls.",
	"Para": "The 10.6K light cues the crew to deploy the parachute.",
	"LandingAtt": "Two-point suspension sets the capsule attitude for splashdown.",
	"ParaJett": "Release the parachute after water contact to prevent dragging.",
	"O2HiRate": "High-rate oxygen routing disconnects the suit fan.",
	"O2Recock": "The handle restores normal routing mechanically. Relay reset also needs electrical power.",
	"StartComp": "Power loss stops the computer. After power returns, start it again.",
}
const ARM_SWITCH := {"bia": "BoostInsertArm", "retro": "RetroPowerArm", "landing": "LandingArm"}

var _controls: Dictionary
var _assist: Node
var _ids: Dictionary = {}
var _labels: Dictionary = {}
var _pending: Dictionary = {}
var _mistakes: Array = []
var _rejected := ""
var _until_ms := 0


func setup(controls: Dictionary, assist: Node) -> void:
	_controls = controls
	_assist = assist
	_ids.clear()
	_labels.clear()
	var layout: CockpitLayout = assist.layout if assist != null else null
	if layout == null:
		layout = CockpitLayout.load_default()
	for row in layout.rows:
		_ids[row.channel] = row.id
		_labels[row.id] = row.label
	reset()


func _ready() -> void:
	Bus.value_changed.connect(_on_command)
	SimClock.ticked.connect(_after_tick)


func _exit_tree() -> void:
	Bus.value_changed.disconnect(_on_command)
	SimClock.ticked.disconnect(_after_tick)


func reset() -> void:
	_pending.clear()
	_rejected = ""
	_mistakes.clear()


func get_mistakes() -> Array:
	return _mistakes.duplicate()


func restore_mistakes(notes: Array) -> void:
	_mistakes.clear()
	for note in notes.slice(-HISTORY_LIMIT):
		if note is String:
			_mistakes.append(note)


func control_note(id: String) -> String:
	return FEEDBACK.control_note(id)


func _on_command(channel: String, value: Variant) -> void:
	if value is bool and value and FEEDBACK.CONFIRMATIONS.has(channel) and _ids.has(channel):
		_pending[channel] = true


func _after_tick(_dt: float) -> void:
	if not _rejected.is_empty() and (Time.get_ticks_msec() >= _until_ms or FEEDBACK.accepted(_rejected)):
		_rejected = ""
	if _pending.is_empty():
		return
	for channel in _pending:
		# Released before the simulation could sample it (e.g. paused).
		if not Bus.get_value(channel, false):
			continue
		if FEEDBACK.accepted(channel):
			continue
		_rejected = channel
		_until_ms = Time.get_ticks_msec() + NOTICE_MS
		var issue := _command_issue(channel)
		_mistakes.append("%s · %s · %s" % [SimClock.get_display(), _label(_ids[channel]), issue.get("text", "No confirmation")])
		if _mistakes.size() > HISTORY_LIMIT:
			_mistakes.pop_front()
	_pending.clear()


func _label(id: String) -> String:
	return _labels.get(id, id)


func _help(text: String, target := "", detail := "") -> Dictionary:
	return {"text": text, "target": target, "detail": detail, "rejected": false}


func _bus_issue(bus: String) -> Dictionary:
	match bus:
		"main":
			return _help("Main bus off. Check MAIN BATT 1.", "MainBatt1", "ON supplies the main bus. TEST only checks the battery.")
		"common_control":
			return _help("Common Control off. Check SQUIB BATT 3.", "SquibBatt3", "Any powered squib battery can supply Common Control.")
		_:
			var n := bus.right(1)
			return _help("Squib bus %s off. Check SQUIB BATT %s." % [n, n], "SquibBatt" + n)


func _feed_issue(name: String) -> Dictionary:
	var definitions := FEEDS.definitions()
	var id := name
	if not definitions.has(name):
		if FEEDS.either(name):
			return {}
		# Either path is sufficient. Prefer a live bus with an open breaker.
		id += "_2" if FEEDS.bus(definitions[name + "_2"].bus) else "_1"
	elif FEEDS.powered(name):
		return {}
	var feed: Dictionary = definitions[id]
	var arm: String = feed.arm
	if not FEEDS.armed(arm):
		var switch: String = ARM_SWITCH[arm]
		return _help("Set %s to ARM." % _label(switch), switch, "SAFE disconnects the sequence feed.")
	if not FEEDS.bus(feed.bus):
		return _bus_issue(feed.bus)
	return _breaker_issue(feed.breaker)


func _breaker_issue(channel: String) -> Dictionary:
	var id: String = _ids[channel]
	return _help("%s breaker open. Switch it ON." % _label(id), id)


func _command_issue(channel: String) -> Dictionary:
	var phase: String = Bus.get_value("mission.phase", "")
	match channel:
		"ctl.seq.sep_spcft":
			if not ((phase == "insertion" and Bus.get_value("mission.event.seco", false)) \
					or (phase == "launch_shutdown" and Bus.get_value("mission.event.boost_shutdown", false))):
				return _help("SEP SPCFT requires booster shutdown.", "", "For a normal launch, wait for SECO and the checklist thrust decay interval.")
		"ctl.seq.para_jett":
			if not Bus.get_value("dyn.landed", false):
				return _help("Wait for splashdown before PARA JETT.")
		"ctl.seq.emerg_drogue":
			if phase not in ["reentry", "chute_descent"]:
				return _help("Emergency drogue requires entry or drogue descent.")
		"ctl.seq.o2_hi_rate":
			if Bus.get_value("ctl.ecs.o2_recock", false):
				return _help("Release RECOCK before selecting O2 HI RATE.", "O2Recock")
		"ctl.seq.hi_alt_drogue":
			if FaultInjection.engaged("drogue_circuit"):
				return _help("Primary drogue circuit is open.", "EmergDrogue", "Check LANDING power. Wait for the 10.6K indication before using the emergency path.")
		"ctl.comp.start":
			if FaultInjection.engaged("computer_halt"):
				return _help("Computer halted.", "ComputerOn", "Switch COMPUTER off, restore power and press START COMP.")
			if Bus.get_value("ctl.comp.on", 0) != 1:
				return _help("Set COMPUTER to ON before START COMP.", "ComputerOn")
			if not FEEDS.bus("main"):
				return _bus_issue("main")
		"ctl.timer.start", "ctl.timer.stop", "ctl.timer.reset":
			if not FEEDS.bus("main"):
				return _bus_issue("main")
			if not Bus.get_value("ctl.elec.cb.event_timer", true):
				return _breaker_issue("ctl.elec.cb.event_timer")
			if channel == "ctl.timer.start" and Bus.get_value("ctl.timer.count_down", 0) == 1 \
					and Bus.get_value("time.event_timer_s", 0.0) <= 0.0:
				return _help("Countdown empty. Set a time and press RESET.", "TimerReset", "SET MIN and SET SEC preset the timer. RESET loads their values.")
	if not SUPPLIES.has(channel):
		return {}
	var issue := _feed_issue(SUPPLIES[channel])
	if not issue.is_empty():
		return issue
	match channel:
		"ctl.seq.arm_auto_retro", "ctl.seq.man_fire_retro":
			if not FEEDS.retro_squib():
				return _bus_issue("oams_squib_1")
			for n in range(1, 5):
				if Bus.get_value("ctl.seq.retro_squib_%d" % n, 0) != 1:
					return _help("Set RETRO SQUIB %d to ARM." % n, "RetroSquib%d" % n, "All four rocket squibs must be armed for normal retrofire.")
		"ctl.seq.jett_retro":
			var remaining = Bus.get_value("seq.jett_retro_remaining_s")
			if remaining == null:
				return _help("Wait for retrofire before jettison.")
			if remaining > 0.0:
				return _help("Wait %d s for the JETT RETRO light." % ceili(remaining))
			if Bus.get_value("ctl.seq.retro_jett_arm", 0) != 1:
				return _help("Set RETRO JETT to ARM.", "RetroJettArm")
	return {}


## Re-evaluate the live blocker as the pilot corrects each missing prerequisite.
## A held press is recorded once. Inspecting the hint never writes commands.
func hint() -> Dictionary:
	if not _rejected.is_empty() and Time.get_ticks_msec() < _until_ms:
		var id: String = _ids[_rejected]
		var issue := _command_issue(_rejected)
		if issue.is_empty():
			issue = _help("Release and press %s again." % _label(id), id)
		else:
			issue.text = "%s blocked. %s" % [_label(id), issue.text]
		issue.rejected = true
		return issue
	if SimClock.controls_locked():
		return _help("Reduce the time rate to 10× or 1× to use controls.")
	if SimClock.paused:
		return _help("Resume the flight to register crew actions.")
	if not is_instance_valid(_assist):
		return {}
	var step: Dictionary = _assist.current()
	var target: String = step.get("target", "")
	var action: String = step.get("action", "")
	var active = Bus.get_value("sim.faults.active", PackedStringArray())
	if action == "clear_fault":
		return _help("Choose Clear fault to end this drill and check recovery.")
	if "electrical_bus_overload" in active:
		return _help("ACME INV overload. Clear the fault before resetting.", "CbAce")
	if "ecs_cabin_leak" in active and not Bus.get_value("ecs.o2.high_rate_open", false):
		var oxygen := _command_issue("ctl.seq.o2_hi_rate")
		return oxygen if not oxygen.is_empty() else _help("Pressure dropping. Press O2 HI RATE.", "O2HiRate")
	if "oams_thruster_runaway" in active:
		return _help("Centre the sticks and choose DIRECT.", "AttControl", "Clear the drill to remove the simulated torque.")
	if not _assist.warning().is_empty():
		return _help(_assist.warning())
	if _controls.has(target):
		var control: ControlBase = _controls[target]
		var detail: String = EXPLANATIONS.get(target, control_note(target))
		if action == "press_control":
			var issue := _command_issue(control.channel)
			if not issue.is_empty():
				return issue
			if "guarded" in control and control.guarded and not control.guard_open:
				return _help("Lift the guard, then press %s." % control.label, target, detail)
		return _help(_assist.describe_step(step), target, detail)
	if step.get("equals") is bool and not step.equals:
		# Do not suggest powering up when the procedure checks shutdown.
		return {}
	var blocker := _wait_issue(target)
	if not blocker.is_empty():
		return blocker
	if action == "wait_until" or action == "advance_time":
		match target:
			"aero.blackout": return _help("", "", "Heating determines blackout. The radio returns as the capsule cools.")
			"seq.ind.jett_retro": return _help("", "", EXPLANATIONS.JettRetro)
			"recovery.main_full_open": return _help("", "", "Wait for the canopy to finish opening before changing landing attitude.")
		return {}
	return _help(_assist.step_text()) if not step.is_empty() else {}


func _wait_issue(target: String) -> Dictionary:
	match target:
		"seq.ind.10_6k", "seq.ind.40k":
			for supply in ["para_control", "seq_lights"]:
				var issue := _feed_issue(supply)
				if not issue.is_empty():
					return issue
		"guid.comp.output_valid", "guid.comp.running", "elec.load.computer.powered":
			if not Bus.get_value("elec.load.computer.powered", false):
				return _command_issue("ctl.comp.start")
			if not Bus.get_value("guid.comp.running", false):
				return _help("Press START COMP to start the computer.", "StartComp")
			if target == "guid.comp.output_valid":
				if Bus.get_value("ctl.comp.mode", -1) != 1:
					return _help("Orbit adjustment requires ASC mode.", "CompMode")
				if not Bus.get_value("guid.platform.valid", false):
					return _platform_issue(false)
		"guid.retro_att_ok", "guid.platform.valid":
			var retro := target == "guid.retro_att_ok"
			var platform := _platform_issue(retro)
			if not platform.is_empty():
				return platform
			if retro and Bus.get_value("ctl.ace.mode", -1) != 6:
				return _help("Choose PLATFORM on ATT CONTROL.", "AttControl")
			if retro and not Bus.get_value("ace.active", false):
				return _ace_issue()
		"ace.active", "elec.load.ace.powered":
			return _ace_issue()
		"elec.load.suit_fan.powered":
			if not FEEDS.bus("main"):
				return _bus_issue("main")
			if Bus.get_value("ecs.equipment_disconnect", false):
				return _help("Pull RECOCK to restore normal oxygen routing.", "O2Recock")
			if not Bus.get_value("ctl.elec.cb.suit_fan", true):
				return _breaker_issue("ctl.elec.cb.suit_fan")
			return _help("Select SUIT FAN NO. 1.", "SuitFanSel")
	if target.begins_with("elec.bus."):
		var bus := target.get_slice(".", 2)
		if not FEEDS.bus(bus):
			return _bus_issue(bus)
	return {}


func _platform_issue(retro: bool) -> Dictionary:
	if not FEEDS.bus("main"):
		return _bus_issue("main")
	if Bus.get_value("ctl.elec.ac_power", 0) != 1:
		return _help("Set AC POWER to IGS for the platform.", "AcPower")
	if retro and Bus.get_value("ctl.platform.mode", 0) != 4:
		return _help("Set PLATFORM to BEF for retro alignment.", "PlatformMode")
	if not Bus.get_value("guid.platform.valid", false):
		return _help("Choose SEF to uncage the platform.", "PlatformMode")
	return {}


func _ace_issue() -> Dictionary:
	if not FEEDS.bus("main"):
		return _bus_issue("main")
	if not Bus.get_value("ctl.elec.cb.ace", true):
		return _breaker_issue("ctl.elec.cb.ace")
	if Bus.get_value("mission.phase", "") == "retro_prep":
		return _help("Check RCS A CONTROL POWER at ACME.", "CtlPwrRcsA")
	return _help("Check OAMS CONTROL POWER at ATT.", "CtlPwrOams")
