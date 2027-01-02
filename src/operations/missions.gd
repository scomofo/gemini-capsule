extends VBoxContainer

const UI := preload("res://src/operations/kit.gd")
const REPORT := preload("res://src/mission/flight_report.gd")
const COAST := preload("res://src/operations/coast.gd")
const SORTIES := [
	["Full flight", "prelaunch", -1, "Power up, launch, separate, configure for retrofire and fly through splashdown. The crew controls every separation and parachute.", "SECT 1 PWR   /   BOOST-INSERT   /   MAN FIRE RETRO   /   PARA"],
	["Launch", "prelaunch", 2, "Prepare the electrical supply for liftoff. Monitor stage cutoffs and separate after thrust decay.", "Main batteries   /   BOOST-INSERT   /   SEP SPCFT"],
	["Orbit", "orbit_coast", 3, "Practise attitude control on a powered spacecraft. Make a small pitch command and stabilise the vehicle.", "ATT CONTROL   /   Shift + K   /   rate indicators"],
	["Retrofire", "retro_prep", -1, "Inspect the live firing circuit, ignite the motors and observe velocity change. Time retro jettison and prepare for entry.", "MAN FIRE RETRO   /   RETRO JETT   /   JETT RETRO"],
	["Entry", "entry_interface", -1, "Begin after retro jettison. Set the guidance computer, fly through blackout and bring the capsule down.", "START COMP   /   HI ALT DROGUE   /   PARA   /   LDG ATT"],
	["First flight", "orbit_coast", 0, "Learn to locate controls, inspect guards, move switches and verify their effects.", "Z to inspect   /   Esc to return   /   C for the guide"]
]
const DURATIONS := ["About 36 simulation minutes plus crew time. Use manual retrofire.", "Adds a 90-minute orbital coast before retro preparation.", "After separation follow the power checks, then F4 or Fly to event. At GET 97:35:01 restore main batteries before switching off the adapter. Arm AUTO RETRO for timed ignition."]
const ESTIMATES := ["", "6–10 min", "2–5 min", "About 29 min to landing", "About 19 min to landing", "3–5 min"]
var main: Node
var _index := 0
var preset := 0
var _pending := ""
var _start: Button
var _resume: Button
var _back: Button
var _hint: Label
var _description: Label
var _timing: Label
var _controls: Label
var _length: OptionButton
var _buttons: Array[Button] = []
var _slots: Array = []
var _saves: OptionButton
var _warps := []
var _destination: OptionButton
var _warp_status: Label
var _power: Button
var _warp: Button
var _cooldown := 0.0


func setup(owner_main: Node) -> void:
	main = owner_main
	var banner := UI.card(self)
	var top := UI.row(banner)
	UI.line(top, "GEMINI IV    /    03 JUN 1965", 15, UI.MINT)
	_length = UI.choice(top, COAST.LENGTHS, _choose_preset)
	var choices := UI.flow(banner)
	for i in SORTIES.size():
		var b := UI.button(choices, SORTIES[i][0], _select.bind(i))
		b.toggle_mode = true
		_buttons.append(b)
	_description = UI.line(banner, "", 18)
	_timing = UI.line(banner, "", 15, UI.BLUE)
	_controls = UI.line(banner, "", 14, UI.DIM)
	var actions := UI.flow(banner)
	_start = UI.button(actions, "Start", _begin)
	_back = UI.button(actions, "Keep current flight", _cancel)
	_hint = UI.line(banner, "", 15, UI.AMBER)
	var saves := UI.card(self)
	UI.line(saves, "RESUME FLIGHT", 14, UI.MINT)
	var r := UI.row(saves)
	_saves = UI.choice(r, [], func(_i): _cancel())
	_resume = UI.button(r, "Resume", _load_selected)
	UI.button(r, "Save now", _save)
	var warp := UI.card(self)
	UI.line(warp, "EVENT WARP     /     ORBIT", 14, UI.MINT)
	r = UI.row(warp)
	_destination = UI.choice(r, [], func(_i): _update_warp())
	_warp = UI.button(r, "Fly to event", _go)
	UI.button(r, "Refresh", _forecast)
	_warp_status = UI.line(warp, "", 15, UI.DIM)
	_power = UI.button(warp, "Show long-coast power checklist", main._ops.warp.use_power_guide)
	UI.line(self, "More missions", 21)
	UI.line(self, "Gemini III through XII · Training exercises based on historical objectives. The Gemini IV capsule flight pauses during each exercise.", 15, UI.DIM)
	var lab := UI.flow(self)
	var path := "res://assets/data/operations/orbital.json"
	if FileAccess.file_exists(path):
		var missions = JSON.parse_string(FileAccess.get_file_as_string(path))
		for mission in missions:
			UI.button(lab, str(mission.title), _lab.bind(mission.id))
	UI.button(lab, "Emergency drills", main._ops.open.bind("Emergencies"))
	_select(0)


