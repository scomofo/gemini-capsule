## The same operations pages render on the desktop and the seated XR tablet.
extends Node

const UI := preload("res://src/operations/kit.gd")
const REPORT := preload("res://src/mission/flight_report.gd")
const READY := preload("res://src/operations/readiness.gd")
const COAST := preload("res://src/operations/coast.gd")
const PAGE_FILES := {
	"Missions": "missions", "Tracking": "tracking", "Readiness": "readiness",
	"Radio": "radio", "Recorder": "recorder", "Emergencies": "emergencies",
	"Orbital lab": "orbital_lab", "Experience": "experience"
}
var main: Node
var pages := {}
var warp := COAST.new()
var page := ""
var panel: PanelContainer
var canvas: CanvasLayer
var _tablet: Node
var _nav := {}
var _scroll: ScrollContainer
var _content: VBoxContainer
var _get: Label
var _title: Label
var _pause: Button
var _status: Label
var _alert: Button
var _alert_heading: Label
var _alert_text: Label
var _xr_status: Label3D
var _timer := 0.0
var _elapsed := 0.0
var _dirty := false
var _initialized := false
var _last_epoch := 0
var _saved_at := 0
var _last_path := ""
var _alert_page := "Readiness"
var _resume_offer := false


func setup(owner_main: Node, preset: int) -> void:
	main = owner_main
	_last_path = main._checkpoint_path + ".resume.json"
	add_child(warp)
	warp.setup(main, preset)
	_build()
	# Only observers need to be live before the first visit.
	for name_key in ["Recorder", "Emergencies", "Radio", "Experience"]:
		_page(name_key)
	main._guide.operations = toggle
	main._menu.operations = toggle
	_resume_offer = not slots().is_empty() and main._starting_checklist_path.is_empty()
	_initialized = true
	_saved_at = Time.get_ticks_msec()
	_dirty = main._starting_checklist_path != ""
	_last_epoch = Bus.command_epoch
	_update()


func _build() -> void:
	var root: Node
	if main._xr_interface:
		_tablet = preload("res://src/operations/tablet.gd").new()
		add_child(_tablet)
		root = _tablet.setup(main)
		_tablet.tracking_lost.connect(close)
		_xr_status = Label3D.new()
		_xr_status.position = Vector3(0, 0.31, -0.9)
		_xr_status.pixel_size = 0.00053
		_xr_status.font_size = 36
		_xr_status.no_depth_test = true
		_xr_status.render_priority = 104
		main._guide.camera.add_child(_xr_status)
	else:
		canvas = CanvasLayer.new()
		canvas.layer = 18
		add_child(canvas)
		root = canvas
		_alert = UI.button(canvas, "", _alert_pressed)
		_alert.add_theme_stylebox_override("normal", UI.surface(Color("0c1924f5"), Color("335463")))
		_alert.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_alert.clip_text = true
		_alert.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_alert.tooltip_text = "Open the active flight checks"
		_alert_heading = UI.line(_alert, "", 16, UI.MINT, false)
		_alert_heading.position = Vector2(13, 7)
		_alert_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_alert_text = UI.line(_alert, "", 14, UI.DIM)
		_alert_text.position = Vector2(13, 34)
		_alert_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = PanelContainer.new()
	panel.name = "Operations"
	panel.hide()
	panel.minimum_size_changed.connect(_resize, CONNECT_DEFERRED)
	panel.mouse_force_pass_scroll_events = false
	panel.theme = UI.theme()
	panel.add_theme_stylebox_override("panel", UI.surface(Color("0c171ffb"), Color("3e636f"), 18))
	root.add_child(panel)
	var layout := VBoxContainer.new()
	panel.add_child(layout)
	var top := UI.row(layout)
	var brand := UI.line(top, "GEMINI    /    FLIGHT OPERATIONS", 15, UI.MINT, false)
	brand.size_flags_stretch_ratio = 1.3
	_get = UI.line(top, "", 15, UI.DIM)
	_get.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pause = UI.button(top, "Pause", _toggle_pause)
	UI.button(top, "Cockpit   ×", close)
	layout.add_child(HSeparator.new())
	var body := UI.row(layout)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	var rail_scroll := ScrollContainer.new()
	rail_scroll.custom_minimum_size.x = 160
	rail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(rail_scroll)
	var rail := VBoxContainer.new()
	rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rail_scroll.add_child(rail)
	for label in PAGE_FILES:
		var b := UI.button(rail, label, open.bind(label))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.toggle_mode = true
		_nav[label] = b
	var stage := VBoxContainer.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(stage)
	_title = UI.line(stage, "", 26)
	_scroll = ScrollContainer.new()
	_scroll.name = "OperationPages"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.mouse_force_pass_scroll_events = false
	_scroll.follow_focus = true
	stage.add_child(_scroll)
	if _tablet:
		_tablet.attach_scroll(rail, _scroll)
	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)
	_status = UI.line(layout, "", 15, UI.BLUE)
	_status.max_lines_visible = 1
	_status.custom_minimum_size.y = 22
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_resize()
	if not _tablet:
		get_viewport().size_changed.connect(_resize)


