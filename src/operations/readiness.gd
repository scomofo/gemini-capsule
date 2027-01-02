## Read-only sequencer and procedure checks. Cues never inhibit live switches.
extends VBoxContainer

const UI := preload("res://src/operations/kit.gd")
const FEEDS := preload("res://src/systems/sequence_feeds.gd")
const RETRO := preload("res://src/mission/retro_readiness.gd")
const REPORT := preload("res://src/mission/flight_report.gd")

var main: Node
var header: Label
var detail: Label
var checklist: Label
var locate: Button
var _id := ""
var _elapsed := 0.0


static func _test(rows: Array, ok: bool, label: String, remedy: String, control := "", interlock := false) -> void:
	rows.append({"ok": ok, "text": label if ok else remedy, "control": control, "hard": interlock})


static func _supply(rows: Array, landing: bool) -> void:
	var group := "landing" if landing else "bia"
	var name := "LANDING" if landing else "BOOST-INSERT"
	var prefix := "landing_seq" if landing else "boost_insert"
	_test(rows, FEEDS.armed(group), name + " armed", "Set " + name + " to ARM", "LandingArm" if landing else "BoostInsertArm", true)
	var live := FEEDS.bus("oams_squib_1") or FEEDS.bus("oams_squib_2")
	_test(rows, live, "Squib bus powered", "Power SQUIB BATT 1 or 2", "SquibBatt1", true)
	if live and FEEDS.armed(group):
		var breaker := 14 if landing else 3
		if not FEEDS.bus("oams_squib_1"):
			breaker += 1
		_test(rows, FEEDS.either(prefix), "Sequence feed live", "Close the powered sequence breaker", "CbSeqFeed%d" % breaker, true)


