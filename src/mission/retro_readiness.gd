## A read-only snapshot for the desktop and headset. The normal sequence
## uses the very same firing circuit check. A procedural hold never changes
## what the spacecraft does with an actual press.
extends RefCounted

const FEEDS := preload("res://src/systems/sequence_feeds.gd")
const FLIGHT := preload("res://src/mission/mission_guide.gd")
const REPORT := preload("res://src/mission/flight_report.gd")

var title := ""
var reason := ""
var instruction := ""
var target := ""
var ready := false
var manual := false
var automatic := false
var squibs: Array[bool] = []
var circuit: Array[Dictionary] = []
var procedure: Array[Dictionary] = []
var auto_text := ""


static func relevant(assist: Node) -> bool:
	var phase: String = Bus.get_value("mission.phase", "")
	if phase == "retro_prep":
		return true
	if phase != "orbit_coast" or (assist.has_method("coast_pending") and assist.coast_pending()):
		return false
	if assist.proc.get("id") in [FLIGHT.PREP, FLIGHT.RETRO, FLIGHT.ENTRY]:
		return true
	return assist.proc.get("id") == FLIGHT.FULL and assist.warning().is_empty()


func _check(group: Array, ok: bool, label: String, issue: String, control := "", remedy := "") -> void:
	group.append({"ok": ok, "text": label if ok else issue, "target": control})
	if not ok and reason.is_empty():
		reason = issue
		instruction = remedy
		target = control