func _resize() -> void:
	if not is_inside_tree() or not is_instance_valid(panel):
		return
	var screen := Vector2(1160, 760) if _tablet else get_viewport().get_visible_rect().size
	var margin := 0.0 if _tablet else 12.0
	panel.size = Vector2(minf(1160, screen.x - margin * 2), minf(850, screen.y - margin * 2))
	panel.position = (screen - panel.size) / 2


func _page(key: String) -> Node:
	if not pages.has(key):
		var script = load("res://src/operations/" + PAGE_FILES[key] + ".gd")
		var item: VBoxContainer = script.new()
		item.hide()
		item.name = key.replace(" ", "")
		_content.add_child(item)
		pages[key] = item
		item.setup(main)
	return pages[key]


func open(key := "Missions") -> void:
	if key not in PAGE_FILES or main._restart_pending:
		return
	if main._rig.has_method("release_mouse_look"):
		main._rig.release_mouse_look()
	if not panel.visible:
		main._menu._dismiss()
		main._guide.set_capture_visible(false)
		if not is_in_group("operations_modal"):
			add_to_group("operations_modal")
		_resume_offer = false
		if _tablet:
			_tablet.set_open(true)
		panel.show()
	if pages.has(page) and key != page:
		pages[page].hide()
	page = key
	for k in _nav:
		_nav[k].set_pressed_no_signal(k == key)
	var target := _page(key)
	target.show()
	_title.text = key
	_scroll.scroll_vertical = 0
	if target.has_method("entered"):
		target.entered()
	_resize()
	_update()


func close() -> void:
	if not panel.visible:
		return
	panel.hide()
	if is_in_group("operations_modal"):
		remove_from_group("operations_modal")
	if _tablet:
		_tablet.set_open(false)
	main._guide.set_capture_visible(true)
	_update()


func toggle() -> void:
	if panel.visible:
		close()
	else:
		open()


func _toggle_pause() -> void:
	if page == "Orbital lab":
		return
	SimClock.paused = not SimClock.paused
	_update()


func _alert_pressed() -> void:
	if warp.active():
		warp.cancel()
	else:
		open(_alert_page)


func _input(ev: InputEvent) -> void:
	if not _initialized or not ev is InputEventKey or ev.echo or not ev.pressed or ev.alt_pressed or ev.ctrl_pressed or ev.meta_pressed:
		return
	var code: Key = ev.physical_keycode if ev.physical_keycode else ev.keycode
	if code == KEY_F3 or (code == KEY_ESCAPE and panel.visible):
		toggle()
	elif code == KEY_P and panel.visible and page != "Orbital lab" and not panel.get_viewport().gui_get_focus_owner() is LineEdit:
		_toggle_pause()
	elif code == KEY_F4 and (not panel.visible or warp.active()):
		if warp.active():
			warp.cancel()
		else:
			var rows := warp.options()
			if rows.is_empty() and (warp.assist.fast_forwarding or warp.assist.can_fast_forward()):
				warp.assist.toggle_fast_forward()
			elif rows.is_empty():
				open("Missions")
			else:
				var chosen: Dictionary = rows[0]
				if warp.assist.coast_pending():
					chosen = {"at": warp.assist.coast_until, "label": "Retro preparation"}
				warp.start(chosen)
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(_event: InputEvent) -> void:
	if panel.visible:
		get_viewport().set_input_as_handled()


func snapshot() -> Dictionary:
	var state := {"duration": warp.duration, "warp": warp.active()}
	if pages.has("Emergencies"):
		state.exercise = pages.Emergencies.snapshot()
	return state


func begin_restore() -> void:
	warp.cancel("")
	pages.Recorder.begin_restore()


func cancel_restore() -> void:
	pages.Recorder.cancel_restore()


func restored() -> void:
	var state = main._runtime.restored_guidance.get("operations", {})
	if not state is Dictionary:
		state = {}
	warp.restore(state)
	pages.Emergencies.restore(state.exercise if state.get("exercise") is Dictionary else {})
	pages.Recorder.restored()
	if pages.has("Tracking"):
		pages.Tracking.restored()
	pages.Radio.restored()
	_resume_offer = false
	_dirty = true
	_last_epoch = Bus.command_epoch
	main._guide.refresh()


