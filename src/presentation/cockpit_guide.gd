## Crew-facing checklist and control reader. Presentation only: finding or
## reading a control never actuates it, advances simulation time or changes XR FOV.
extends Node

## The mission owner handles this explicit new-flight request. Merely choosing
## or reading a checklist never changes the running spacecraft.
signal start_flight_requested(phase: String, checklist_path: String)

const INK := Color(0.92, 0.95, 0.98)
const MUTED := Color(0.64, 0.72, 0.80)
const ACCENT := Color(0.48, 0.87, 0.73)
const VIEWS := ["checklist", "timeline", "systems", "debrief", "audio", "retrofire"]
const SYSTEMS := ["Electrical", "Oxygen", "Propulsion"]
const DIAGRAM := preload("res://src/presentation/systems_diagram.gd")
const FULL_FLIGHT := "G4-FULL-FLIGHT-001"

var assist: Node
var controls: Dictionary = {}
var rig: Node3D
var camera: Camera3D
var xr_mode := false
var catalog: Array = []
var selected_index := -1
var archive_toggle: Callable
var action_audio: Node
var menu: WristMenu
var flight: Node
var operations: Callable
var _view := "checklist"
var _system_index := 0
var _page := 0
var _pages: Array[String] = []
var _page_source := ""
var _hint_step := -1
var _retry_pending := ""

var _layer: CanvasLayer
var _panel: PanelContainer
var _navigation: HBoxContainer
var _view_selector: OptionButton
var _mode_selector: OptionButton
var _steps: VBoxContainer
var _audio_page: VBoxContainer
var _report: VBoxContainer
var _report_body: Label
var _system_selector: OptionButton
var _diagram: Control
var telemetry_visible := false
var _retro := preload("res://src/presentation/retro_monitor.gd").new()
var _retro_locate: Button
var _retry: Button
var _retry_cancel: Button
var _previous_save: Button
var _surprise: Button
var _fast_forward: Button
var _help_button: Button
var _back: Button
var _help_text: Label
var _locate: Button
var _subtitles: Button
var _replay: Button
var _compact := false
var _density: Button
var _current_card: PanelContainer
var _details: VBoxContainer
var _restart_button: Button
var _footer: HBoxContainer
var _shortcuts: Button
var _scroll: ScrollContainer
var _reopen: Button
var _resize_handle: Control
var _selector: OptionButton
var _title: Label
var _progress: Label
var _phases: HBoxContainer
const PHASES := {
	"Pad": ["prelaunch"], "Boost": ["launch", "launch_shutdown", "insertion"],
	"Orbit": ["orbit_coast"], "Retro": ["retro_prep", "retrofire", "abort_retrofire"],
	"Entry": ["coast_to_entry", "reentry"], "Chutes": ["chute_descent", "main_descent", "emergency_main_descent"], "Sea": ["splashdown"]
}
var _action: Label
var _state: Label
var _wait_bar: ProgressBar
var _warning: Label
var _start_flight: Button
var _start_confirmation: VBoxContainer
var _start_message: Label
var _confirm_start: Button
var _cancel_start: Button
var _pending_start_phase := ""
var _continue: Button
var _find: Button
var _rows: VBoxContainer
var _reader: Label
var _reader_box: VBoxContainer
var _audio_status: Label
var _preview_button: Button
var _now_playing: Label
var _clip_controls: VBoxContainer
var _action_toggle: Button
var _clip_selector: OptionButton
var _clip_trigger: Label
var _clip_button: Button
var _xr_card: Node3D
var _xr_text: Label3D
var _xr_screen: SubViewport
var _xr_paths: Sprite3D
var _shown := true
var _capture_visible := true
## Authentic mode suppresses automatic helpers, but an explicit request may
## open this checklist without changing comfort preferences or flight state.
var _authentic_open := false
var _reader_id := ""
var _retro_reader := ""
var _reader_step := -1
var _width := 386.0
var _resizing := false
var _elapsed := 0.0
var _last_rows := ""


func setup(assist_node: Node, control_nodes: Dictionary, rig_node: Node3D,
		camera_node: Camera3D, use_xr: bool, procedures: Array) -> void:
	assist = assist_node
	controls = control_nodes
	rig = rig_node
	camera = camera_node
	xr_mode = use_xr
	catalog = procedures.duplicate(true)
	if xr_mode:
		_build_xr()
	else:
		_build_desktop()
	if assist != null and assist.has_signal("changed"):
		assist.connect("changed", refresh)
	Bus.subscribe("present.comfort.authentic", _authentic_changed)
	if not catalog.is_empty():
		select_index(0)
	else:
		refresh()
	_release_mouse_look()


func _exit_tree() -> void:
	Bus.unsubscribe("present.comfort.authentic", _authentic_changed)
	if is_instance_valid(_retro.xr):
		_retro.xr.queue_free()
	if is_instance_valid(_xr_card):
		_xr_card.queue_free()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.1:
		_elapsed = 0.0
		refresh()


func _authentic_changed(_value: Variant) -> void:
	_authentic_open = false
	_hint_step = -1
	refresh()


func is_shown() -> bool:
	return _shown and _capture_visible and (_authentic_open or not bool(Bus.get_value("present.comfort.authentic", false)))


func is_checklist_page() -> bool:
	return _view == "checklist"


func toggle() -> void:
	if not _capture_visible:
		return
	# Toggle the visible result, not a flag that authentic mode may suppress.
	_shown = not is_shown()
	_authentic_open = _shown and bool(Bus.get_value("present.comfort.authentic", false))
	if not _shown:
		_pending_start_phase = ""
		_retry_pending = ""
	if _shown:
		_reader_id = ""
		_release_mouse_look()
	refresh()