func _init(controls: Dictionary) -> void:
	var phase: String = Bus.get_value("mission.phase", "")
	if Bus.get_value("mission.event.retro_1", false) or phase in ["retrofire", "abort_retrofire"]:
		title = "RETROFIRE COMPLETE" if Bus.get_value("retro.complete", false) or phase not in ["retrofire", "abort_retrofire"] else "RETROFIRE IN PROGRESS"
		var ignition = Bus.get_value("mission.event_get.retro_1")
		reason = "Ignition at GET " + REPORT.stamp(ignition) if ignition != null else "Check the flight timeline."
		return
	if phase not in ["orbit_coast", "retro_prep"]:
		title = "RETROFIRE INACTIVE"
		reason = "Checks are available in orbit and retro preparation."
		return
	if Bus.get_value("seq.cmd.retro_fire", false):
		title = "RETROFIRE COMMANDED"
		reason = "Manual command accepted. Await ignition."
		return

	manual = FEEDS.retro_ready("retro_man")
	automatic = Bus.get_value("seq.auto_retro_armed", false) and FEEDS.retro_ready("retro_auto")
	var due: float = Bus.get_value("mission.retrofire_get_s", -1.0)
	if automatic:
		auto_text = "Ignition T−" + REPORT.stamp(ceilf(maxf(0, due - SimClock.get_seconds))) if due >= 0 else "Timer armed"
	else:
		auto_text = "Auto available" if FEEDS.retro_ready("retro_auto") else "Auto unavailable"
	_check(circuit, FEEDS.armed("retro"), "RETRO PWR armed", "RETRO PWR is SAFE", "RetroPowerArm", "Set RETRO PWR to ARM")
	_check(circuit, FEEDS.bus("common_control"), "Common Control powered", "Common Control off · Check SQUIB BATT 3", "SquibBatt3")
	var breaker: String = FEEDS.definitions().retro_man.breaker
	_check(circuit, Bus.get_value(breaker, true), "RETRO MAN closed", "RETRO MAN breaker open", "CbSeqFeed8", "Switch RETRO MAN on")
	_check(circuit, FEEDS.bus("oams_squib_1") or FEEDS.bus("oams_squib_2"), "Squib power available",
			"Squib buses off · Check SQUIB BATT 1 or 2", "SquibBatt1")
	for i in range(1, 5):
		var armed: bool = Bus.get_value("ctl.seq.retro_squib_%d" % i, 0) == 1
		squibs.append(armed)
		_check(circuit, armed, "RETRO SQUIB %d armed" % i, "RETRO SQUIB %d is SAFE" % i,
				"RetroSquib%d" % i, "Set RETRO SQUIB %d to ARM" % i)
	# A live auto timer can still fire with the manual breaker open. Never
	# describe that state as a general inhibit or invite a second command.
	if automatic:
		reason = ""
		instruction = ""
		target = ""
	_check(procedure, phase == "retro_prep", "In retro preparation", "Await retro preparation")
	for i in range(1, 5):
		_check(procedure, Bus.get_value("ctl.elec.main_batt_%d" % i, 0) == 1, "MAIN BATT %d on" % i,
				"Check MAIN BATT %d · ON" % i, "MainBatt%d" % i)
	for ring in ["A", "B"]:
		_check(procedure, Bus.get_value("ctl.prop.rcs_" + ring.to_lower(), 0) == 1,
				"RCS %s on" % ring, "Set RCS %s propellant ON" % ring, "RcsRing" + ring)
		_check(procedure, Bus.get_value("ctl.ctlpwr.rcs_" + ring.to_lower(), 0) == 1,
				"RCS %s control power on ACME" % ring, "Set RCS %s control power to ACME" % ring, "CtlPwrRcs" + ring)
	_check(procedure, Bus.get_value("seq.rcs_activated", false), "RCS activated", "RCS activation pending", "RcsActivate")
	_check(procedure, Bus.get_value("ctl.elec.ac_power", 0) == 1, "AC POWER on IGS", "Set AC POWER to IGS", "AcPower")
	_check(procedure, Bus.get_value("elec.load.ace.powered", false), "ACME powered", "Check ACME INV power", "CbAce")
	_check(procedure, Bus.get_value("ctl.ace.mode", -1) == 6, "ATT CONTROL on PLATFORM", "Check ATT CONTROL · PLATFORM", "AttControl")
	_check(procedure, Bus.get_value("ctl.platform.mode", -1) == 4, "Platform on BEF", "Check PLATFORM · BEF", "PlatformMode")
	var err = Bus.get_value("guid.att_error_deg")
	var valid: bool = Bus.get_value("guid.platform.valid", false) and err != null
	var angle := "%.1f° error" % err if valid else "No platform reference"
	_check(procedure, valid and Bus.get_value("guid.retro_att_ok", false), "Aligned · " + angle,
			"Alignment · " + angle, "" if valid else "PlatformMode", "Wait for retro alignment" if valid else "")
	_check(procedure, Bus.get_value("seq.retro_bias_selected", false), "Retro bias selected", "IND RETRO ATT pending", "IndRetroAtt")
	_check(procedure, Bus.get_value("mission.event.sep_oams_line", false), "OAMS lines separated", "SEP OAMS LINES pending", "SepOamsLine")
	_check(procedure, Bus.get_value("mission.event.sep_elec", false), "Electrical separated", "SEP ELECT pending", "SepElec")
	_check(procedure, Bus.get_value("mission.event.sep_equip", false), "Adapter separated", "SEP ADAPT pending", "SepAdapt")

	ready = reason.is_empty() and (manual or automatic)
	if automatic:
		title = "AUTO RETRO ARMED"
		reason = auto_text if ready else auto_text + "\n" + reason
	elif not manual:
		title = "RETROFIRE INHIBITED"
	elif not ready:
		title = "RETROFIRE HOLD"
	else:
		title = "RETROFIRE READY"
		target = "ManFireRetro"
		var button: Node = controls.get(target)
		if SimClock.paused:
			reason = "Paused · Resume before firing"
		elif SimClock.controls_locked():
			reason = "Controls locked · Reduce speed to 1×"
		elif Bus.get_value("ctl.seq.man_fire_retro", false):
			reason = "Release MAN FIRE RETRO before retrying"
		elif button and "guard_open" in button and button.guard_open:
			reason = "MAN FIRE RETRO · Guard open"
		else:
			reason = "MAN FIRE RETRO · Lift guard, then press"


func report() -> String:
	var lines := PackedStringArray([title, reason])
	if circuit.is_empty():
		return "\n".join(lines)
	if not automatic:
		lines.append(auto_text)
	for group in [circuit, procedure]:
		lines.append("")
		lines.append("Manual circuit" if group == circuit else "Crew checks · Advisory")
		for check in group:
			lines.append(("✓  " if check.ok else "•  ") + check.text)
	return "\n".join(lines)
