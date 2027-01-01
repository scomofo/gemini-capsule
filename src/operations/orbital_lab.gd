## Independent historical objectives. Running one pauses the Gemini IV
## cockpit without replacing its save or changing any spacecraft controls.
extends VBoxContainer

const UI := preload("res://src/operations/kit.gd")
const EXERCISE := preload("res://src/operations/orbital/exercise.gd")
const LINK := preload("res://src/operations/orbital/crew_link.gd")
const INSTRUMENTS := preload("res://src/operations/orbital/instruments.gd")
const KEYS := [[KEY_1, KEY_2, KEY_3, KEY_4, KEY_5], [KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS]]
const LETTERS := ["12345","67890−"]

var model := EXERCISE.new()
var link := LINK.new()
var _missions := EXERCISE.catalog()
var _selector: OptionButton
var _go: Button
var _restart: Button
var _link_panel: VBoxContainer
var _link_button: Button
var _link_setup: VBoxContainer
var _bind: OptionButton
var _host: LineEdit
var _invite: LineEdit
var _status: Label
var _pad: VBoxContainer
var _pad_target: LineEdit
var _instrument: INSTRUMENTS
var _task: Label
var _info: Label
var _seats := [[],[]]
var _keyboard: Label
var _confirm: HBoxContainer
var _question: Label
var _choice := ""
var _owns_pause := false
var _clock_change := false
var _refresh_at := 0.0


func setup(_main: Node) -> void:
	add_theme_constant_override("separation", 8)
	var header := UI.row(self)
	_selector = UI.choice(header,_missions.map(func(m): return m.title),_select)
	_go = UI.button(header,"Start",_play)
	_go.custom_minimum_size.x = 85
	_restart = UI.button(header,"Reset",_restart_exercise)
	_link_button = UI.button(header,"Crew link",_toggle_link)
	_confirm = UI.row(self)
	_question = UI.line(_confirm,"",15,UI.AMBER)
	UI.button(_confirm,"Replace",_replace)
	UI.button(_confirm,"Keep",_keep)
	_confirm.hide()
	_build_link()
	_instrument = INSTRUMENTS.new()
	add_child(_instrument)
	_task = UI.line(self,"",16)
	_task.custom_minimum_size.y = 44
	_build_seat(0,"CDR")
	_build_seat(1,"PILOT")
	_keyboard = UI.line(self,"",14,UI.DIM)
	_info = UI.line(self,"",14,UI.BLUE)
	visibility_changed.connect(_visibility)
	SimClock.paused_changed.connect(_on_clock)
	_render()


func _build_seat(seat: int, name_text: String) -> void:
	var row := UI.row(self)
	row.add_theme_constant_override("separation",5)
	var title := UI.line(row,name_text,13,UI.MINT if seat == 0 else UI.BLUE,false)
	title.size_flags_horizontal = SIZE_SHRINK_BEGIN
	title.custom_minimum_size.x = 48
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for slot in KEYS[seat].size():
		var b := UI.button(row,"",_command.bind(seat,slot),true)
		b.add_theme_font_size_override("font_size",14)
		b.clip_text = true
		b.toggle_mode = true
		b.focus_mode = FOCUS_ALL
		_seats[seat].append(b)


func _build_link() -> void:
	_link_panel = VBoxContainer.new()
	add_child(_link_panel)
	_link_setup = UI.card(_link_panel)
	UI.line(_link_setup,"Optional two-device session · Use a trusted private network. The connection is unencrypted. Only the pilot’s training buttons are shared with the commander.",14,UI.DIM)
	var host_row := UI.row(_link_setup)
	_bind = UI.choice(host_row,LINK.addresses(),func(_i): pass)
	UI.button(host_row,"Host as commander",_listen)
	var join_row := UI.row(_link_setup)
	_host = LineEdit.new()
	_host.placeholder_text = "Host IPv4"
	_host.size_flags_horizontal = SIZE_EXPAND_FILL
	_host.custom_minimum_size.x = 155
	_host.max_length = 15
	_host.focus_entered.connect(func(): _pad_target = _host)
	join_row.add_child(_host)
	_invite = LineEdit.new()
	_invite.placeholder_text = "6-digit code"
	_invite.custom_minimum_size.x = 137
	_invite.max_length = 6
	_invite.focus_entered.connect(func(): _pad_target = _invite)
	join_row.add_child(_invite)
	UI.button(join_row,"Keypad",func(): _pad.visible = not _pad.visible)
	UI.button(join_row,"Join as pilot",_join)
	_pad_target = _host
	_pad = VBoxContainer.new()
	_link_setup.add_child(_pad)
	for keys in [["Host IP", "1","2","3","4","5","."], ["Code", "6","7","8","9","0","⌫"]]:
		var row := UI.row(_pad)
		for key in keys:
			UI.button(row,key,_digit.bind(key),true)
	_pad.hide()
	_status = UI.line(_link_panel,"",15,UI.MINT)
	_link_panel.hide()


func _digit(key: String) -> void:
	match key:
		"Host IP": _pad_target = _host
		"Code": _pad_target = _invite
		"⌫": _pad_target.text = _pad_target.text.left(-1)
		_:
			if key != "." or _pad_target == _host:
				_pad_target.text += key
	_pad_target.grab_focus()
	_pad_target.caret_column = _pad_target.text.length()


func _toggle_link() -> void:
	if link.role != "local":
		model.pause()
		link.close()
		_release_clock()
		_link_panel.hide()
	else:
		_link_panel.visible = not _link_panel.visible
		if _link_panel.visible:
			model.pause()
	_render()


func _listen() -> void:
	model.pause()
	if link.listen(_bind.get_item_text(_bind.selected)):
		_claim_clock()
	_render()


