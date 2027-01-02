## Equirectangular chart. LL coordinates are longitude, latitude in degrees.
## The viewport's parent clips offscreen geometry. Only the crossing edge
## of a track is mirrored across the map seam, never a line through Earth.
extends Control

signal inspected(coord: Vector2)
signal panned

const NAV := preload("res://src/operations/navigation/forecast.gd")
const INK := Color("e6f2fc")
const MINT := Color("77dfbc")
const BLUE := Color("82c9fc")
const VIOLET := Color("e4b5ff")
const AMBER := Color("ffcb76")
const SHADOW := Color("07151fec")
const TEXTURE_PATH := "res://assets/textures/world/earth_june.jpg"

var centres := Vector2.ZERO
var factor := 1.0
var sites: Array = []
var target := Vector2.ZERO
var vessel := Vector2.ZERO
var active := ""
var selected := ""
var angular := 0.0
var route: Dictionary = {}
var history := PackedVector2Array()
var observed := PackedVector2Array()
var show_history := false
var show_sites := true
var show_return := true
var show_night := true
var pin := Vector2.INF
var _material := ShaderMaterial.new()
var _dragging := false
var _down := Vector2.ZERO
var _start := Vector2.ZERO
var _labels: Array[Rect2] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	_material.shader = preload("res://src/operations/navigation/terminator.gdshader")
	# Lazy texture use supports headless CI and checkouts with only LFS pointers.
	if DisplayServer.get_name() != "headless" and ResourceLoader.exists(TEXTURE_PATH):
		var earth := TextureRect.new()
		earth.mouse_filter = Control.MOUSE_FILTER_IGNORE
		earth.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		earth.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		earth.texture = load(TEXTURE_PATH)
		earth.material = _material
		earth.show_behind_parent = true
		add_child(earth)
		earth.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sync_projection()


func draw_sun(direction: Vector3) -> void:
	_material.set_shader_parameter("sun_fixed", direction)
	_material.set_shader_parameter("show_night", show_night)
	queue_redraw()


func set_view(point: Vector2, zoom: float) -> void:
	factor = clampf(zoom, 1.0, 8.0)
	var lat := 90.0 - 90.0 / factor
	centres = Vector2(wrapf(point.x, -180.0, 180.0), clampf(point.y, -lat, lat))
	_sync_projection()


func _sync_projection() -> void:
	_material.set_shader_parameter("centre", centres)
	_material.set_shader_parameter("span", Vector2(360.0, 180.0) / factor)
	queue_redraw()


func project(point: Vector2) -> Vector2:
	var x := wrapf(point.x - centres.x, -180, 180) / 360.0
	return (Vector2(0.5, 0.5) + Vector2(x, (centres.y - point.y) / 180.0) * factor) * size


func unproject(pixel: Vector2) -> Vector2:
	var coord := centres + (pixel / size - Vector2(0.5, 0.5)) * Vector2(360.0, -180.0) / factor
	return Vector2(wrapf(coord.x, -180.0, 180.0), clampf(coord.y, -90, 90))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_down = event.position
			_start = centres
		elif _dragging:
			_dragging = false
			if _down.distance_to(event.position) <= 5:
				pin = unproject(event.position)
				inspected.emit(pin)
				queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion and _dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var shift: Vector2 = event.position - _down
		if shift.length() > 5.0:
			panned.emit()
			set_view(_start - shift / size * Vector2(360.0, -180.0) / factor, factor)
		accept_event()


func _grid() -> void:
	var stride := int(30 / factor) if factor < 4 else (10 if factor == 4 else 5)
	var faint := Color(0.75, 0.89, 0.96, 0.13)
	for lon in range(-180, 180, stride):
		var x := project(Vector2(lon, 0)).x
		if x >= 0 and x <= size.x:
			draw_line(Vector2(x, 0), Vector2(x, size.y), faint)
	for lat in range(-90, 91, stride):
		var y := project(Vector2(0, lat)).y
		if y >= 0 and y <= size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color("91bcc574") if lat == 0 else faint)