## Own these shortcuts alongside their panel. Some embedded/forwarded events
## provide only keycode. Leave text editing, modifier shortcuts and repeats alone.
func _unhandled_key_input(event: InputEvent) -> void:
	if not _capture_visible or not event is InputEventKey or not event.pressed or event.echo \
			or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return
	var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
	match code:
		KEY_C:
			if event.shift_pressed:
				next_checklist()
			else:
				toggle()
		KEY_N:
			if not is_shown() or not is_checklist_page():
				return
			acknowledge()
		_:
			return
	get_viewport().set_input_as_handled()


func _release_mouse_look() -> void:
	if not xr_mode and is_shown() and rig != null and rig.has_method("release_mouse_look"):
		rig.release_mouse_look()


## Screenshots can suppress helpers without changing the crew's selection.
func set_capture_visible(value: bool) -> void:
	_capture_visible = value
	refresh()


func select_index(index: int) -> void:
	if catalog.is_empty() or assist == null:
		return
	selected_index = posmod(index, catalog.size())
	_view = "checklist"
	_hint_step = -1
	_retry_pending = ""
	_reader_id = ""
	_pending_start_phase = ""
	if _scroll:
		_scroll.scroll_vertical = 0
	assist.load(str(catalog[selected_index].get("path", "")))
	if _selector != null:
		_selector.select(selected_index)
	refresh()


func next_checklist() -> void:
	if not _capture_visible:
		return
	_shown = true
	_authentic_open = bool(Bus.get_value("present.comfort.authentic", false))
	select_index(selected_index + 1)
	_release_mouse_look()


func restart() -> void:
	select_index(selected_index)


func show_view(view: String) -> void:
	if not _capture_visible:
		return
	if _compact and view != "checklist":
		_toggle_density()
	_view = view
	_page = 0
	_pending_start_phase = ""
	_retry_pending = ""
	_reader_id = ""
	_shown = true
	_authentic_open = bool(Bus.get_value("present.comfort.authentic", false))
	if _scroll:
		_scroll.scroll_vertical = 0
	_release_mouse_look()
	refresh()


func _select_system(index: int) -> void:
	_system_index = posmod(index, SYSTEMS.size())
	if _diagram:
		_diagram.system_index = _system_index
		_diagram.queue_redraw()
	refresh()


func _retry_checkpoint() -> void:
	if not flight or not flight.can_retry():
		return
	if _retry_pending == flight.retry_label():
		_retry_pending = ""
		flight.retry()
	else:
		_retry_pending = flight.retry_label()
	refresh()


func menu_action(id: String) -> void:
	if not _capture_visible:
		return
	if id in ["hint", "locate", "fast_forward"] and Bus.get_value("present.comfort.authentic", false):
		return
	match id:
		"fast_forward":
			if is_shown() and is_checklist_page() and (assist.fast_forwarding or assist.can_fast_forward()):
				assist.toggle_fast_forward()
		"checklist", "timeline", "systems", "debrief", "retrofire":
			if id == "systems" and _view == "systems" and is_shown() and _xr_paths:
				_diagram.selected_control(true)
				refresh()
				return
			show_view(id)
			return
		"previous", "next":
			var offset := 1 if id == "next" else -1
			if _view == "systems":
				_select_system(_system_index + offset)
				return
			_page = clampi(_page + offset, 0, maxi(0, _pages.size() - 1))
		"hint":
			if flight:
				_hint_step = -1 if _hint_step == assist.step else assist.step
				show_view("checklist")
				return
		"locate":
			if _view == "retrofire" and _retro.state:
				read_control(_retro.state.target)
			elif _correcting_retro():
				inspect_current()
			elif flight:
				read_control(str(flight.hint().get("target", "")))
				return
		"next_retry":
			if flight and flight.retry_count() > 1:
				flight.next_retry()
			show_view("debrief")
			return
		"surprise":
			if flight:
				flight.toggle_surprise()
		"subtitles":
			if action_audio:
				action_audio.subtitles_enabled = not action_audio.subtitles_enabled
		"replay":
			if action_audio:
				action_audio.replay_last()
	refresh()


func toggle_archive_audio() -> void:
	if archive_toggle.is_valid():
		archive_toggle.call()
	refresh()


func _toggle_action_audio() -> void:
	if is_instance_valid(action_audio):
		action_audio.toggle_action_audio()
		refresh()


func _select_clip(index: int) -> void:
	if is_instance_valid(action_audio):
		action_audio.action_index = index
		refresh()


func _toggle_clip() -> void:
	if is_instance_valid(action_audio):
		action_audio.toggle_action_clip(action_audio.action_index)
		refresh()


func _refresh_clips(playing: String) -> void:
	_now_playing.visible = not playing.is_empty()
	_now_playing.text = playing
	_subtitles.visible = is_instance_valid(action_audio)
	_replay.visible = _subtitles.visible
	if _subtitles.visible:
		_subtitles.text = "Subtitles · " + ("ON" if action_audio.subtitles_enabled else "OFF")
		_replay.disabled = action_audio.has_method("can_replay") and not action_audio.can_replay()
	_clip_controls.visible = is_instance_valid(action_audio) and not action_audio.action_clips.is_empty()
	if not _clip_controls.visible:
		return
	# The wrist menu can change either setting while the guide is open.
	_action_toggle.text = "Auto-play on flight events · " + ("ON" if action_audio.action_enabled else "OFF")
	if _clip_selector.item_count != action_audio.action_clips.size():
		_clip_selector.clear()
		for clip in action_audio.action_clips:
			_clip_selector.add_item(clip.title)
	var index: int = action_audio.action_index
	_clip_selector.select(index)
	_clip_trigger.text = action_audio.action_clips[index].trigger
	_clip_button.text = "Play clip" if playing.is_empty() else "Stop clip"


