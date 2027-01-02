## Ground track and entry planning. SimClock keeps running. The page does
## not submit commands and its predictions never influence spacecraft truth.
extends VBoxContainer

const NAV := preload("res://src/operations/navigation/forecast.gd")
const CHART := preload("res://src/operations/navigation/ground_track.gd")
const KIT := preload("res://src/operations/kit.gd")
const REPORT := preload("res://src/mission/flight_report.gd")
const MODES := ["Coverage", "Landing planner", "Gemini IV reference"]
const LIFTS := ["Lift up", "Rolling", "Lift down"]

var _rt: SimRuntime
var _chart: CHART
var _frame: Control
var _stats: Array[Label] = []
var _mode_buttons: Array[Button] = []
var _mode := 0
var _link: Label
var _sun: Label
var _fix: Label
var _distance: Label
var _follow: Button
var _sites_button: Button
var _return_button: Button
var _zoom: Label
var _network: VBoxContainer
var _orbit_info: Label
var _station_index := 0
var _station_name: Label
var _station_info: Label
var _reference: VBoxContainer
var _history_buttons: Array[Button] = []
var _history_info: Label
var _history_source: Label
var _planner: VBoxContainer
var _maneuver: VBoxContainer
var _lift_buttons: Array[Button] = []
var _lift := 0
var _sliders: Array[HSlider] = []
var _values: Array[Label] = []
var _estimate: Label
var _landing_info: Label
var _caption: Label
var _target_button: Button
var _worker := Thread.new()
var _version := 0
var _started := -1
var _last_update := -1.0
var _last_get := -INF
var _last_phase := ""
var _warping := false
var _last_sample := -INF
var _last_start_ms := -10000
var _t := 0.0


## For event warp. The forecast is geometric, so loss of UHF power or a radio
## blackout does not move the next geometric horizon crossing.
static func next_events(main: Node) -> Dictionary:
	var state := NAV.capture(main._runtime)
	if not state.orbiting:
		return {}
	return NAV.coast(state, true).events


func setup(main: Node) -> void:
	_rt = main._runtime
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: Container = KIT.row(self)
	for title in ["ALTITUDE", "INERTIAL SPEED", "INCLINATION", "OAMS / RCS"]:
		var stat := VBoxContainer.new()
		row.add_child(stat)
		stat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat.add_theme_constant_override("separation", 1)
		KIT.line(stat, title, 12, KIT.DIM)
		_stats.append(KIT.line(stat, "—", 17))
	_frame = Control.new()
	_frame.clip_contents = true
	_frame.custom_minimum_size.y = 280
	add_child(_frame)
	_frame.resized.connect(_size_chart)
	_chart = CHART.new()
	_frame.add_child(_chart)
	_chart.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chart.panned.connect(func(): _follow.button_pressed = false)
	_chart.inspected.connect(_inspect)
	var initial := NAV.capture(_rt)
	_chart.target = Vector2(initial.target.lon_deg, initial.target.lat_deg)
	_chart.sites = initial.sites
	row = KIT.row(self)
	_fix = KIT.line(row, "", 14, KIT.MINT)
	_fix.size_flags_stretch_ratio = 1.15
	_link = KIT.line(row, "", 14, KIT.BLUE)
	_sun = KIT.line(row, "", 14, KIT.AMBER)
	row = KIT.flow(self)
	KIT.button(row, "−", _zoom_by.bind(0.5)).custom_minimum_size.x = 40
	_zoom = KIT.line(row, "1×", 15, KIT.DIM, false)
	_zoom.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_zoom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	KIT.button(row, "+", _zoom_by.bind(2.0)).custom_minimum_size.x = 40
	_follow = _toggle(row, "Follow", false, _set_follow)
	_sites_button = _toggle(row, "Stations", true, _sites)
	_toggle(row, "Daylight", true, _night)
	_return_button = _toggle(row, "Return", true, _return_path)
	KIT.button(row, "Reset view", _reset_view)
	_distance = KIT.line(self, "", 14, KIT.DIM)
	_distance.visible = false
	row = KIT.row(self)
	for i in MODES.size():
		var button := KIT.button(row, MODES[i], _select.bind(i), true)
		button.toggle_mode = true
		_mode_buttons.append(button)
	_network = KIT.card(self)
	_orbit_info = KIT.line(_network, "", 15, KIT.MINT)
	_caption = KIT.line(_network, "", 16, KIT.TEXT)
	row = KIT.row(_network)
	KIT.button(row, "‹", _station.bind(-1)).custom_minimum_size.x = 40
	_station_name = KIT.line(row, "", 16, KIT.BLUE)
	_station_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	KIT.button(row, "›", _station.bind(1)).custom_minimum_size.x = 40
	KIT.button(row, "Locate station", _centre_station)
	_station_info = KIT.line(_network, "", 14, KIT.DIM)
	KIT.line(_network, "Blue rings show each station’s range at your altitude. AOS and LOS mark acquisition and loss of signal. Blackout and UHF power still affect reception.", 14, KIT.DIM)
	KIT.line(_network, "White traces your recent path. Mint shows coast for one orbit, then dashes for the next. Amber shows the trial return. Drag to pan or tap to measure range.", 14, KIT.DIM)
	_build_planner()
	_reference = KIT.card(self)
	_history_info = KIT.line(_reference, "", 18, _chart.VIOLET)
	row = KIT.row(_reference)
	for i in NAV.FIXES.size():
		var b := KIT.button(row, "%d June" % NAV.FIXES[i].day, _history.bind(i), true)
		b.toggle_mode = true
		_history_buttons.append(b)
	_history_source = KIT.line(_reference, "", 15)
	KIT.line(_reference, "Select a map update sent to Gemini IV. The violet line reconstructs one orbit through the reported northbound equator crossing using insertion inclination and mean radius. REF is the approximate recovery reference.", 14, KIT.DIM)
	KIT.button(_reference, "Centre on equator crossing", func(): _centre(_chart.history[0], 2.0))
	_history(1)
	_select(0)
	_refresh()


