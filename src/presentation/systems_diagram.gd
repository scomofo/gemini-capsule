## A read-only schematic shared with the wrist guide. Selecting a component
## locates its cockpit control. No diagram operation actuates the control.
extends Control

signal locate(id: String)

const GREEN := Color("77dfbc")
const GREY := Color("9db1bf")
const INK := Color("e9f2fa")
const PROP := preload("res://src/systems/oams_propellant.gd")
const ECS := preload("res://src/systems/environmental_control.gd")
var system_index := 0:
	set(value):
		system_index = clampi(value, 0, 2)
		if selection >= 0:
			selection = 0
		queue_redraw()
## A wrist selection replaces the desktop pointer, using the same paths.
var selection := -1
var _regions: Dictionary = {}
var _elapsed := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(260, 245)
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_STOP
	mouse_exited.connect(func(): mouse_default_cursor_shape = CURSOR_ARROW)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_elapsed += delta
	if _elapsed >= 0.15:
		_elapsed = 0
		queue_redraw()


static func _amps(family: String, count: int) -> float:
	var total := 0.0
	for i in range(1, count + 1):
		total += float(Bus.get_value("elec.source.%s_%d.amps" % [family, i], 0.0))
	return total


## Each row forms a stage. Each item has a legend, reading, live-path
## indicator and related panel location. Single boxes span all branches.
static func rows(index: int) -> Array:
	if index == 0:
		var main := _amps("main_batt", 4)
		var adapter := _amps("adapter_batt", 6)
		var ext := float(Bus.get_value("elec.external.amps", 0.0))
		var ace := bool(Bus.get_value("elec.load.ace.powered", false))
		var radio := bool(Bus.get_value("elec.load.uhf_1.powered", false) or Bus.get_value("elec.load.uhf_2.powered", false))
		return [
			[["Main cells", "%.1f A" % main, main > 0, "MainBatt1"], ["Adapter", "%.1f A" % adapter, adapter > 0, "Stack1A"], ["Ground", "%.1f A" % ext, ext > 0, ""]],
			[["Main bus", "%.1f V   ·   %.1f A" % [Bus.get_value("elec.bus.main.volts", 0.0), Bus.get_value("elec.bus.main.amps", 0.0)], Bus.get_value("elec.bus.main.powered", false), ""]],
			[["ACME INV", "Powered" if ace else "Off", ace, "CbAce"], ["UHF", "Powered" if radio else "Off", radio, "UhfSel"]]]
	if index == 1:
		var open := bool(Bus.get_value("ecs.o2.high_rate_open", false))
		var loop := bool(Bus.get_value("ecs.suit.recirculation_open", false))
		var fan := bool(Bus.get_value("elec.load.suit_fan.powered", false) or Bus.get_value("elec.load.suit_fan_2.powered", false))
		var power := ECS.command_powered()
		return [
			[["O₂ command", "Powered" if power else "Off", power, "O2HiRate"], ["Suit fan", "Powered" if fan else "Off", fan, "SuitFanSel"]],
			[["HI RATE valve", "Open" if open else "Closed", open, "O2Recock"], ["Recirculation", "Open" if loop else "Closed", loop, "SuitFanSel"]],
			[["O₂ demand", "%.2f g/s" % (float(Bus.get_value("ecs.o2.high_rate_demand_kg_s", 0.0)) * 1000.0), open, ""], ["Suit loop", "Fan on" if fan and loop else "No fan flow", fan and loop, "SuitFanSel"]]]
	var result := [[], [], []]
	for i in 3:
		var key: String = ["oams", "rcs_a", "rcs_b"][i]
		var label: String = ["OAMS", "RCS A", "RCS B"][i]
		var target: String = ["OamsProp", "RcsRingA", "RcsRingB"][i]
		var qty := float(Bus.get_value("prop." + key + ".qty_kg", 0.0))
		var connected := bool(Bus.get_value("prop." + key + ".available", false))
		var valve := PROP.on() if i == 0 else int(Bus.get_value("ctl.prop." + key, 0)) == 1
		result[0].append([label, "%.1f kg" % qty, qty > 0, target])
		result[1].append(["Supply", "Linked" if connected else "Isolated", connected, "RcsActivate" if i else ""])
		result[2].append(["Propellant", "On" if valve else "Off", valve and connected and qty > 0, target])
	return result


func selected_control(advance := false) -> String:
	var ids: Array[String] = []
	for row in rows(system_index):
		for item in row:
			if item[3] != "":
				ids.append(item[3])
	if ids.is_empty():
		return ""
	if advance:
		selection = (selection + 1) % ids.size()
		queue_redraw()
	return ids[selection] if selection >= 0 else ""


func _draw() -> void:
	_regions.clear()
	var data := rows(system_index)
	var previous: Array = []
	var component := 0
	var font := get_theme_default_font()
	for row_index in data.size():
		var row: Array = data[row_index]
		var current := []
		var width := size.x / row.size()
		for i in row.size():
			var item: Array = row[i]
			var rect := Rect2(i * width + 3, row_index * 78 + 3, width - 6, 54)
			current.append([rect, item[2]])
			var colour := GREEN if item[2] else GREY
			for j in previous.size():
				if previous.size() == row.size() and i != j:
					continue
				var top: Rect2 = previous[j][0]
				var start := Vector2(top.get_center().x, top.end.y)
				var end := Vector2(rect.get_center().x, rect.position.y)
				var mid := (start.y + end.y) * 0.5
				draw_polyline(PackedVector2Array([start, Vector2(start.x, mid), Vector2(end.x, mid), end]), GREEN if item[2] and previous[j][1] else Color("475764"), 2.0)
			draw_rect(rect, Color("142f31") if item[2] else Color("17212b"))
			draw_rect(rect, colour, false, 1.0)
			for k in 2:
				draw_string(font, rect.position + Vector2(0, 21 + k * 21), item[k], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 13, colour if k else INK)
			if item[3] != "":
				_regions[rect] = item[3]
				draw_circle(rect.position + Vector2(5, 5), 2.2, INK)
				if component == selection:
					draw_rect(rect, Color("ffcd77"), false, 2.5)
				component += 1
		previous = current
	var legend := "● Locate control    ·    Green = active" if selection < 0 else "SYSTEMS · Inspect    PREV / NEXT · System"
	draw_string(font, Vector2(0, 236), legend, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, GREY)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton or event is InputEventMouseMotion):
		return
	mouse_default_cursor_shape = CURSOR_ARROW
	for rect: Rect2 in _regions:
		if rect.has_point(event.position):
			mouse_default_cursor_shape = CURSOR_POINTING_HAND
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				accept_event()
				locate.emit(_regions[rect])
			break