func audio_status_text() -> String:
	if bool(Bus.get_value("audio.archive.preview", false)):
		return "Playing archive sample: GET 097:00:09 (3:57). Independent of this flight."
	if is_instance_valid(action_audio) and not action_audio.action_title.is_empty():
		return "Starting the archive sample will stop the current clip."
	if not bool(Bus.get_value("audio.archive.available", false)):
		return "Recording missing. Update the simulator to install the bundled mission audio."
	if SimClock.rate != 1.0:
		return "Mission radio waits for 1x speed. You can listen to the archive sample at any time."
	if not bool(Bus.get_value("comms.pass.in_window", false)):
		return "No recording at this mission time. You can play the full pass below."
	if not bool(Bus.get_value("comms.cue.asset_ready", false)):
		return "This pass has a transcript but no recording installed. One archive sample is available below."
	if not bool(Bus.get_value("comms.cue.active", false)):
		return "Mission recording ready. Power the UHF radio to receive it."
	return "Mission recording paused." if SimClock.paused else "Playing mission recording at the current mission time."


func acknowledge() -> void:
	if is_checklist_page() and _pending_start_phase.is_empty() and assist != null and assist.can_acknowledge():
		assist.acknowledge()
	refresh()


func offered_start_phase() -> String:
	if assist == null or assist.warning().is_empty():
		return ""
	var phase := str(assist.proc.get("start", ""))
	return phase if phase in ["prelaunch", "orbit_coast"] else ""


func request_flight_start() -> void:
	var phase := offered_start_phase()
	if not _capture_visible or phase.is_empty():
		return
	_pending_start_phase = phase
	_view = "checklist"
	_shown = true
	_authentic_open = bool(Bus.get_value("present.comfort.authentic", false))
	_reader_id = ""
	_release_mouse_look()
	refresh()


## The wrist button uses a second deliberate press after displaying the warning.
func start_or_confirm_flight() -> void:
	if _pending_start_phase.is_empty():
		request_flight_start()
	else:
		confirm_flight_start()


func cancel_flight_start() -> void:
	_pending_start_phase = ""
	refresh()


func confirm_flight_start() -> void:
	if not is_shown() or _pending_start_phase.is_empty():
		return
	var phase := _pending_start_phase
	_pending_start_phase = ""
	if phase == offered_start_phase():
		start_flight_requested.emit(phase, assist.path)
	refresh()


func inspect_current() -> void:
	read_control(str(Bus.get_value("present.checklist.next_control", "")))


func _correcting_retro() -> bool:
	return assist != null and assist.current().get("target") == "ManFireRetro" and assist.warning().is_empty() \
			and Bus.get_value("present.checklist.next_control", "") != "ManFireRetro"


func read_control(id: String) -> void:
	if not _capture_visible or (bool(Bus.get_value("present.comfort.authentic", false)) and not _authentic_open) \
			or not controls.has(id) or not is_instance_valid(controls[id]):
		return
	_view = "checklist"
	_reader_id = id
	_retro_reader = id if _correcting_retro() and id == Bus.get_value("present.checklist.next_control") else ""
	_reader_step = assist.step if assist != null else -1
	if _scroll:
		_scroll.scroll_vertical = 0
	_shown = true
	_release_mouse_look()
	if not xr_mode and rig != null and rig.has_method("focus_control") and controls[id] is ControlBase:
		rig.focus_control(controls[id])
	refresh()
	if _scroll and is_inside_tree() and not get_tree().process_frame.is_connected(_scroll_to_reader):
		get_tree().process_frame.connect(_scroll_to_reader, CONNECT_ONE_SHOT | CONNECT_DEFERRED)


func _scroll_to_reader() -> void:
	# Switching from a long report can leave the previous scroll range in
	# place until Godot lays out the newly visible checklist.
	if is_inside_tree() and _reader_box.is_visible_in_tree():
		_scroll.ensure_control_visible(_reader_box)


func _return_to_step() -> void:
	_reader_id = ""
	if _scroll:
		_scroll.scroll_vertical = 0
	refresh()


func _sync_visibility() -> void:
	var shown := is_shown()
	if _panel != null:
		_panel.visible = shown
		_reopen.visible = _capture_visible and not shown
		_resize_handle.visible = shown and not _compact
	if is_instance_valid(_xr_card):
		_xr_card.visible = shown
		if _xr_paths:
			_xr_paths.visible = shown and _view == "systems"
			_diagram.visible = _xr_paths.visible
			_xr_screen.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if _xr_paths.visible else SubViewport.UPDATE_DISABLED