func _trace(coords: PackedVector2Array, tint: Color, width: float, dash := 0) -> void:
	if coords.size() < 2:
		return
	var span := size.x * factor
	var offset := Vector2(span, 0)
	var a := project(coords[0])
	# Batch the visible segments. Godot clips the edges in the map viewport.
	var segments := PackedVector2Array()
	for i in range(1, coords.size()):
		var b := project(coords[i])
		if dash == 0 or ((i - 1) / dash) % 2 == 0:
			if absf(b.x - a.x) > span / 2.0:
				var shift := offset if b.x < a.x else -offset
				segments.append(a)
				segments.append(b + shift)
				segments.append(a - shift)
				segments.append(b)
			elif maxf(a.x, b.x) >= 0 and minf(a.x, b.x) <= size.x \
					and maxf(a.y, b.y) >= 0 and minf(a.y, b.y) <= size.y:
				segments.append(a)
				segments.append(b)
		a = b
	if not segments.is_empty():
		draw_multiline(segments, tint, width, true)


func _label(point: Vector2, caption: String, colour: Color) -> void:
	var font := get_theme_default_font()
	var w := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var frame := Rect2(Vector2.ZERO, size)
	for shift in [-21.0, 4.0, -40.0, 23.0]:
		for x in [point.x + 9.0, point.x - w - 9.0]:
			var box := Rect2(Vector2(x - 3.0, point.y + shift), Vector2(w + 6, 18))
			if not frame.encloses(box):
				continue
			if _labels.any(func(taken: Rect2): return taken.intersects(box)):
				continue
			_labels.append(box)
			draw_rect(box, SHADOW)
			draw_string(font, box.position + Vector2(3, 13), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, colour)
			return


func _station(site: Dictionary) -> void:
	var centre: Vector3 = site.unit
	var east := Vector3.BACK.cross(centre).normalized()
	var north := centre.cross(east)
	var live: bool = site.id == active
	var chosen: bool = site.id == selected
	var colour := MINT if live else BLUE
	if angular > 0.002:
		var circle := PackedVector2Array()
		for i in 49:
			var a := TAU * i / 48.0
			var dir := centre * cos(angular) + (north * cos(a) + east * sin(a)) * sin(angular)
			circle.append(Vector2(rad_to_deg(atan2(dir.y, dir.x)), rad_to_deg(asin(clampf(dir.z, -1.0, 1.0)))))
		_trace(circle, colour if live or chosen else Color(BLUE, 0.47), 1.6 if live or chosen else 1.0)
	var p := project(Vector2(site.lon_deg, site.lat_deg))
	if not Rect2(Vector2.ZERO, size).has_point(p):
		return
	draw_circle(p, 4.3, SHADOW)
	draw_circle(p, 2.8, colour)
	if factor > 1 or live or chosen:
		_label(p, site.id, colour)


func _mark(coord: Vector2, title: String, colour: Color, radius := 6.0) -> void:
	var p := project(coord)
	if not Rect2(Vector2.ZERO, size).has_point(p):
		return
	draw_circle(p, radius + 2.0, SHADOW)
	draw_circle(p, radius, colour, false, 1.75, true)
	draw_circle(p, 2.0, colour)
	if not title.is_empty():
		_label(p, title, colour)


func _draw() -> void:
	_labels.clear()
	_grid()
	_trace(route.get("second", PackedVector2Array()), Color(MINT, 0.66), 1.3, 4)
	_trace(route.get("first", PackedVector2Array()), MINT, 1.75)
	_trace(observed, INK, 2.0)
	var landing: Dictionary = route.get("landing", {})
	if show_return:
		_trace(landing.get("track", PackedVector2Array()), AMBER, 2.25)
	if show_history and not history.is_empty():
		_trace(history, VIOLET, 1.6, 3)
	if show_sites:
		for site in sites:
			_station(site)
	if show_history and not history.is_empty():
		_mark(history[0], "GT-4 NODE", VIOLET, 4)
	if show_return:
		_mark(target, "REF", INK, 4)
		if landing.has("coord") and not landing.has("landed"):
			_mark(landing.coord, "EST LANDING", AMBER)
		if landing.has("ignition") and project(landing.ignition).distance_to(project(vessel)) > 28:
			_mark(landing.ignition, "FIRE", AMBER, 4)
	if pin.is_finite():
		_mark(pin, "", VIOLET)
	_mark(vessel, "GEMINI", MINT, 7)
	draw_rect(Rect2(Vector2.ZERO, size), Color("345063"), false, 2.0)
