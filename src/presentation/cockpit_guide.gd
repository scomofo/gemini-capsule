## Crew-facing checklist and control reader. Presentation only: finding or
## reading a control never actuates it, advances simulation time or changes XR FOV.
extends Node

## The mission owner handles this explicit new-flight request. Merely choosing
## or reading a checklist never changes the running spacecraft.
signal start_flight_requested(phase: String, checklist_path: String)

const INK := Color(0.92, 0.95, 0.98)
const MUTED := Color(0.64, 0.72, 0.80)
const ACCENT := Color(0.48, 0.87, 0.73)

var assist: Node
var controls: Dictionary = {}
var rig: Node3D
var camera: Camera3D
var xr_mode := false
var catalog: Array = []
var selected_index := -1
var archive_toggle: Callable

var _layer: CanvasLayer
var _panel: PanelContainer
var _reopen: Button
var _resize_handle: Control
var _selector: OptionButton
var _title: Label
var _progress: Label
var _progress_bar: ProgressBar
var _mode: Label
var _scroll: ScrollContainer
var _shown_step := ""
var _action: Label
var _state: Label
var _warning: Label
var _start_flight: Button
var _start_confirmation: VBoxContainer
var _start_message: Label
var _confirm_start: Button
var _cancel_start: Button
var _pending_start_phase := ""
var _continue: Button
var _find: Button
var _next: Button
var _resume: Button
var _current_card: PanelContainer
var _rows: VBoxContainer
var _reader: Label
var _reader_box: VBoxContainer
var _audio_status: Label
var _preview_button: Button
var _xr_card: Node3D
var _xr_text: Label3D
var _shown := true
var _capture_visible := true
## Authentic mode suppresses automatic helpers, but an explicit request may
## open this checklist without changing comfort preferences or flight state.
var _authentic_open := false
var _reader_id := ""
var _width := 386.0
var _resizing := false
var _elapsed := 0.0
var _last_rows := ""
var _bookmarks: Dictionary = {}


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
	if is_instance_valid(_xr_card):
		_xr_card.queue_free()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= 0.1:
		_elapsed = 0.0
		refresh()


func _authentic_changed(_value: Variant) -> void:
	_authentic_open = false
	_sync_visibility()


func is_shown() -> bool:
	return _shown and _capture_visible and (_authentic_open or not bool(Bus.get_value("present.comfort.authentic", false)))


func toggle() -> void:
	if not _capture_visible:
		return
	# Toggle the visible result, not a flag that authentic mode may suppress.
	_shown = not is_shown()
	_authentic_open = _shown and bool(Bus.get_value("present.comfort.authentic", false))
	if not _shown:
		_pending_start_phase = ""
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
			if not is_shown():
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
	_sync_visibility()


func select_index(index: int) -> void:
	if catalog.is_empty() or assist == null:
		return
	if selected_index >= 0:
		_bookmarks[assist.path] = assist.bookmark()
	selected_index = posmod(index, catalog.size())
	_reader_id = ""
	_pending_start_phase = ""
	var path := str(catalog[selected_index].get("path", ""))
	assist.load(path)
	if _bookmarks.has(path):
		assist.restore_bookmark(_bookmarks[path])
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
	_reader_id = ""
	_pending_start_phase = ""
	_bookmarks.erase(assist.path)
	assist.load(assist.path)
	refresh()


## A restored flight invalidates reading positions from every checklist.
func reset_progress() -> void:
	_bookmarks.clear()
	restart()


func resume_flight() -> void:
	if SimClock.controls_locked():
		SimClock.rate = 1.0
	if SimClock.paused:
		SimClock.paused = false
	refresh()


func toggle_archive_audio() -> void:
	if archive_toggle.is_valid():
		archive_toggle.call()
	refresh()