func _label(parent: Node, node_name: String, size: int, colour: Color = INK) -> Label:
	var label := Label.new()
	label.name = node_name
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(parent: Node, node_name: String, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_force_pass_scroll_events = false
	button.custom_minimum_size.y = 38
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _option(parent: Node, node_name: String, callback: Callable) -> OptionButton:
	var option := OptionButton.new()
	option.name = node_name
	option.focus_mode = Control.FOCUS_NONE
	option.mouse_force_pass_scroll_events = false
	option.custom_minimum_size.y = 38
	option.fit_to_longest_item = false
	option.item_selected.connect(callback)
	option.get_popup().popup_hide.connect(option.release_focus)
	parent.add_child(option)
	return option


func _style(colour: Color, border: Color = Color(0.21, 0.30, 0.36)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = colour
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(9)
	box.content_margin_left = 15
	box.content_margin_right = 15
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	return box


func _build_desktop() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "ChecklistLayer"
	_layer.layer = 12
	add_child(_layer)
	_retro.build_desktop(self, _layer)
	_panel = PanelContainer.new()
	_panel.name = "ChecklistPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.mouse_force_pass_scroll_events = false
	_panel.add_theme_stylebox_override("panel", _style(Color(0.035, 0.055, 0.075, 0.97)))
	_panel.add_theme_font_size_override("font_size", 17)
	_layer.add_child(_panel)
	# Wrapped labels acquire their width during container sorting. Reapply the
	# viewport bounds after their minimum height settles, including resize.
	_panel.minimum_size_changed.connect(_layout_desktop, CONNECT_DEFERRED)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	_panel.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var caption := _button(header, "Operations", "Ops [F3]", func():
		if operations.is_valid():
			operations.call())
	caption.add_theme_color_override("font_color", ACCENT)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_density = _button(header, "Density", "Step only", _toggle_density)
	_density.size_flags_horizontal = Control.SIZE_SHRINK_END
	_button(header, "Collapse", "Hide [C]", toggle).size_flags_horizontal = Control.SIZE_SHRINK_END
	_navigation = HBoxContainer.new()
	body.add_child(_navigation)
	_view_selector = _option(_navigation, "ViewSelector", func(index): show_view(VIEWS[index]))
	_view_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for view in VIEWS:
		_view_selector.add_item(view.capitalize())
	_mode_selector = _option(_navigation, "FlightMode", func(index): menu.set_mode(WristMenu.MODES[index]))
	_mode_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mode_selector.tooltip_text = "Guided offers hints and speeds up waits. Assisted offers help on request. Authentic hides the aids."
	for mode in WristMenu.MODES:
		_mode_selector.add_item(mode.capitalize())
	_selector = _option(body, "ProcedureSelector", select_index)
	_selector.clip_text = true
	_selector.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for item in catalog:
		_selector.add_item(str(item.get("title", "Checklist")))
	_phases = HBoxContainer.new()
	_phases.add_theme_constant_override("separation", 3)
	body.add_child(_phases)
	for phase in PHASES:
		var segment := _label(_phases, phase, 13, MUTED)
		segment.text = phase
		segment.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.autowrap_mode = TextServer.AUTOWRAP_OFF
		segment.add_theme_stylebox_override("normal", _style(Color("172934")))
		var style: StyleBoxFlat = segment.get_theme_stylebox("normal")
		style.set_content_margin_all(1)
		style.set_corner_radius_all(4)
	_progress = _label(body, "Progress", 15, MUTED)
	_now_playing = _label(body, "NowPlaying", 15, ACCENT)
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.name = "ContentScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	scroll.mouse_force_pass_scroll_events = false
	body.add_child(scroll)
	_steps = _page_container("Checklist", scroll)
	_title = _label(_steps, "Title", 21)
	_warning = _label(_steps, "StartingConditions", 17, Color(1.0, 0.78, 0.44))
	_start_flight = _button(_steps, "StartFlight", "Start on launch pad", request_flight_start)
	_start_confirmation = VBoxContainer.new()
	_start_confirmation.name = "NewFlightConfirmation"
	_steps.add_child(_start_confirmation)
	_start_message = _label(_start_confirmation, "Message", 18, Color(1.0, 0.78, 0.44))
	_confirm_start = _button(_start_confirmation, "ConfirmStart", "Start new flight", confirm_flight_start)
	_cancel_start = _button(_start_confirmation, "CancelStart", "Keep current flight", cancel_flight_start)
	_current_card = PanelContainer.new()
	_current_card.add_theme_stylebox_override("panel", _style(Color(0.075, 0.12, 0.15), Color(0.26, 0.56, 0.49)))
	_steps.add_child(_current_card)
	var current_box := VBoxContainer.new()
	current_box.add_theme_constant_override("separation", 9)
	_current_card.add_child(current_box)
	_label(current_box, "CurrentCaption", 13, ACCENT).text = "CURRENT STEP"
	_action = _label(current_box, "CurrentAction", 22)
	_state = _label(current_box, "ControlState", 18, Color(0.81, 0.88, 0.95))
	_wait_bar = ProgressBar.new()
	_wait_bar.name = "WaitProgress"
	_wait_bar.show_percentage = false
	_wait_bar.max_value = 1.0
	_wait_bar.step = 0.0
	_wait_bar.custom_minimum_size.y = 7
	_wait_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in ["background", "fill"]:
		var style := StyleBoxFlat.new()
		style.bg_color = ACCENT if part == "fill" else Color(0.18, 0.27, 0.32)
		style.set_corner_radius_all(3)
		_wait_bar.add_theme_stylebox_override(part, style)
	current_box.add_child(_wait_bar)
	_help_text = _label(current_box, "Instructor", 16, ACCENT)
	_locate = _button(current_box, "Locate", "Locate control", menu_action.bind("locate"))
	_reader_box = VBoxContainer.new()
	_reader_box.name = "ControlReader"
	_steps.add_child(_reader_box)
	_reader = _label(_reader_box, "Reading", 22)
	_button(_reader_box, "BackToStep", "Return to current step", _return_to_step)
	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 11)
	_steps.add_child(_details)
	_rows = VBoxContainer.new()
	_rows.name = "NearbySteps"
	_rows.add_theme_constant_override("separation", 10)
	_details.add_child(_rows)
	_restart_button = _button(_details, "Restart", "Restart this checklist", restart)
	_build_audio(scroll)
	_build_report(scroll)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	body.add_child(actions)
	_continue = _button(actions, "Continue", "Continue [N]", acknowledge)
	_find = _button(actions, "FindControl", "Find control", inspect_current)
	_fast_forward = _button(actions, "FastForward", "", menu_action.bind("fast_forward"))
	_help_button = _button(actions, "Hint", "Hint", menu_action.bind("hint"))
	_back = _button(actions, "BackToChecklist", "Back to checklist", show_view.bind("checklist"))
	_footer = HBoxContainer.new()
	body.add_child(_footer)
	var hint := _label(_footer, "Hint", 13, MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.text = "Z inspect · Esc return\nDrag the left edge to resize"
	_shortcuts = _button(_footer, "Help", "Help [F1]", func(): flight.show_help())
	_shortcuts.size_flags_horizontal = Control.SIZE_SHRINK_END
	_shortcuts.add_theme_font_size_override("font_size", 14)
	_shortcuts.tooltip_text = "Show keyboard shortcuts"
	_resize_handle = Control.new()
	_resize_handle.name = "ResizeHandle"
	_resize_handle.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	_resize_handle.mouse_filter = Control.MOUSE_FILTER_STOP
	_resize_handle.mouse_force_pass_scroll_events = false
	_layer.add_child(_resize_handle)
	_resize_handle.gui_input.connect(_resize_input)
	_reopen = Button.new()
	_reopen.name = "OpenChecklist"
	_reopen.text = "Checklist [C]"
	_reopen.focus_mode = Control.FOCUS_NONE
	_reopen.mouse_force_pass_scroll_events = false
	_reopen.custom_minimum_size = Vector2(156, 42)
	_reopen.pressed.connect(toggle)
	_layer.add_child(_reopen)
	get_viewport().size_changed.connect(_layout_desktop)
	_layout_desktop()


func _page_container(id: String, scroll: ScrollContainer) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = id
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 11)
	scroll.add_child(box)
	return box


func _build_audio(scroll: ScrollContainer) -> void:
	_audio_page = _page_container("Audio", scroll)
	_label(_audio_page, "AudioCaption", 13, ACCENT).text = "MISSION AUDIO"
	var playback := HBoxContainer.new()
	_audio_page.add_child(playback)
	_subtitles = _button(playback, "Subtitles", "Subtitles", menu_action.bind("subtitles"))
	_replay = _button(playback, "Replay", "Replay last", menu_action.bind("replay"))
	_clip_controls = VBoxContainer.new()
	_clip_controls.add_theme_constant_override("separation", 7)
	_audio_page.add_child(_clip_controls)
	_action_toggle = _button(_clip_controls, "ActionAudio", "", _toggle_action_audio)
	_label(_clip_controls, "ClipCaption", 15).text = "Historical radio clip · Auto needs UHF at 1×"
	_clip_selector = _option(_clip_controls, "ClipSelector", _select_clip)
	_clip_selector.clip_text = true
	_clip_selector.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_clip_trigger = _label(_clip_controls, "ClipTrigger", 15, MUTED)
	_clip_button = _button(_clip_controls, "PlayClip", "Play clip", _toggle_clip)
	_audio_status = _label(_audio_page, "AudioStatus", 15, MUTED)
	_preview_button = _button(_audio_page, "ArchivePreview", "Listen to mission recording", toggle_archive_audio)


func _build_report(scroll: ScrollContainer) -> void:
	_report = _page_container("Report", scroll)
	_system_selector = _option(_report, "SystemSelector", _select_system)
	for system in SYSTEMS:
		_system_selector.add_item(system)
	_diagram = DIAGRAM.new()
	_diagram.locate.connect(read_control)
	_report.add_child(_diagram)
	_retry = _button(_report, "Retry", "Retry checkpoint", _retry_checkpoint)
	_retry_cancel = _button(_report, "CancelRetry", "Keep current flight", show_view.bind("debrief"))
	_previous_save = _button(_report, "PreviousSave", "Previous save", menu_action.bind("next_retry"))
	_surprise = _button(_report, "Surprise", "Surprise fault", menu_action.bind("surprise"))
	_retro_locate = _button(_report, "LocateRetro", "Locate control", menu_action.bind("locate"))
	_report_body = _label(_report, "ReportText", 17)


func _toggle_density() -> void:
	_compact = not _compact
	_density.text = "Full list" if _compact else "Step only"
	_action.add_theme_font_size_override("font_size", 18 if _compact else 22)
	_selector.visible = not _compact
	_title.visible = not _compact
	_details.visible = not _compact
	_restart_button.visible = not _compact
	_scroll.scroll_vertical = 0
	_layout_desktop()
	refresh()


func _layout_desktop() -> void:
	# A new flight can detach this guide while a minimum-size notification is
	# already deferred. It no longer has a viewport at that point.
	if not is_inside_tree() or _panel == null or _resize_handle == null or _reopen == null:
		return
	var screen := get_viewport().get_visible_rect().size
	_width = clampf(_width, minf(320.0, screen.x - 28.0), minf(560.0, screen.x - 28.0))
	var w := minf(_width, 346.0) if _compact else _width
	var h := minf(screen.y - 28.0, 390.0) if _compact else screen.y - 28.0
	_panel.position = Vector2(screen.x - w - 14.0, 14.0)
	_panel.size = Vector2(w, maxf(200.0, h))
	_resize_handle.position = _panel.position
	_resize_handle.size = Vector2(9, _panel.size.y)
	_reopen.position = Vector2(screen.x - 170.0, screen.y - 56.0)
	_reopen.size = Vector2(156, 42)


func _resize_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_resizing = event.pressed
	elif event is InputEventMouseMotion and _resizing:
		_width -= event.relative.x
		_layout_desktop()
	get_viewport().set_input_as_handled()


func _build_xr() -> void:
	if camera == null:
		return
	_retro.build_xr(camera)
	_xr_card = Node3D.new()
	_xr_card.name = "ChecklistReadingCard"
	_xr_card.position = Vector3(0.12, -0.04, -0.80)
	camera.add_child(_xr_card)
	var backing := MeshInstance3D.new()
	backing.name = "Card"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.62, 0.52)
	backing.mesh = quad
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# An explicit reading aid must remain legible when the cockpit is closer
	# than the comfortable stereo reading distance. No camera/FOV change.
	material.no_depth_test = true
	material.render_priority = 100
	material.albedo_color = Color(0.035, 0.055, 0.075)
	backing.material_override = material
	_xr_card.add_child(backing)
	_xr_text = Label3D.new()
	_xr_text.name = "ReadingText"
	_xr_text.font_size = 42
	_xr_text.pixel_size = 0.0006
	_xr_text.width = 940
	_xr_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_xr_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_xr_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_xr_text.outline_size = 2
	_xr_text.no_depth_test = true
	_xr_text.render_priority = 101
	_xr_text.modulate = INK
	_xr_text.position = Vector3(-0.282, 0.235, 0.002)
	_xr_card.add_child(_xr_text)