func _lab(id: String) -> void:
	main._ops.open("Orbital lab")
	main._ops.pages["Orbital lab"].launch(id)


func _choose_preset(i: int) -> void:
	preset = i
	_select(0)


func _select(i: int) -> void:
	_index = i
	for j in _buttons.size():
		_buttons[j].set_pressed_no_signal(i == j)
	_length.disabled = i != 0
	_description.text = SORTIES[i][3]
	_controls.text = SORTIES[i][4]
	_timing.text = DURATIONS[preset] if i == 0 else ESTIMATES[i]
	_cancel()


func _cancel() -> void:
	_pending = ""
	_back.hide()
	_hint.hide()
	_start.text = "Start " + str(SORTIES[_index][0]).to_lower()
	_resume.text = "Resume"


func _confirm(action: String) -> bool:
	if _pending == action:
		_cancel()
		return true
	_cancel()
	_pending = action
	_back.show()
	_hint.show()
	_hint.text = "This replaces the live flight. Save now to keep it."
	if action == "new":
		_start.text = "Confirm new flight"
	else:
		_resume.text = "Confirm restore"
	return false


func _begin() -> void:
	if not _confirm("new") or main._restart_pending:
		return
	var sortie: Array = SORTIES[_index]
	var jump: Array = main.PHASE_JUMPS[sortie[1]]
	var path: String = main.CHECKLISTS[sortie[2]]
	main._ops.close()
	main._restart_pending = true
	main._replace_flight.call_deferred(jump[0], path, jump[1], preset if _index == 0 else 0)


func _load_selected() -> void:
	if _saves.selected < 0 or _saves.selected >= _slots.size():
		return
	var path: String = _slots[_saves.selected].path
	if not _confirm(path):
		return
	if main._load_flight(path):
		main._ops.close()
	else:
		_hint.show()
		_hint.text = "Cannot restore this save. " + main._runtime.last_checkpoint_error


func _save() -> void:
	_cancel()
	_hint.show()
	_hint.text = "Flight saved in the manual slot." if main._flight.save(main._checkpoint_path) else "Save failed. Check available disk space."
	_refresh_slots()


func _refresh_slots() -> void:
	_saves.clear()
	_slots = main._ops.slots()
	for slot in _slots:
		_saves.add_item(slot.label)
	if _slots.is_empty():
		_saves.add_item("No saves yet")
	_resume.disabled = _slots.is_empty()
	_saves.disabled = _slots.is_empty()


func entered() -> void:
	_cancel()
	_refresh_slots()
	_forecast()


func _forecast() -> void:
	var prior := ""
	if _destination.selected >= 0 and _destination.selected < _warps.size():
		prior = _warps[_destination.selected].label
	if prior == "Historical retro preparation" and main._guide.assist.coast_pending():
		prior = "Retro preparation"
	_destination.clear()
	_warps = main._ops.warp.options()
	for w in _warps:
		_destination.add_item("%s  ·  %s GET" % [w.label, REPORT.stamp(w.at)])
		if w.label == prior or (prior.is_empty() and main._guide.assist.coast_pending() and w.label == "Retro preparation"):
			_destination.select(_destination.item_count - 1)
	if _warps.is_empty():
		_destination.add_item("No orbital event in this phase")
	_update_warp()


func _go() -> void:
	if main._ops.warp.active():
		main._ops.warp.cancel()
	elif _destination.selected >= 0 and _destination.selected < _warps.size():
		if main._ops.warp.start(_warps[_destination.selected]):
			main._ops.close()
		else:
			_forecast()


func _update_warp() -> void:
	var at := -1.0
	if _destination.selected >= 0 and _destination.selected < _warps.size():
		at = _warps[_destination.selected].at
	var issue: String = main._ops.warp.blocked(at)
	var active: bool = main._ops.warp.active()
	_warp.text = "Cancel warp" if active else "Fly to event"
	_warp.disabled = not active and (_warps.is_empty() or issue != "")
	var offer_guide: bool = issue.is_empty() and not main._guide.assist.coast_pending()
	_power.visible = not active and main._ops.warp.needs_power_plan(at) and (issue.begins_with("Long coast") or offer_guide)
	_warp_status.text = main._ops.warp.caption() if active else (issue if issue != "" else "Up to 1,000× in passive coast. F4 cancels. Estimates depend on the current orbit.")
	if _power.visible:
		_warp_status.text += "  ·  Keep the adapter supplies and BUS TIE 1 on. Save the four main batteries for entry."


func _process(dt: float) -> void:
	if is_visible_in_tree():
		_cooldown -= dt
		if _cooldown <= 0:
			_update_warp()
			_cooldown = 0.25