func slots() -> Array:
	var items := []
	for path in [main._checkpoint_path, _last_path]:
		_slot(items, path, "Manual save" if path == main._checkpoint_path else "Last session")
	for phase in main._flight.SAVES:
		_slot(items, main._flight._path(phase), "Auto · " + REPORT.phase_name(phase))
	items.sort_custom(func(a, b): return a.at > b.at)
	return items


func _slot(items: Array, path: String, label: String) -> void:
	var src := path if FileAccess.file_exists(path) else path + ".bak"
	if not FileAccess.file_exists(src):
		return
	var at := FileAccess.get_modified_time(src)
	var time := Time.get_datetime_string_from_unix_time(at, true)
	items.append({"path": path, "at": at, "label": label + "   ·   " + time + " UTC"})


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _initialized:
		_autosave()


func _autosave() -> void:
	if SimClock.manual or not _dirty or main._restart_pending or not is_inside_tree():
		return
	if page == "Orbital lab" and panel.visible:
		close()
	main._flight.save(_last_path)
	_saved_at = Time.get_ticks_msec()


func _process(dt: float) -> void:
	if not _initialized:
		return
	_timer += dt
	_elapsed += dt
	if _timer < 0.15:
		return
	_timer = 0
	if warp.active() or (_elapsed > 0.5 and Bus.command_epoch != _last_epoch):
		_dirty = true
		_resume_offer = false
	_last_epoch = Bus.command_epoch
	if not SimClock.manual and Time.get_ticks_msec() - _saved_at > 45000 and not panel.visible and not SimClock.paused:
		_autosave()
	_update()


func _update() -> void:
	_pause.visible = page != "Orbital lab"
	_pause.text = "Resume" if SimClock.paused else "Pause"
	_get.text = "GET " + SimClock.get_display() + ("   PAUSED" if SimClock.paused else "   %d×" % SimClock.rate)
	var phase: String = main._sequencer.phase
	var alert := ""
	var note := ""
	var colour := UI.MINT
	_alert_page = "Readiness"
	var drill: Node = pages.Emergencies
	if warp.active():
		alert = "EVENT WARP    /    CANCEL"
		note = warp.caption()
		_alert_page = "Missions"
	elif drill.current != "":
		_alert_page = "Emergencies"
		colour = UI.AMBER
		alert = "TRAINING ANOMALY"
		if drill.level == 0:
			note = drill.response()[0]
		elif drill.level == 1:
			note = drill.CASES[drill.current][2]
		else:
			alert = ""
	elif drill.pending != "" and phase == drill.CASES[drill.pending][1] and not drill.requirement(drill.pending).is_empty():
		_alert_page = "Emergencies"
		alert = "PREPARE EXERCISE"
		note = drill.requirement(drill.pending)
	elif not Bus.get_value("present.comfort.authentic", false):
		if _resume_offer:
			alert = "RESUME FLIGHT    /    F3"
			note = "Open your recent saves and flight plans"
			_alert_page = "Missions"
		elif phase != "retro_prep" and phase != "orbit_coast":
			var s := READY.status(main._controls, main._guide.assist)
			alert = s.title
			note = s.reason
			colour = UI.MINT if s.ready else UI.AMBER
	var radio: String = pages.Radio.live_text()
	var notice: String = main._flight.notice()
	if page == "Orbital lab" and panel.visible:
		_status.text = "Orbital lab   ·   Separate training clock" + ("    /    Gemini IV paused" if SimClock.paused else "    /    Start an exercise to pause Gemini IV")
	elif warp.active():
		_status.text = warp.caption() + "   ·   F4 to cancel"
	elif radio != "" or notice != "":
		_status.text = radio if radio != "" else notice
	else:
		_status.text = "Gemini IV   ·   " + REPORT.phase_name(phase) + "    /    " + main._guide.assist.step_text()
	_status.tooltip_text = _status.text
	if panel.visible:
		_resize()
	var show: bool = not panel.visible and main._guide._capture_visible and alert != ""
	if _alert:
		var screen: Vector2 = get_viewport().get_visible_rect().size
		var room: float = screen.x - (main._guide._panel.size.x + 42 if main._guide.is_shown() else 28.0)
		_alert.visible = show and room >= 290
		_alert.position = Vector2(14, (156 if main._show_telemetry else 14) + (125 if main._guide._retro.panel.visible else 0))
		_alert_heading.text = alert
		_alert_heading.add_theme_color_override("font_color", colour)
		_alert_text.text = note
		var width := clampf(room, 290, 395)
		_alert_text.size = Vector2(width - 26, 0)
		_alert.size = Vector2(width, 44 + _alert_text.get_minimum_size().y)
	if _xr_status:
		_xr_status.visible = show
		_xr_status.text = alert + "\n" + note.left(57)
		_xr_status.modulate = colour
		if main._guide._retro.xr:
			_xr_status.position.y = -0.33 if main._guide._retro.xr.visible else 0.31