## Allocate a 2D overlay on first use only. The wrist switches components
## without moving the headset or writing any cockpit commands.
func _xr_systems() -> void:
	if not _xr_screen:
		_xr_screen = SubViewport.new()
		_xr_screen.disable_3d = true
		_xr_screen.transparent_bg = true
		_xr_screen.size = Vector2i(960, 735)
		_xr_screen.size_2d_override = Vector2i(320, 245)
		_xr_screen.size_2d_override_stretch = true
		add_child(_xr_screen)
		_diagram = DIAGRAM.new()
		_diagram.size = Vector2(320, 245)
		_diagram.selection = 0
		_diagram.system_index = _system_index
		_xr_screen.add_child(_diagram)
		_xr_paths = Sprite3D.new()
		_xr_paths.texture = _xr_screen.get_texture()
		_xr_paths.position = Vector3(0, -0.034, 0.002)
		_xr_paths.pixel_size = 0.00056
		_xr_paths.no_depth_test = true
		_xr_paths.render_priority = 102
		_xr_card.add_child(_xr_paths)
		_sync_visibility()
	var id: String = _diagram.selected_control()
	_xr_text.font_size = 36
	_xr_text.text = "%s\n%s   %s" % [SYSTEMS[_system_index], _control_name(id), _control_state(id)]