func _join() -> void:
	model.pause()
	if link.join(_host.text.strip_edges(),_invite.text.strip_edges()):
		_claim_clock()
	_render()


func _select(index: int) -> void:
	var id: String = _missions[index].id
	if id == model.data.id:
		return
	launch(id)


## Called by the Mission page as well as this page's local selector.
func launch(id: String) -> void:
	if link.role == "pilot" or EXERCISE.find_mission(id).is_empty():
		return
	if model.s.mode in ["running","paused"]:
		model.pause()
		_choice = id
		_question.text = "Replace the current exercise?"
		if link.role == "local":
			_link_panel.hide()
		_confirm.show()
		_render()
		return
	_start(id)


func _restart_exercise() -> void:
	launch(model.data.id)


func _replace() -> void:
	_start(_choice)


func _keep() -> void:
	_choice = ""
	_confirm.hide()
	_render()


func _start(id: String) -> void:
	if not model.reset(id):
		return
	link.new_round()
	_release_clock()
	_choice = ""
	_confirm.hide()
	_render()


func _play() -> void:
	if link.role == "pilot" or _confirm.visible or not is_visible_in_tree() or (link.role == "host" and not link.connected):
		return
	if model.s.mode in ["complete","failed"]:
		_start(model.data.id)
	if model.s.mode == "running":
		model.pause()
	else:
		_claim_clock()
		model.run()
	_render()


func _input(event: InputEvent) -> void:
	if not _instrument or not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	for seat in 2:
		var key: int = KEYS[seat].find(event.keycode if event.keycode else event.physical_keycode)
		if key != -1:
			_command(seat,key)
			get_viewport().set_input_as_handled()
			return


func _can_use(seat: int) -> bool:
	if not is_visible_in_tree() or _confirm.visible:
		return false
	if link.role == "local":
		return model.s.mode == "running"
	if not link.connected:
		return false
	if link.role == "pilot":
		return seat == 1 and link.display.s.mode == "running"
	return seat == 0 and model.s.mode == "running"


func _command(seat: int, slot: int) -> void:
	if not _can_use(seat):
		return
	if link.role == "pilot":
		link.submit(slot)
	else:
		model.command(seat,slot)
	_render()


func _claim_clock() -> void:
	if not SimClock.paused:
		_owns_pause = true
		_clock_change = true
		SimClock.paused = true
		_clock_change = false


func _release_clock() -> void:
	if _owns_pause:
		_owns_pause = false
		_clock_change = true
		SimClock.paused = false
		_clock_change = false


func _on_clock(paused: bool) -> void:
	if _clock_change:
		return
	# The cockpit explicitly changed its clock. Never undo its pause.
	_owns_pause = false
	if not paused and is_visible_in_tree():
		model.pause()
		if link.role != "local":
			link.close("Capsule resumed. Crew link closed.")


func _visibility() -> void:
	if not is_visible_in_tree():
		model.pause()
		link.close()
		_link_panel.hide()
		_release_clock()
	elif _instrument:
		_render()


func _exit_tree() -> void:
	link.close()
	_release_clock()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _instrument:
		return
	var role_before := link.role
	link.poll(model,delta)
	if role_before != link.role:
		model.pause()
		_release_clock()
	if link.role != "pilot":
		model.advance(minf(0.25,delta))
	_refresh_at -= delta
	if _refresh_at <= 0.0:
		_refresh_at = 0.05
		_render()


func _render() -> void:
	var sim := link.display if link.role == "pilot" and link.connected else model
	var role_locked := link.role == "pilot" or link.role == "host" and not link.connected
	var mode: String = sim.s.mode
	if mode in ["complete","failed"]:
		_release_clock()
	elif link.role == "pilot" and link.connected and mode == "running":
		_claim_clock()
	_go.text = {"brief":"Start", "running":"Pause", "paused":"Resume", "complete":"Fly again", "failed":"Retry"}[mode]
	_go.disabled = role_locked or _confirm.visible
	_restart.disabled = role_locked or _confirm.visible or mode == "brief"
	_selector.disabled = role_locked or _confirm.visible
	for i in _missions.size():
		if _missions[i].id == sim.data.id and _selector.selected != i:
			_selector.select(i)
	_instrument.display(sim)
	_link_button.text = "Disconnect" if link.role != "local" else ("Cancel" if _link_panel.visible else "Crew link")
	_link_button.disabled = _confirm.visible
	_link_setup.visible = link.role == "local"
	_status.text = link.status
	_status.visible = not link.status.is_empty()
	_task.text = sim.objective()
	_task.add_theme_color_override("font_color",UI.MINT if mode == "complete" else (UI.AMBER if mode == "failed" else UI.TEXT))
	for seat in 2:
		var labels := sim.commands(seat)
		for i in _seats[seat].size():
			var b: Button = _seats[seat][i]
			b.visible = i < labels.size()
			if b.visible:
				var label: String = labels[i]
				b.text = label.trim_suffix(" ON").trim_suffix(" OFF")
				b.set_pressed_no_signal(label.ends_with(" ON") or (label == "Arm" and sim.s.armed))
				b.tooltip_text = "%s  ·  %s" % [LETTERS[seat][i],label]
				b.disabled = not _can_use(seat)
	var keys := "Solo or shared keyboard" if link.role == "local" else ("Commander" if link.role == "host" else "Pilot")
	_keyboard.text = "%s   ·   CDR %s   /   Pilot %s   ·   Lit switches are on" % [keys, LETTERS[0].left(sim.commands(0).size()), LETTERS[1].left(sim.commands(1).size())]
	_info.text = "%s    /    %s" % [sim.data.duration,sim.data.history]