func entered() -> void:
	_refresh()


func restored() -> void:
	# Same-GET loads can replace both the orbit and the deployment history.
	_last_get = -INF
	_last_sample = -INF
	_last_phase = ""
	_last_update = -INF
	_chart.route.clear()
	_chart.observed.clear()
	_version += 1
	if is_visible_in_tree():
		_refresh()


func _size_chart() -> void:
	_frame.custom_minimum_size.y = clampf(_frame.size.x * 0.5, 225.0, 425.0)


func _toggle(parent: Control, title: String, value: bool, fn: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.toggle_mode = true
	b.button_pressed = value
	b.custom_minimum_size.y = 40
	b.toggled.connect(fn)
	parent.add_child(b)
	return b


func _build_planner() -> void:
	_planner = KIT.card(self)
	_estimate = KIT.line(_planner, "", 18, KIT.AMBER)
	_landing_info = KIT.line(_planner, "", 15)
	_maneuver = VBoxContainer.new()
	_planner.add_child(_maneuver)
	KIT.line(_maneuver, "Trial burn   ·   Changes only the projected path", 14, KIT.DIM)
	_slider("Delay", 0, 5400, 10)
	_slider("Pitch offset", -30, 30, 1)
	_slider("Yaw offset", -30, 30, 1)
	var row := KIT.row(_planner)
	for i in LIFTS.size():
		var b := KIT.button(row, LIFTS[i], _profile.bind(i), true)
		b.toggle_mode = true
		_lift_buttons.append(b)
	_lift_buttons[0].button_pressed = true
	row = KIT.row(_planner)
	_target_button = KIT.button(row, "Centre on projection", _centre_landing, true)
	KIT.button(row, "Reset plan", _reset_plan, true)
	KIT.line(_planner, "Amber shows a modeled landing. Assumes nominal retro motors, steady trim, selected lift, no wind and crew deployments near 15.24 and 3.23 km. After ignition the estimate uses the measured orbit at burnout.", 14, KIT.DIM)
	KIT.line(_planner, "The offsets are relative to nominal retro attitude. Rolling averages lift from entry interface to 30.48 km. The forecast never fires or deploys hardware.", 14, KIT.DIM)


func _slider(title: String, low: float, high: float, step: float) -> void:
	var row := KIT.row(_maneuver)
	var caption := KIT.line(row, title, 15, KIT.TEXT, false)
	caption.custom_minimum_size.x = 96
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var bar := HSlider.new()
	bar.min_value = low
	bar.max_value = high
	bar.step = step
	bar.value = 0.0
	bar.scrollable = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	KIT.button(row, "−", func(): bar.value -= step).custom_minimum_size.x = 40
	row.add_child(bar)
	KIT.button(row, "+", func(): bar.value += step).custom_minimum_size.x = 40
	var value := KIT.line(row, "", 15, KIT.MINT, false)
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.size_flags_horizontal = Control.SIZE_SHRINK_END
	value.custom_minimum_size.x = 83
	_values.append(value)
	_sliders.append(bar)
	bar.value_changed.connect(_plan_changed)


func _plan_changed(_unused := 0.0) -> void:
	_values[0].text = REPORT.stamp(_sliders[0].value)
	for i in [1, 2]:
		_values[i].text = "%+.0f°" % _sliders[i].value
	_version += 1
	_chart.route.erase("landing")
	_chart.queue_redraw()
	_update_landing()


func _profile(index: int) -> void:
	_lift = index
	for i in _lift_buttons.size():
		_lift_buttons[i].button_pressed = i == index
	_plan_changed()


func _reset_plan() -> void:
	for bar in _sliders:
		bar.value = 0
	_profile(0)


func _select(index: int) -> void:
	_mode = index
	for i in _mode_buttons.size():
		_mode_buttons[i].button_pressed = index == i
	_network.get_parent().visible = index == 0
	_planner.get_parent().visible = index == 1
	_reference.get_parent().visible = index == 2
	if index == 1 or index == 2:
		_return_button.button_pressed = true
	_chart.show_history = index == 2
	_update_station()
	_chart.queue_redraw()


func _history(index: int) -> void:
	var fix: Dictionary = NAV.FIXES[index]
	for i in _history_buttons.size():
		_history_buttons[i].button_pressed = i == index
	_history_info.text = "Ascending node   ·   %d° %s   ·   %02d:%02d GMT" % [
			absi(fix.lon), "E" if fix.lon > 0 else "W", fix.hour, fix.minute]
	_history_source.text = "CAPCOM at GET %s   ·   NASA GT04-TEC   ·   p. %d" % [fix.call, fix.page]
	_chart.history = NAV.historical_track(_rt.mission, index)
	if _chart.factor > 1:
		_centre(_chart.history[0], _chart.factor)
	_chart.queue_redraw()


func _sites(on: bool) -> void:
	_chart.show_sites = on
	_chart.queue_redraw()


func _night(on: bool) -> void:
	_chart.show_night = on
	_chart.draw_sun(NAV.sunlight(SimClock.julian_date()))


func _return_path(on: bool) -> void:
	_chart.show_return = on
	_chart.queue_redraw()


func _set_follow(on: bool) -> void:
	if on:
		_chart.set_view(_chart.vessel, _chart.factor)


func _centre(point: Vector2, zoom: float) -> void:
	_follow.button_pressed = false
	_chart.pin = Vector2.INF
	_distance.visible = false
	_chart.set_view(point, zoom)
	_zoom.text = "%d×" % _chart.factor


func _zoom_by(scale: float) -> void:
	var centre := _chart.centres
	if _follow.button_pressed:
		centre = _chart.vessel
	elif _chart.pin.is_finite():
		centre = _chart.pin
	_chart.set_view(centre, _chart.factor * scale)
	_zoom.text = "%d×" % _chart.factor


func _reset_view() -> void:
	_centre(Vector2.ZERO, 1.0)


func _centre_landing() -> void:
	var l: Dictionary = _chart.route.get("landing", {})
	if l.has("coord"):
		_return_button.button_pressed = true
		_centre(l.coord, 4.0)


func _centre_station() -> void:
	var st: Dictionary = _chart.sites[_station_index]
	_sites_button.button_pressed = true
	_centre(Vector2(st.lon_deg, st.lat_deg), 4.0)


func _station(delta: int) -> void:
	_station_index = posmod(_station_index + delta, _chart.sites.size())
	_update_station()


func _update_station() -> void:
	var st: Dictionary = _chart.sites[_station_index]
	_chart.selected = st.id if _mode == 0 else ""
	_station_name.text = "%s   ·   %s" % [st.id, st.name]
	var pos: Vector3 = Bus.get_value("dyn.pos_ecef", Vector3.ZERO)
	var elevation: float = _rt.systems.ground_network.elevation_deg_ecef(deg_to_rad(st.lat_deg), deg_to_rad(st.lon_deg), pos)
	_station_info.text = "%s   ·   %+.1f° elevation   ·   %.1f° mask" % [_ll(Vector2(st.lon_deg, st.lat_deg)), elevation, _rt.systems.ground_network.cfg.min_elevation_deg]
	if _chart.route.has("period"):
		var times: Dictionary = _chart.route.passes.get(st.id, {})
		var events := PackedStringArray()
		for k in ["aos", "los"]:
			if float(times.get(k, -INF)) > SimClock.get_seconds:
				events.append(k.to_upper() + " " + REPORT.stamp(ceilf(times[k] - SimClock.get_seconds)))
		_station_info.text += "\n" + ("No crossing in the forecast" if events.is_empty() else "    ·    ".join(events))


func _inspect(point: Vector2) -> void:
	_distance.visible = true
	_distance.text = "Pin   %s    ·    %.0f km from Gemini    ·    %.0f km from REF" % [
			_ll(point), NAV.range_km(point, _chart.vessel), NAV.range_km(point, _chart.target)]


static func _ll(v: Vector2) -> String:
	return "%.2f°%s  %.2f°%s" % [absf(v.y), "N" if v.y >= 0 else "S", absf(v.x), "E" if v.x >= 0 else "W"]


func _update_landing() -> void:
	var l: Dictionary = _chart.route.get("landing", {})
	_target_button.disabled = not l.has("coord")
	_maneuver.visible = _rt.sequencer.phase in NAV.COAST
	for button in _lift_buttons:
		button.disabled = _rt.sequencer.phase in ["splashdown", "chute_descent", "main_descent", "emergency_main_descent"]
	if not l.has("coord"):
		_estimate.text = l.get("message", "Computing entry trajectory…")
		_landing_info.text = ""
		return
	var landed: bool = l.get("landed", false)
	_estimate.text = ("Landed" if landed else "Projected") + "    " + _ll(l.coord)
	var distance := "%.0f km from reference" % NAV.range_km(l.coord, _chart.target)
	if landed:
		_landing_info.text = distance
		return
	_landing_info.text = "Landing GET %s   ·   %s" % [REPORT.stamp(l.touchdown), distance]
	if l.has("delta_v"):
		_landing_info.text += "\nFire at GET %s   ·   Δv %.1f m/s" % [
				REPORT.stamp(_chart.route.get_s + _sliders[0].value), l.delta_v]
	_landing_info.text += "   ·   Peak %.1f g ahead" % l.peak_g


func _process(delta: float) -> void:
	if not _rt or not is_visible_in_tree():
		return
	_t += delta
	if _t >= 0.2:
		_t = 0.0
		_refresh()


func _exit_tree() -> void:
	if _worker.is_started():
		_worker.wait_to_finish()


func _refresh() -> void:
	var phase := _rt.sequencer.phase
	var now := SimClock.get_seconds
	var pos: Vector3 = Bus.get_value("dyn.pos_ecef", Vector3.ZERO)
	if pos.length_squared() < 1.0:
		pos = Frames.eci_to_ecef(_rt.dynamics.orbit.r.to_v3(), SimClock.julian_date())
		if pos.length_squared() < 1.0:
			return
	var high_speed := SimClock.controls_locked() and not SimClock.paused
	if now < _last_get or phase != _last_phase or _warping != high_speed:
		if now < _last_get:
			_chart.observed.clear()
			_last_sample = -INF
		_last_phase = phase
		_warping = high_speed
		_chart.route = {}
		_last_update = -INF
		_plan_changed()
	_last_get = now
	_chart.vessel = NAV.coordinates(pos)
	_chart.active = Bus.get_value("comms.station", "")
	_chart.angular = NAV.footprint(pos.length(), deg_to_rad(_rt.systems.ground_network.cfg.min_elevation_deg))
	if _follow.button_pressed:
		_chart.set_view(_chart.vessel, _chart.factor)
	if now - _last_sample > 90.0:
		_chart.observed.clear()
	if now - _last_sample >= 5.0:
		_chart.observed.append(_chart.vessel)
		if _chart.observed.size() > 1100:
			_chart.observed.remove_at(0)
		_last_sample = now
	var sun := NAV.sunlight(SimClock.julian_date())
	_chart.draw_sun(sun)
	if _chart.pin.is_finite():
		_inspect(_chart.pin)
	var path := _rt.dynamics.orbit
	_stats[0].text = "%.1f km" % (maxf(0, path.altitude()) * 0.001)
	_stats[1].text = "%.2f km/s" % (path.v.length() * 0.001)
	_stats[2].text = "—"
	_orbit_info.visible = phase in NAV.COAST and path.r.cross(path.v).length() > 1e8 and path.v.length() < sqrt(2.0 * Orbit.MU / path.r.length())
	if _orbit_info.visible:
		var el := path.elements()
		_stats[2].text = "%.2f°" % rad_to_deg(el.i)
		_orbit_info.text = "Perigee %.0f km   ·   Apogee %.0f km   ·   Period %s" % [
				(el.a * (1 - el.e) - Orbit.RE) * 0.001, (el.a * (1 + el.e) - Orbit.RE) * 0.001,
				REPORT.stamp(path.period())]
	var p := _rt.dynamics.propellant
	var systems := _rt.dynamics.mass_props.systems_in(_rt.dynamics.config)
	var oams := "%.1f" % p.OAMS if "OAMS" in systems else "—"
	_stats[3].text = "%s / %.1f kg" % [oams, p.RCS_A + p.RCS_B]
	if _worker.is_started() and not _worker.is_alive():
		var arrival: Dictionary = _worker.wait_to_finish()
		if _started == _version and arrival.phase == phase and arrival.get_s <= now:
			_chart.route = arrival
			_last_update = arrival.get_s
			_update_landing()
	var fresh := _started == _version and now - _last_update < (5.0 if phase in NAV.COAST else 2.0)
	if not fresh and is_visible_in_tree() and not _worker.is_started() and Time.get_ticks_msec() - _last_start_ms > 350:
		_last_start_ms = Time.get_ticks_msec()
		_started = _version
		var args := NAV.capture(_rt)
		args.warping = high_speed
		var job := NAV.compute.bind(args, _sliders[0].value, _sliders[1].value, _sliders[2].value, _lift)
		if _worker.start(job) != OK:
			_chart.route = job.call()
			_last_update = now
			_update_landing()
	_update_signals(pos, sun)
	_update_station()


func _update_signals(pos: Vector3, sun: Vector3) -> void:
	var now := SimClock.get_seconds
	var events: Dictionary = _chart.route.get("events", {})
	var station := _chart.active
	var lit := NAV.shadow_margin(pos, sun) >= 0
	_fix.text = "GEMINI    " + _ll(_chart.vessel)
	var contact := "LOS" if not station.is_empty() else "AOS"
	var at: float = events.get(contact.to_lower(), -1.0)
	_link.text = station + " in view" if not station.is_empty() else "Out of range"
	if at > now:
		var code := str(events[contact.to_lower() + "_station"])
		if contact == "LOS" and code != station:
			code = "NET"
		_link.text = "%s   %s  %s" % [code, contact, REPORT.stamp(ceilf(at - now))]
	_sun.text = "Sunlit" if lit else "In shadow"
	var next_light := "sunset" if lit else "sunrise"
	var time: float = events.get(next_light, -1.0)
	if time > now:
		_sun.text = next_light.capitalize() + "  " + REPORT.stamp(ceilf(time - now))
	var words := PackedStringArray()
	if Bus.get_value("aero.blackout", false):
		words.append("Radio blackout")
	elif not HistoricalComms.receiver_available(true):
		words.append("UHF unavailable")
	for key in ["aos", "los", "sunrise", "sunset"]:
		if events.get(key, -1.0) > now:
			var event: String = key.capitalize() if key.begins_with("sun") else (key.to_upper() + " " + str(events[key + "_station"]))
			words.append(event + "  " + REPORT.stamp(ceilf(events[key] - now)))
	if words.is_empty():
		words.append("Coverage times are calculated during orbital coast." if _rt.sequencer.phase not in NAV.COAST else "Calculating horizon crossings…")
	_caption.text = "    ·    ".join(words)