func _control_name(id: String) -> String:
	var control: Node = controls.get(id)
	if control == null:
		return id
	if "label" in control and str(control.get("label")) != "":
		return str(control.get("label"))
	return id


func _control_state(id: String) -> String:
	var control: Node = controls.get(id)
	if control == null:
		return ""
	if "closed" in control:
		if _is_lever_breaker(control):
			return "ON / CLOSED" if bool(control.get("closed")) else "OFF / OPEN"
		return "PUSHED / CLOSED" if bool(control.get("closed")) else "PULLED / OPEN"
	if "position_index" in control:
		var index := int(control.get("position_index"))
		var labels: Variant = control.get("labels") if "labels" in control else null
		if labels != null and index >= 0 and index < labels.size():
			return str(labels[index])
		return "Position %d" % (index + 1)
	if "value" in control:
		var value: Variant = control.get("value")
		if value is bool:
			if control.has_method("pull"):
				return "PULLED" if value else "RELEASED"
			return "PRESSED" if value else "RELEASED"
		return str(value)
	return ""


## A lever switch/breaker (switch_breaker.gd) rather than a push-pull one.
static func _is_lever_breaker(control: Node) -> bool:
	return "closed" in control and "throw_deg" in control


func _read_text(id: String) -> String:
	var control: Node = controls.get(id)
	if control == null:
		return ""
	var text := "%s\nCurrent: %s" % [_control_name(id), _control_state(id)]
	if "labels" in control:
		text += "\nPositions: " + " / ".join(control.get("labels"))
	elif "closed" in control:
		text += "\nLever up for ON · down for OFF" if _is_lever_breaker(control) else "\nPush to close · Pull to open"
	elif control.has_method("pull"):
		text += "\nPull and release"
	elif control.has_method("press"):
		text += "\nPress and release"
	if "guard_open" in control and "guarded" in control and bool(control.get("guarded")):
		text += "\nGuard: " + ("OPEN" if bool(control.get("guard_open")) else "CLOSED")
	if flight:
		var note: String = flight.control_note(id)
		if not note.is_empty():
			text += "\n" + note
	return text


func _refresh_view() -> void:
	var checklist := is_checklist_page()
	_navigation.visible = not _compact
	_mode_selector.visible = menu != null
	if menu and menu.comfort:
		_mode_selector.select(WristMenu.MODES.find(menu.comfort.mode))
	_view_selector.select(VIEWS.find(_view))
	_density.visible = checklist
	_selector.visible = checklist and not _compact
	_steps.visible = checklist
	_progress.visible = checklist
	_phases.visible = checklist and not _compact and get_viewport().get_visible_rect().size.y >= 650
	if _phases.visible:
		var current_phase: String = Bus.get_value("mission.phase", "")
		for segment in _phases.get_children():
			var here: bool = current_phase in PHASES[segment.text]
			var style: StyleBoxFlat = segment.get_theme_stylebox("normal")
			var bg := Color("215653") if here else Color("172934")
			if style.bg_color != bg:
				style.bg_color = bg
				segment.add_theme_color_override("font_color", ACCENT if here else MUTED)
	_footer.visible = checklist and not _compact
	_shortcuts.visible = flight != null
	_back.visible = not checklist
	_audio_page.visible = _view == "audio"
	_report.visible = not checklist and not _audio_page.visible
	if not _report.visible or not flight:
		return
	var systems := _view == "systems"
	_system_selector.visible = systems
	_diagram.visible = systems
	_system_selector.select(_system_index)
	_retro_locate.visible = _view == "retrofire" and _retro.state != null and controls.has(_retro.state.target) \
			and not Bus.get_value("present.comfort.authentic", false)
	if _retro_locate.visible:
		_retro_locate.text = "Locate " + _control_name(_retro.state.target)
	_report_body.text = _report_text()
	var debrief := _view == "debrief"
	_retry.visible = debrief
	_retry.disabled = not flight.can_retry()
	if _retry_pending != flight.retry_label():
		_retry_pending = ""
	_surprise.visible = debrief and _retry_pending.is_empty()
	_surprise.text = flight.surprise_label()
	_retry.text = flight.retry_label() if _retry_pending.is_empty() else "Confirm retry · Replace flight"
	_retry_cancel.visible = not _retry_pending.is_empty()
	_previous_save.visible = debrief and flight.retry_count() > 1 and _retry_pending.is_empty()