static func status(controls: Dictionary, assist: Node = null) -> Dictionary:
	var phase: String = Bus.get_value("mission.phase", "")
	var alt := float(Bus.get_value("dyn.alt_m", 0))
	var rows: Array = []
	var name := ""
	var next := ""
	var cue := ""
	match phase:
		"prelaunch":
			name = "LAUNCH"
			if assist and assist.proc.get("id") in [assist.FLIGHT.FULL, assist.FLIGHT.LAUNCH, assist.FLIGHT.POWER] and assist.warning().is_empty():
				var st: Dictionary = assist.current()
				var id: String = st.get("target", "")
				var pending: bool = not st.is_empty() and st.get("action", "") != "inject_mission_event"
				_test(rows, not pending, "Pad checklist completed", assist.step_text(), id if controls.has(id) else "")
			_test(rows, FEEDS.bus("main"), "Main bus powered", "Check main bus power", "MainBatt1")
			for i in range(1, 4):
				_test(rows, Bus.get_value("ctl.elec.main_batt_%d" % i) == 1, "MAIN BATT %d on" % i, "Set MAIN BATT %d to ON" % i, "MainBatt%d" % i)
			_test(rows, FEEDS.bus("oams_squib_1"), "Squib supply available", "Power SQUIB BATT 1", "SquibBatt1")
			_test(rows, FEEDS.armed("bia"), "BOOST-INSERT armed", "Arm BOOST-INSERT", "BoostInsertArm")
			_test(rows, FEEDS.either("boost_insert"), "Booster separation feed live", "Check BOOST-INSERT breakers", "CbSeqFeed3")
			cue = "Complete the pad checklist, then request liftoff"
		"launch", "insertion", "launch_shutdown":
			name = "SEPARATION"
			var shutdown: bool = phase == "launch_shutdown" and Bus.get_value("mission.event.boost_shutdown", false)
			var seco: bool = phase == "insertion" and Bus.get_value("mission.event.seco", false)
			_test(rows, shutdown or seco, "Booster stopped", "Await booster cutoff", "", true)
			_supply(rows, false)
			if seco:
				var left := ceilf(20 - SimClock.get_seconds + float(Bus.get_value("mission.event_get.seco", 0)))
				_test(rows, left <= 0, "Thrust decay complete", "Wait %.0f s for thrust decay" % left)
			if shutdown:
				_test(rows, false, "", "Booster shutdown · Review abort procedure", "AbortHandle")
			next = "SepSpcft"
			cue = "Verify separation conditions before SEP SPCFT"
		"retro_prep", "orbit_coast":
			var r := RETRO.new(controls)
			return {"title": r.title, "reason": r.reason, "ready": r.ready, "target": r.target, "body": r.report()}
		"retrofire", "abort_retrofire":
			name = "RETRO JETTISON"
			var left = Bus.get_value("seq.jett_retro_remaining_s")
			_test(rows, left != null and left <= 0.0, "Jettison timer elapsed", "Await amber JETT RETRO" if left == null else "Jettison in %.0f s" % ceilf(left), "", true)
			_test(rows, FEEDS.either("retro_seq"), "Retro feed powered", "Check RETRO SEQ power", "CbSeqFeed5", true)
			_test(rows, Bus.get_value("ctl.seq.retro_jett_arm") == 1, "Jettison armed", "Set RETRO JETT to ARM", "RetroJettArm", true)
			next = "JettRetro"
			cue = "Press JETT RETRO"
		"coast_to_entry", "reentry", "chute_descent", "main_descent", "emergency_main_descent", "splashdown":
			_supply(rows, true)
			if phase == "splashdown" and Bus.get_value("mission.event.para_jett", false):
				rows.clear()
				name = "RECOVERY"
				_test(rows, not FEEDS.armed("landing"), "Landing feed safe", "Set LANDING to SAFE", "LandingArm")
				cue = "Review the flight recorder"
			elif phase == "splashdown":
				name = "CHUTE RELEASE"
				_test(rows, Bus.get_value("dyn.landed", false), "Water contact", "Await water contact", "", true)
				next = "ParaJett"
				cue = "Release parachute after splashdown"
			elif phase in ["main_descent", "emergency_main_descent"]:
				name = "LANDING"
				_test(rows, Bus.get_value("recovery.main_full_open", false), "Canopy fully open", "Wait for main canopy inflation")
				_test(rows, Bus.get_value("recovery.landing_att", false), "Landing attitude selected", "Select LDG ATT", "LandingAtt")
				cue = "Monitor descent · %.0f m to water" % alt
			elif phase == "chute_descent" or FaultInjection.engaged("drogue_circuit"):
				var emergency := phase != "chute_descent"
				name = "EMERGENCY CHUTE" if emergency else "MAIN CHUTE"
				_test(rows, Bus.get_value("seq.ind.10_6k", false), "10.6K lamp illuminated", "Await 10.6K cue · %.0f m" % alt)
				next = "EmergDrogue" if emergency else "Para"
				cue = "Use EMERG 10.6K DROGUE" if emergency else "Lift cover and press PARA"
			else:
				name = "DROGUE"
				_test(rows, phase == "reentry", "Entry interface passed", "Await re-entry")
				_test(rows, alt < 15240, "Within checklist altitude", "Descend below 15,240 m · %.0f m" % alt)
				next = "HiAltDrogue"
				cue = "Lift cover and press HI ALT DROGUE"
		_:
			name = "MISSION"
			cue = REPORT.phase_name(phase)
	var state := {"title": name + " READY", "ready": true, "reason": cue, "target": next, "body": ""}
	var body := PackedStringArray()
	for check in rows:
		body.append(("✓  " if check.ok else "•  ") + check.text + ("   ·  circuit" if check.hard else "   ·  crew"))
		if not check.ok and state.ready:
			state.ready = false
			state.title = name + (" INHIBITED" if check.hard else " HOLD")
			state.reason = check.text
			state.target = check.control
	state.body = "\n".join(body)
	return state


func setup(owner_main: Node) -> void:
	main = owner_main
	var box := UI.card(self)
	header = UI.line(box, "", 23)
	detail = UI.line(box, "", 18)
	locate = UI.button(box, "Locate control", _locate)
	checklist = UI.line(self, "", 17)
	UI.line(self, "Circuit checks follow the simulated command path. Crew checks are advisory. A HOLD can still leave a live control.", 15, UI.DIM)
	_refresh()


func _locate() -> void:
	main._ops.close()
	main._guide.show_view("checklist")
	main._guide.read_control(_id)


func _process(dt: float) -> void:
	_elapsed += dt
	if is_visible_in_tree() and _elapsed >= 0.15:
		_refresh()
		_elapsed = 0.0


func _refresh() -> void:
	var s := status(main._controls, main._guide.assist)
	header.text = s.title
	header.add_theme_color_override("font_color", UI.MINT if s.ready else UI.AMBER)
	detail.text = s.reason
	checklist.text = s.body.trim_prefix(s.title + "\n" + s.reason).strip_edges()
	_id = s.target
	locate.visible = main._controls.has(_id) and not Bus.get_value("present.comfort.authentic", false)
	if locate.visible:
		locate.text = "Locate " + main._guide._control_name(_id)
