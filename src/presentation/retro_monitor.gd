## Persistent manual/automatic retrofire status. Kept outside the scrolling
## checklist so switching views or inspecting a switch cannot cover it.
extends RefCounted

const READINESS := preload("res://src/mission/retro_readiness.gd")
const AMBER := Color("ffcb76")
const MINT := Color("77dfbc")
const INK := Color("e9f2fa")
const MUTED := Color("a1b9c9")

var state: READINESS
var panel: PanelContainer
var heading: Label
var detail: Label
var checks: Button
var xr: Label3D
var _lights: Array[Label] = []
var _style: StyleBoxFlat


func build_desktop(guide: Node, layer: CanvasLayer) -> void:
	panel = PanelContainer.new()
	panel.name = "RetroMonitor"
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style = guide._style(Color("0a1219f5"))
	_style.border_width_left = 4
	panel.add_theme_stylebox_override("panel", _style)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(line)
	heading = guide._label(line, "Status", 17)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	checks = guide._button(line, "CheckRetro", "Checks", guide.show_view.bind("retrofire"))
	checks.custom_minimum_size = Vector2(72, 30)
	checks.size_flags_horizontal = Control.SIZE_SHRINK_END
	checks.add_theme_font_size_override("font_size", 14)
	checks.add_theme_color_override("font_color", INK)
	detail = guide._label(box, "Reason", 15)
	var motors := HBoxContainer.new()
	motors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	motors.add_theme_constant_override("separation", 6)
	box.add_child(motors)
	var legend: Label = guide._label(motors, "Legend", 12, MUTED)
	legend.autowrap_mode = TextServer.AUTOWRAP_OFF
	legend.text = "SQUIBS"
	legend.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for i in range(1, 5):
		var lamp: Label = guide._label(motors, "Squib%d" % i, 12)
		lamp.autowrap_mode = TextServer.AUTOWRAP_OFF
		lamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lamp.text = "%d  SAFE" % i
		_lights.append(lamp)


func build_xr(camera: Node3D) -> void:
	xr = Label3D.new()
	xr.name = "RetroMonitor"
	xr.visible = false
	xr.font_size = 36
	xr.pixel_size = 0.0006
	xr.outline_size = 10
	xr.position = Vector3(0, 0.31, -0.88)
	xr.no_depth_test = true
	xr.render_priority = 103
	camera.add_child(xr)


func update(guide: Node, aids: bool) -> void:
	var show_monitor := aids and READINESS.relevant(guide.assist)
	state = READINESS.new(guide.controls) if show_monitor or guide._view == "retrofire" else null
	show_monitor = show_monitor and state != null and not state.squibs.is_empty()
	if xr:
		xr.visible = show_monitor
	if panel:
		panel.visible = show_monitor
	if not show_monitor:
		return
	var colour := MINT if state.ready else AMBER
	if xr:
		xr.text = state.title + "\n" + state.reason
		xr.modulate = colour
		return
	if not panel:
		return
	var room: float = guide.get_viewport().get_visible_rect().size.x - 28
	if guide.is_shown():
		room -= guide._panel.size.x + 14
	panel.visible = room >= 290
	panel.position = Vector2(14, 152 if guide.telemetry_visible else 14)
	panel.size = Vector2(clampf(room, 290, 360), 0)
	_style.border_color = colour
	heading.text = state.title
	heading.add_theme_color_override("font_color", colour)
	detail.text = state.reason
	for i in _lights.size():
		var armed := state.squibs[i]
		_lights[i].text = "%d  %s" % [i + 1, "ARM" if armed else "SAFE"]
		_lights[i].add_theme_color_override("font_color", MINT if armed else AMBER)