func _report_text() -> String:
	match _view:
		"retrofire": return _retro.state.report()
		"timeline": return flight.timeline()
		"systems":
			var ancillary: Node = flight._main.get("_ancillary") if flight and flight.get("_main") else null
			return "Select a component to find its control." + ("\n\n" + ancillary.report() if ancillary else "")
		"debrief": return flight.debrief()
	return ""


## Use the rendered line breaks so long logs remain readable at headset scale.
func _xr_report() -> void:
	if _view == "systems":
		_xr_systems()
		return
	var source := _report_text()
	if source != _page_source or _pages.is_empty():
		_page_source = source
		_pages.clear()
		var paragraph := TextParagraph.new()
		paragraph.width = _xr_text.width
		paragraph.add_string(source, ThemeDB.fallback_font, 38)
		for i in range(0, paragraph.get_line_count(), 9):
			var start := paragraph.get_line_range(i).x
			var end := paragraph.get_line_range(mini(i + 8, paragraph.get_line_count() - 1)).y
			_pages.append(source.substr(start, end - start).strip_edges())
		if _pages.is_empty():
			_pages.append("No entries yet.")
		_page = mini(_page, _pages.size() - 1)
	var heading: String = _view.capitalize()
	var footer := "PREV / NEXT · %d of %d" % [_page + 1, _pages.size()]
	if _view == "retrofire" and controls.has(_retro.state.target) and not Bus.get_value("present.comfort.authentic", false):
		footer += "\nLOCATE · " + _control_name(_retro.state.target)
	if _view == "debrief" and flight.can_retry():
		footer += "\n" + str(flight.retry_label())
	_xr_text.font_size = 38
	_xr_text.text = heading + "\n\n" + _pages[_page] + "\n\n" + footer


