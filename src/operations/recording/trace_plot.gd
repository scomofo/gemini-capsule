## All traces share elapsed time. Each channel uses the same vertical scale
## across the two attempts. Keep both extrema in a pixel so peaks survive zoom.
extends Control

const KIT := preload("res://src/operations/kit.gd")
const TAPE := preload("res://src/operations/recording/flight_tape.gd")
const SERIES := ["Altitude", "Velocity", "Load", "OAMS + RCS"]
const SCALE := [0.001, 0.001, 1.0, 1.0]
const UNIT := ["km", "km/s", "g", "kg"]
const PALETTE := [KIT.MINT, KIT.BLUE, KIT.AMBER, Color("c9b6fe")]
const LEFT := 156.0
const RIGHT := 12.0
const HEIGHT := 58.0
const TOP := 8.0

signal seek(seconds: float)

var primary := {}
var secondary := {}
var window := 0.0
var cursor := 0.0
var _begin := 0.0
var _span := 1.0
var _sig := []
var _lines := []


func _ready() -> void:
	custom_minimum_size = Vector2(320, TOP + HEIGHT * 4.0 + 27.0)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func update_view(record: Dictionary, comparison: Dictionary, time: float, zoom: float) -> void:
	primary = record
	secondary = comparison
	cursor = time
	window = zoom
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if primary.is_empty():
		return
	if (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed) \
			or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var relative := clampf((event.position.x - LEFT) / maxf(1, size.x - LEFT - RIGHT), 0.0, 1.0)
		seek.emit(minf(primary.duration, _begin + relative * _span))
		accept_event()


func _text(pos: Vector2, text: String, colour: Color, font_size := 14) -> void:
	draw_string(get_theme_default_font(), pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)


func _draw() -> void:
	if primary.is_empty() or size.x <= LEFT + RIGHT:
		return
	var width := size.x - LEFT - RIGHT
	_span = maxf(1.0, primary.duration)
	_begin = 0
	if window > 0 and _span > window:
		_begin = clampf(cursor - window * 0.5, 0.0, _span - window)
		_span = window
	var key := [primary.id, secondary.get("id"), _begin, _span, width, primary.samples.size()]
	if _sig != key:
		_rebuild(width)
		_sig = key
	draw_rect(Rect2(Vector2.ZERO, size), Color("0a141d"))
	var base: Array = primary.samples[maxi(0, TAPE.before(primary.samples, cursor))]
	var compare: Array = []
	if not secondary.is_empty() and cursor <= secondary.duration:
		compare = secondary.samples[maxi(0, TAPE.before(secondary.samples, cursor))]
	for i in 4:
		var y := TOP + i * HEIGHT
		var metric := TAPE.ALTITUDE + i
		var colour: Color = PALETTE[i]
		var title := "%s · %s" % [SERIES[i], UNIT[i]]
		_text(Vector2(10, y + 14), title, KIT.DIM, 13)
		var value: float = base[metric] * SCALE[i]
		_text(Vector2(10, y + 35), "%.3f" % value, colour, 18)
		if not compare.is_empty():
			_text(Vector2(10, y + 51), "Δ %+.3f" % (value - compare[metric] * SCALE[i]), KIT.DIM, 12)
		draw_rect(Rect2(LEFT, y, width, HEIGHT - 4), Color("142530"))
		for k in range(1, 4):
			var x := LEFT + k * width / 4
			draw_line(Vector2(x, y), Vector2(x, y + HEIGHT - 4), Color("254050"))
		for j in _lines[i].size():
			var points: PackedVector2Array = _lines[i][j]
			var ink := colour if j == 0 else Color("96a6b5")
			if points.size() > 1:
				draw_polyline(points, ink, 1.8 if j == 0 else 1.3, true)
			elif points.size() == 1:
				draw_circle(points[0], 2.0, ink)
	var bottom := TOP + HEIGHT * 4.0
	for id in primary.issues:
		var at: float = primary.events[id - primary.omitted].time
		if at >= _begin and at <= _begin + _span:
			var px := LEFT + width * (at - _begin) / _span
			draw_line(Vector2(px, TOP), Vector2(px, bottom), Color("ff8069a0"))
			draw_circle(Vector2(px, TOP), 3.0, Color("ff8069"))
	var cx := LEFT + width * (cursor - _begin) / _span
	draw_line(Vector2(cx, TOP), Vector2(cx, bottom), KIT.TEXT, 1.5)
	_text(Vector2(10, bottom + 17), "Elapsed time", KIT.DIM, 12)
	_text(Vector2(LEFT, bottom + 17), TAPE.timestamp(_begin), KIT.DIM, 12)
	_text(Vector2(LEFT + width - 81, bottom + 17), TAPE.timestamp(_begin + _span), KIT.DIM, 12)


func _rebuild(width: float) -> void:
	_lines.clear()
	var series := [primary.samples]
	if not secondary.is_empty():
		series.append(secondary.samples)
	for i in 4:
		var metric := TAPE.ALTITUDE + i
		var low := INF
		var high := -INF
		var envelope := []
		for samples in series:
			var points := PackedVector2Array()
			var begin := maxi(0, TAPE.before(samples, _begin))
			var end := mini(samples.size(), TAPE.before(samples, _begin + _span) + 1)
			var px := -1
			var minimum := INF
			var maximum := -INF
			for n in range(begin, end):
				var sample: Array = samples[n]
				if sample[TAPE.TIME] < _begin and n == samples.size() - 1:
					continue
				var bin := maxi(0, int(width * (sample[TAPE.TIME] - _begin) / _span))
				var value: float = sample[metric]
				if bin != px:
					if px >= 0:
						points.append(Vector2(px, minimum))
						if maximum > minimum:
							points.append(Vector2(px, maximum))
					px = bin
					minimum = value
					maximum = value
				minimum = minf(minimum, value)
				maximum = maxf(maximum, value)
				low = minf(low, value)
				high = maxf(high, value)
			if px >= 0:
				points.append(Vector2(px, minimum))
				if maximum > minimum:
					points.append(Vector2(px, maximum))
			envelope.append(points)
		var bottom := TOP + (i + 1) * HEIGHT - 9
		for points in envelope:
			for p in points.size():
				var fraction := inverse_lerp(low, high, points[p].y) if high - low > 1e-6 else 0.5
				points[p] = Vector2(LEFT + points[p].x, bottom - clampf(fraction, 0, 1) * (HEIGHT - 14.0))
		_lines.append(envelope)