func audio_status_text() -> String:
	if bool(Bus.get_value("audio.archive.preview", false)):
		return "Playing archive sample: GET 097:00:09 (3:57). Independent of this flight."
	if not bool(Bus.get_value("audio.archive.available", false)):
		return "Recording missing. Update the simulator to install the bundled mission audio."
	if SimClock.rate != 1.0:
		return "Mission radio waits for 1x speed. You can listen to the archive sample at any time."
	if not bool(Bus.get_value("comms.pass.in_window", false)):
		return "No recording at this mission time. Listen to the available archive sample below."
	if not bool(Bus.get_value("comms.cue.asset_ready", false)):
		return "This pass has a transcript but no recording installed. One archive sample is available below."
	if not bool(Bus.get_value("comms.cue.active", false)):
		return "Mission recording ready. Power the UHF radio to receive it."
	return "Mission recording paused." if SimClock.paused else "Playing mission recording at the current mission time."


func acknowledge() -> void:
	if _pending_start_phase.is_empty() and assist != null and assist.can_acknowledge():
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


func read_control(id: String) -> void:
	if not _capture_visible or (bool(Bus.get_value("present.comfort.authentic", false)) and not _authentic_open) \
			or not controls.has(id) or not is_instance_valid(controls[id]):
		return
	_reader_id = id
	_shown = true
	_release_mouse_look()
	if not xr_mode and rig != null and rig.has_method("focus_control") and controls[id] is ControlBase:
		rig.focus_control(controls[id])
	refresh()


func _return_to_step() -> void:
	_reader_id = ""
	refresh()


func _sync_visibility() -> void:
	var shown := is_shown()
	if _panel != null:
		_panel.visible = shown
		_reopen.visible = _capture_visible and not shown
		_resize_handle.visible = shown
	if is_instance_valid(_xr_card):
		_xr_card.visible = shown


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
	var caption := _label(header, "Caption", 14, ACCENT)
	caption.text = "FLIGHT CHECKLIST"
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var restart_button := _button(header, "Restart", "Restart", restart)
	restart_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	restart_button.tooltip_text = "Restart this checklist; keep the current flight."
	_button(header, "Collapse", "Hide [C]", toggle).size_flags_horizontal = Control.SIZE_SHRINK_END
	_selector = OptionButton.new()
	_selector.name = "ProcedureSelector"
	_selector.focus_mode = Control.FOCUS_NONE
	_selector.mouse_force_pass_scroll_events = false
	_selector.custom_minimum_size.y = 38
	_selector.fit_to_longest_item = false
	for item in catalog:
		_selector.add_item(str(item.get("title", "Checklist")))
	_selector.item_selected.connect(select_index)
	_selector.get_popup().popup_hide.connect(func(): _selector.release_focus())
	body.add_child(_selector)
	_progress = _label(body, "Progress", 15, MUTED)
	_progress_bar = ProgressBar.new()
	_progress_bar.name = "ChecklistProgress"
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size.y = 5
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.15, 0.22, 0.24)
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	_progress_bar.add_theme_stylebox_override("background", track)
	_progress_bar.add_theme_stylebox_override("fill", fill)
	body.add_child(_progress_bar)
	_mode = _label(body, "StepMode", 14, Color(1.0, 0.78, 0.44))
	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.name = "ContentScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	scroll.mouse_force_pass_scroll_events = false
	body.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 11)
	scroll.add_child(content)
	_title = _label(content, "Title", 21)
	# The selector already names the guide. Reserve the reading area for the
	# instruction rather than repeating a long title on small windows.
	_title.visible = false
	_warning = _label(content, "StartingConditions", 17, Color(1.0, 0.78, 0.44))
	_start_flight = _button(content, "StartFlight", "Start on launch pad", request_flight_start)
	_start_confirmation = VBoxContainer.new()
	_start_confirmation.name = "NewFlightConfirmation"
	content.add_child(_start_confirmation)
	_start_message = _label(_start_confirmation, "Message", 18, Color(1.0, 0.78, 0.44))
	_confirm_start = _button(_start_confirmation, "ConfirmStart", "Start new flight", confirm_flight_start)
	_cancel_start = _button(_start_confirmation, "CancelStart", "Keep current flight", cancel_flight_start)
	var current_card := PanelContainer.new()
	_current_card = current_card
	current_card.add_theme_stylebox_override("panel", _style(Color(0.075, 0.12, 0.15), Color(0.26, 0.56, 0.49)))
	current_card.name = "CurrentStepCard"
	content.add_child(current_card)
	var current_box := VBoxContainer.new()
	current_box.add_theme_constant_override("separation", 9)
	current_card.add_child(current_box)
	_label(current_box, "CurrentCaption", 13, ACCENT).text = "CURRENT STEP"
	_action = _label(current_box, "CurrentAction", 22)
	_state = _label(current_box, "ControlState", 18, Color(0.81, 0.88, 0.95))
	_reader_box = VBoxContainer.new()
	_reader_box.name = "ControlReader"
	content.add_child(_reader_box)
	_reader = _label(_reader_box, "Reading", 22)
	_button(_reader_box, "BackToStep", "Return to current step", _return_to_step)
	content.move_child(_reader_box, current_card.get_index())
	_label(content, "AudioCaption", 13, ACCENT).text = "MISSION AUDIO"
	_audio_status = _label(content, "AudioStatus", 15, MUTED)
	_preview_button = _button(content, "ArchivePreview", "Listen to mission recording", toggle_archive_audio)
	_rows = VBoxContainer.new()
	_rows.name = "NearbySteps"
	_rows.add_theme_constant_override("separation", 10)
	content.add_child(_rows)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	body.add_child(actions)
	_continue = _button(actions, "Continue", "Continue [N]", acknowledge)
	_find = _button(actions, "FindControl", "Find control", inspect_current)
	_resume = _button(actions, "ResumeFlight", "Resume flight", resume_flight)
	_next = _button(body, "NextChecklist", "Next checklist", next_checklist)
	_label(body, "Hint", 13, MUTED).text = "Left-click / wheel operates the control\nEsc returns your view · Drag left edge to resize"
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