func refresh() -> void:
	_sync_visibility()
	if assist == null or not assist.has_method("progress"):
		return
	_retro.update(self, _capture_visible and not Bus.get_value("present.comfort.authentic", false))
	var progress: Dictionary = assist.progress()
	var done := bool(progress.get("done", false))
	var title := str(catalog[selected_index].get("title", "")) if selected_index >= 0 else str(assist.title())
	if assist.proc.get("id") == FULL_FLIGHT:
		title = assist.title()
	var summary := "%d of %d complete" % [int(progress.get("completed", 0)), int(progress.get("total", 0))]
	var playing := ""
	if is_instance_valid(action_audio) and not action_audio.action_title.is_empty():
		playing = "Archive · " + action_audio.action_title
	var action := "Checklist complete" if done else str(assist.step_text())
	if action.is_empty():
		action = "Choose a checklist to begin."
	var target := str(Bus.get_value("present.checklist.next_control", ""))
	if not _retro_reader.is_empty() and _reader_id == _retro_reader and target != _retro_reader:
		_reader_id = ""
		_retro_reader = ""
		if _scroll:
			_scroll.scroll_vertical = 0
	var wait: Dictionary = assist.wait_feedback()
	var speed := "%d×" % assist.WAIT_RATE
	if _hint_step != assist.step:
		_hint_step = -1
	var requested := _hint_step >= 0
	var guided: bool = Bus.get_value("present.comfort.mode", "assisted") == "guided"
	var aids: bool = not Bus.get_value("present.comfort.authentic", false)
	var tip: Dictionary = flight.hint() if aids and flight and is_checklist_page() else {}
	if _correcting_retro():
		action = str(Bus.get_value("present.checklist.text", action))
		if not tip.get("rejected", false) or tip.get("target") == "ManFireRetro":
			tip = {"detail": "Open Retrofire for the firing circuit and crew checks.", "target": target}
	var help := str(tip.get("text", ""))
	if help == action:
		help = ""
	var detail := str(tip.get("detail", ""))
	var has_help := not help.is_empty() or not detail.is_empty()
	if requested and not detail.is_empty():
		help = (help + "\n" + detail).strip_edges()
	# Always explain a rejected command while the assisted checklist is
	# visible. Ordinary hints and longer explanations remain on demand.
	var automatic_help := guided or bool(tip.get("rejected", false))
	if not automatic_help and not requested:
		help = ""
	# An inspection from a previous step can cover the wait in Step only or VR.
	if not wait.is_empty() and _reader_step != assist.step and (_compact or xr_mode):
		_reader_id = ""
	var state := "Current: " + _control_state(target) if controls.has(target) else str(wait.get("text", ""))
	if "ecs_cabin_leak" in Bus.get_value("sim.faults.active", PackedStringArray()):
		if not state.is_empty():
			state += "\n"
		state += "Training pressure %.2f psia" % float(Bus.get_value("sim.faults.cabin_pressure_psia"))
	var warning := str(progress.get("warning", ""))
	var start_phase := offered_start_phase()
	if _pending_start_phase != start_phase:
		_pending_start_phase = ""
	var confirming := not _pending_start_phase.is_empty()
	var destination := "on the launch pad" if start_phase == "prelaunch" else "in the practice orbit"
	var start_message := "Start a new flight on the launch pad?" if start_phase == "prelaunch" else "Start a new flight in the practice orbit?"
	start_message += " Unsaved flight progress will be replaced. F5 saves the current flight first."
	var rows: Array = assist.get_rows()
	var current_index := int(progress.get("completed", 0))
	var nearby: Array = []
	for row in rows:
		if row["state"] == "current":
			continue  # Already shown on the current-step card.
		if int(row["index"]) >= maxi(0, current_index - 1) and int(row["index"]) <= current_index + 2:
			nearby.append(row)
	if _panel != null:
		_refresh_view()
		_title.text = title
		_title.visible = not _compact and (assist.proc.get("id") == FULL_FLIGHT or selected_index < 0)
		_progress.text = summary
		_action.text = action
		_state.text = state
		_state.visible = not state.is_empty()
		_wait_bar.visible = wait.has("fraction")
		_wait_bar.value = wait.get("fraction", 0.0)
		_warning.text = warning
		_warning.visible = not warning.is_empty() and warning != action
		_start_flight.visible = not start_phase.is_empty() and not confirming
		_start_flight.text = "Start on launch pad" if start_phase == "prelaunch" else "Start practice orbit"
		_start_confirmation.visible = confirming
		_start_message.text = start_message
		_continue.visible = is_checklist_page() and not confirming and assist.can_acknowledge()
		_continue.disabled = confirming or not assist.can_acknowledge()
		match assist.current().get("action", ""):
			"inject_fault": _continue.text = "Start drill [N]"
			"clear_fault": _continue.text = "Clear fault [N]"
			_: _continue.text = "Continue [N]"
		_find.disabled = not controls.has(target)
		_find.visible = aids and is_checklist_page() and not confirming and not _find.disabled
		_fast_forward.visible = aids and is_checklist_page() and not confirming and (assist.fast_forwarding or assist.can_fast_forward())
		_fast_forward.text = "Cancel " + speed if assist.fast_forwarding else speed + " until next step"
		_help_button.visible = not confirming and has_help and (not automatic_help or not detail.is_empty())
		_help_button.text = "Less" if requested else "Hint"
		_help_text.text = help
		_help_text.visible = not help.is_empty()
		_help_text.add_theme_color_override("font_color", Color(1.0, 0.78, 0.44) if tip.get("rejected") else ACCENT)
		_locate.visible = not help.is_empty() and tip.get("target", "") != target and controls.has(tip.get("target", ""))
		_current_card.visible = not _compact or (_reader_id.is_empty() and not confirming)
		_reader_box.visible = not _reader_id.is_empty() and not confirming
		_reader.text = _read_text(_reader_id)
		_refresh_clips(playing)
		_audio_status.text = audio_status_text()
		_preview_button.disabled = not archive_toggle.is_valid() or not bool(Bus.get_value("audio.archive.available", false))
		_preview_button.text = "Stop archive sample" if bool(Bus.get_value("audio.archive.preview", false)) else "Listen to mission recording (3:57)"
		var signature := str(nearby)
		if signature != _last_rows:
			_last_rows = signature
			for child in _rows.get_children():
				_rows.remove_child(child)
				child.queue_free()
			for row in nearby:
				var tag := "DONE" if row["state"] == "completed" else "NEXT"
				var line := _label(_rows, "Step%d" % int(row["number"]), 16, MUTED)
				line.text = "%s  %d. %s" % [tag, int(row["number"]), str(row["text"])]
	if _xr_text != null:
		if not is_checklist_page() and flight:
			_xr_report()
			return
		var clip_info := playing
		if bool(Bus.get_value("present.menu.visible", false)) and Bus.get_value("present.menu.page") == "audio" and is_instance_valid(action_audio) \
				and not action_audio.action_clips.is_empty():
			var index: int = action_audio.action_index
			var selected: String = action_audio.action_clips[index].title
			if selected != action_audio.action_title:
				clip_info += ("" if playing.is_empty() else "\n") + "Clip %d · %s" % [index + 1, selected]
		if confirming:
			_xr_text.font_size = 42
			_xr_text.text = "NEW FLIGHT\n\n" + start_message + "\n\nWrist START FLT confirms.\nCANCEL keeps the current flight."
		elif not start_phase.is_empty():
			_xr_text.font_size = 42
			_xr_text.text = title + "\n\n" + warning + "\n\nWrist START FLT offers a fresh start " + destination + "."
		elif not _reader_id.is_empty():
			_xr_text.font_size = 54
			_xr_text.text = "CONTROL READER\n\n" + _read_text(_reader_id)
			if clip_info.is_empty():
				_xr_text.text += "\n\nWrist CHECKLIST hides this reading aid"
		else:
			_xr_text.font_size = 42
			_xr_text.text = title + "\n" + summary + "\n\n" + action
			if not state.is_empty():
				_xr_text.text += "\n\n" + state
			if not help.is_empty():
				_xr_text.text += "\n\n" + help
			if aids and assist.fast_forwarding:
				_xr_text.text += "\n%s until next step · CANCEL" % speed
			elif aids and assist.can_fast_forward():
				_xr_text.text += "\nWrist %s WAIT until next step" % speed
			elif assist.can_acknowledge():
				_xr_text.text += "\n\nWrist CONTINUE when ready"
			elif clip_info.is_empty() and help.is_empty():
				_xr_text.text += "\n\nFollow the current step in the cockpit"
			if clip_info.is_empty() and help.is_empty():
				_xr_text.text += "\nWrist READ enlarges a control's text"
			if bool(Bus.get_value("audio.archive.preview", false)):
				_xr_text.text += "\nArchive sample playing · ARCHIVE stops"
		if not clip_info.is_empty():
			_xr_text.text += "\n" + clip_info