func _layout_desktop() -> void:
	# A new flight can detach this guide while a minimum-size notification is
	# already deferred. It no longer has a viewport at that point.
	if not is_inside_tree() or _panel == null or _resize_handle == null or _reopen == null:
		return
	var screen := get_viewport().get_visible_rect().size
	_width = clampf(_width, minf(320.0, screen.x - 28.0), minf(560.0, screen.x - 28.0))
	_panel.position = Vector2(screen.x - _width - 14.0, 14.0)
	_panel.size = Vector2(_width, maxf(200.0, screen.y - 28.0))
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
	return text


## Reading aid only: use the procedure owner's status, including blocked steps.
func step_mode() -> String:
	match str(assist.status()):
		"complete": return "CHECKLIST COMPLETE"
		"note": return "READ & CONTINUE"
		"action": return "CONTROLS LOCKED" if SimClock.controls_locked() else "SET & VERIFY"
		"waiting": return "MONITOR / VERIFY · PAUSED" if SimClock.paused else "MONITOR / VERIFY"
		"blocked": return "CHECK STARTING CONDITIONS"
		"disabled": return "GUIDANCE DISABLED"
	return "CHOOSE A CHECKLIST"


func refresh() -> void:
	_sync_visibility()
	if assist == null or not assist.has_method("progress"):
		return
	var progress: Dictionary = assist.progress()
	var done := bool(progress.get("done", false))
	var title := str(catalog[selected_index].get("title", "")) if selected_index >= 0 else str(assist.title())
	var summary := "%d of %d complete" % [int(progress.get("completed", 0)), int(progress.get("total", 0))]
	summary += " · PAUSED" if SimClock.paused else " · " + str(SimClock.rate) + "×"
	var mode := step_mode()
	var action := "Checklist complete" if done else str(assist.step_text())
	if action.is_empty():
		action = "Choose a checklist to begin."
	var target := str(Bus.get_value("present.checklist.next_control", ""))
	var state := "Current: " + _control_state(target) if controls.has(target) else ""
	var warning := str(progress.get("warning", ""))
	var start_phase := offered_start_phase()
	if _pending_start_phase != start_phase:
		_pending_start_phase = ""
	var confirming := not _pending_start_phase.is_empty()
	var destination := "the launch pad" if start_phase == "prelaunch" else "orbit"
	var start_message := "Start a new flight on the launch pad?" if start_phase == "prelaunch" else "Start a new flight in orbit?"
	start_message += " Unsaved flight progress will be replaced. F5 saves the current flight first."
	var rows: Array = assist.get_rows()
	var current_index := int(progress.get("completed", 0))
	var step_key: String = str(assist.path) + ":" + str(current_index)
	if step_key != _shown_step:
		_reader_id = ""
		if _scroll:
			_scroll.scroll_vertical = 0
		_shown_step = step_key
	var nearby: Array = []
	for row in rows:
		if int(row["index"]) >= maxi(0, current_index - 1) and int(row["index"]) <= current_index + 2:
			nearby.append(row)
	if _panel != null:
		# A fresh instruction should not inherit a scroll position from mission
		# audio or the previous step. Live readout refreshes leave reading alone.
		_title.text = title
		_progress.text = summary
		_progress_bar.max_value = maxi(1, int(progress.get("total", 0)))
		_progress_bar.value = int(progress.get("completed", 0))
		_mode.text = mode
		_action.text = action
		_state.text = state
		_state.visible = not state.is_empty()
		_warning.text = warning
		_warning.visible = not warning.is_empty() and warning != action
		_start_flight.visible = not start_phase.is_empty() and not confirming
		_start_flight.text = "Start on launch pad" if start_phase == "prelaunch" else "Start a new orbit flight"
		_start_confirmation.visible = confirming
		_start_message.text = start_message
		_continue.visible = not confirming and assist.can_acknowledge()
		_continue.disabled = confirming or not assist.can_acknowledge()
		_find.disabled = not controls.has(target)
		_find.visible = not done and not confirming
		var observation := str(assist.current().get("target", ""))
		var paused_check: bool = SimClock.paused and assist.status() in ["action", "waiting"] and not observation.begins_with("present.") and not observation.begins_with("player.")
		_resume.visible = not confirming and not done and (mode == "CONTROLS LOCKED" or paused_check)
		_resume.text = "Resume at 1×" if SimClock.controls_locked() else "Resume flight"
		_next.visible = done and catalog.size() > 1
		_next.text = "Next: " + str(catalog[posmod(selected_index + 1, catalog.size())].get("title", "checklist")) if catalog.size() > 1 else "Next checklist"
		_next.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_reader_box.visible = not _reader_id.is_empty()
		_current_card.visible = _reader_id.is_empty() and not confirming
		_reader.text = ("NEXT ACTION\n" + action + "\n\n" if _reader_id == target and not target.is_empty() else "") + _read_text(_reader_id)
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
				var tag: String = {"completed": "DONE", "current": "NOW", "upcoming": "NEXT"}.get(row["state"], "NEXT")
				var line := _label(_rows, "Step%d" % int(row["number"]), 16, ACCENT if tag == "NOW" else MUTED)
				line.text = "%s  %d. %s" % [tag, int(row["number"]), str(row["text"])]
	if _xr_text != null:
		if confirming:
			_xr_text.font_size = 42
			_xr_text.text = "NEW FLIGHT\n\n" + start_message + "\n\nWrist START FLT confirms.\nCANCEL keeps the current flight."
		elif not start_phase.is_empty():
			_xr_text.font_size = 42
			_xr_text.text = title + "\n\n" + warning + "\n\nWrist START FLT offers a fresh start at " + destination + "."
		elif not _reader_id.is_empty():
			_xr_text.font_size = 54
			_xr_text.text = "CONTROL READER\n\n" + (action + "\n\n" if _reader_id == target and not target.is_empty() else "") + _read_text(_reader_id) + "\n\nWrist CHECKLIST hides this reading aid"
		else:
			_xr_text.font_size = 42
			_xr_text.text = title + "\n" + summary + "\n\n" + mode + "\n" + action
			if not state.is_empty():
				_xr_text.text += "\n\n" + state
			_xr_text.text += "\n\n" + ("Wrist CONTINUE when ready" if assist.can_acknowledge() else "Follow the current step in the cockpit")
			_xr_text.text += "\nWrist READ enlarges a control's text"
			if done:
				_xr_text.text += "\nWrist NEXT GUIDE chooses another checklist"
			elif SimClock.paused and assist.status() == "waiting":
				_xr_text.text += "\nWrist PAUSE resumes the waiting flight"
			if bool(Bus.get_value("audio.archive.preview", false)):
				_xr_text.text += "\nArchive sample playing · ARCHIVE stops"
