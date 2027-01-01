## Operations console flight recorder. The replay cursor reads an immutable
## sequence of observations. Only a confirmed retry restores the spacecraft.
extends VBoxContainer

const KIT := preload("res://src/operations/kit.gd")
const TAPE := preload("res://src/operations/recording/flight_tape.gd")
const STORE := preload("res://src/operations/recording/tape_store.gd")
const PLOT := preload("res://src/operations/recording/trace_plot.gd")
const REPORT := preload("res://src/mission/flight_report.gd")
const SPEEDS := [1.0, 10.0, 100.0, 1000.0]
const WINDOWS := [0.0, 120.0, 30.0]

var tape := TAPE.new()
var store: STORE
var _main: Node
var _source: Dictionary
var _comparison := {}
var _cursor := 0.0
var _selected := -1
var _playing := false
var _follow := true
var _pending_retry := -1
var _refresh_time := 0.0
var _archive: OptionButton
var _compare: OptionButton
var _speed: OptionButton
var _zoom: OptionButton
var _plot: PLOT
var _clock: Label
var _summary: Label
var _event: Label
var _best: Label
var _notice: Label
var _slider: HSlider
var _play: Button
var _live: Button
var _prev: Button
var _next: Button
var _issue: Button
var _retry: Button
var _cancel: Button
var _export: Button


func setup(main: Node) -> void:
	_main = main
	store = STORE.new(main._checkpoint_path)
	tape.attach(main)
	tape.archive_requested.connect(_auto_archive)
	_build()
	_reset_view()


func _exit_tree() -> void:
	if not is_instance_valid(_main):
		return
	tape.detach()
	_auto_archive()


func begin_restore() -> void:
	tape.suspended = true


func cancel_restore() -> void:
	tape.suspended = false


func restored() -> void:
	_auto_archive()
	tape.start()
	_reset_view()


func _auto_archive() -> void:
	# Test harnesses run many transient cockpits at the default path. They
	# explicitly save when testing persistence. A live app never sets manual.
	if SimClock.manual or (tape.data.duration < 5.0 and tape.data.events.is_empty()):
		return
	if not store.save(tape.data):
		if is_instance_valid(_notice):
			_notice.text = "Could not save this recording."
		push_warning("Flight recorder could not save this attempt.")


func _build() -> void:
	var top := KIT.row(self)
	KIT.line(top, "FLIGHT RECORDER", 14, KIT.MINT, false)
	_clock = KIT.line(top, "", 15, KIT.TEXT, false)
	_clock.clip_text = true
	_clock.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock.size_flags_stretch_ratio = 2.3
	var row := KIT.row(self)
	_archive = KIT.choice(row, [], _pick_record)
	_compare = KIT.choice(row, [], _pick_comparison)
	_export = KIT.button(row, "Export CSV", _export_csv)
	_plot = PLOT.new()
	_plot.seek.connect(seek)
	add_child(_plot)
	_slider = HSlider.new()
	_slider.step = 0.01
	_slider.custom_minimum_size.y = 26
	_slider.value_changed.connect(seek)
	add_child(_slider)
	var playback := KIT.row(self)
	_play = KIT.button(playback, "Play", _toggle_play, true)
	_live = KIT.button(playback, "Live", _reset_view)
	_speed = KIT.choice(playback, ["1× replay", "10× replay", "100× replay", "1000× replay"], func(_i): pass)
	_zoom = KIT.choice(playback, ["Full trace", "2 minutes", "30 seconds"], func(_i): _refresh())
	var walk := KIT.row(self)
	_prev = KIT.button(walk, "‹ Previous", _step_event.bind(-1), true)
	_next = KIT.button(walk, "Next ›", _step_event.bind(1), true)
	_issue = KIT.button(walk, "Find rejection", _find_rejection, true)
	_event = KIT.line(self, "", 16)
	var confirm := KIT.row(self)
	_retry = KIT.button(confirm, "Retry before press", _try_again, true)
	_cancel = KIT.button(confirm, "Cancel", _cancel_retry)
	_notice = KIT.line(self, "", 15, KIT.AMBER)
	var box := KIT.card(self)
	_summary = KIT.line(box, "", 15, KIT.TEXT)
	_best = KIT.line(box, "", 15, KIT.MINT)
	KIT.line(box, "The cursor and playback speed affect only the recording. The spacecraft keeps flying. Red marks show rejected commands. Grey traces and Δ compare the same elapsed time.", 14, KIT.DIM)
	var files := KIT.flow(box)
	KIT.button(files, "Save live recording", _save_record)
	KIT.button(files, "Open folder", _show_folder)
	visibility_changed.connect(_visibility)


func _visibility() -> void:
	if _main == null or _source.is_empty():
		return
	_pending_retry = -1
	if is_visible_in_tree():
		_refresh()
	else:
		_playing = false


func _reset_view() -> void:
	_source = tape.data
	_comparison = {}
	_follow = true
	_playing = false
	_pending_retry = -1
	_notice.text = ""
	_choices()
	_refresh()


func _choices() -> void:
	for menu in [_archive, _compare]:
		menu.clear()
		menu.add_item("Live flight" if menu == _archive else "Compare with…")
		menu.set_item_metadata(0, "")
		var selected_id: String = _source.id if menu == _archive else _comparison.get("id", "")
		for entry in store.catalog:
			if entry.id == tape.data.id:
				continue
			var label := "%s  ·  %s" % [entry.date.substr(5, 14), REPORT.phase_name(entry.origin)]
			if entry.landed:
				label += "  ·  %.0f/100" % entry.score
			menu.add_item(label)
			var index: int = menu.item_count - 1
			menu.set_item_metadata(index, entry.id)
			if entry.id == selected_id:
				menu.select(index)


func _pick_record(index: int) -> void:
	if index == 0:
		_reset_view()
		return
	var record := store.read(_archive.get_item_metadata(index))
	if record.is_empty():
		_choices()
		_notice.text = "Recording unavailable or damaged."
		_refresh()
		return
	_source = record
	_follow = false
	_comparison = {}
	_compare.select(0)
	_notice.text = ""
	seek(0.0)


func _pick_comparison(index: int) -> void:
	_comparison = store.read(_compare.get_item_metadata(index)) if index > 0 else {}
	_notice.text = ""
	if index > 0 and (_comparison.is_empty() or _comparison.id == _source.id):
		_notice.text = "Choose a different recording." if not _comparison.is_empty() else "Recording unavailable or damaged."
		_comparison = {}
		_compare.select(0)
	_refresh()


func seek(time: float) -> void:
	_follow = false
	_playing = false
	_pending_retry = -1
	_cursor = clampf(time, 0.0, _source.duration)
	_selected = TAPE.before(_source.events, _cursor, true)
	_refresh()


func _toggle_play() -> void:
	if not _playing and _cursor >= _source.duration - 0.001:
		seek(0)
	_follow = false
	_pending_retry = -1
	_playing = not _playing
	_refresh()


func _select_event(index: int) -> void:
	if index < 0 or index >= _source.events.size():
		return
	_follow = false
	_playing = false
	_pending_retry = -1
	_cursor = _source.events[index].time
	_selected = index
	_refresh()


func _step_event(direction: int) -> void:
	_select_event(_selected + direction)


func _find_rejection() -> void:
	if _source.issues.is_empty():
		return
	for index in _source.issues:
		if index - _source.omitted > _selected:
			_select_event(index - _source.omitted)
			return
	_select_event(_source.issues[0] - _source.omitted)


func _cancel_retry() -> void:
	_pending_retry = -1
	_refresh()


func _try_again() -> void:
	var index: int = _selected + _source.omitted
	if _selected < 0 or not _source.retries.has(index):
		return
	if _pending_retry != index:
		_playing = false
		_follow = false
		_pending_retry = index
		_refresh()
		return
	_pending_retry = -1
	var checkpoint = _source.retries[index]
	if checkpoint is Dictionary and store.retry(_main, checkpoint):
		_main._flight.notify("Restored before the rejected press · 1×")
		if _main.get("_ops") != null:
			_main._ops.close()
		return
	_notice.text = "Retry unavailable. The checkpoint could not be loaded."
	_refresh()


func _export_csv() -> void:
	var path := store.export_csv(_source)
	_notice.text = "CSV saved to " + path if not path.is_empty() else "CSV export failed."
	_refresh()


func _save_record() -> void:
	if store.save(tape.data):
		_choices()
		_notice.text = "Live flight saved. This file updates at landing and on exit."
	else:
		_notice.text = "Recording could not be saved."
	_refresh()


func _show_folder() -> void:
	var dir := ProjectSettings.globalize_path(store.prefix.get_base_dir())
	if OS.shell_open(dir) != OK:
		_notice.text = "Saved files are in " + dir
		_refresh()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _source.is_empty():
		return
	if _playing:
		_cursor = minf(_source.duration, _cursor + delta * SPEEDS[_speed.selected])
		_selected = TAPE.before(_source.events, _cursor, true)
		if _cursor >= _source.duration:
			_playing = false
	_refresh_time += delta
	if _refresh_time > 0.1:
		_refresh_time = 0.0
		_refresh()


func _refresh() -> void:
	if _follow:
		_selected = _source.events.size() - 1
		_cursor = _source.duration
	elif _selected >= 0 and (_selected >= _source.events.size() or _source.events[_selected].time > _cursor):
		# A long-running live flight may trim older events while the pilot
		# reviews an earlier point, invalidating the selection and confirmation.
		_selected = TAPE.before(_source.events, _cursor, true)
		_pending_retry = -1
	var sample: Array = _source.samples[maxi(0, TAPE.before(_source.samples, _cursor))]
	var at: float = sample[TAPE.GET]
	var phase: String = sample[TAPE.PHASE]
	var event: Dictionary = _source.events[_selected] if _selected >= 0 else {}
	if not event.is_empty() and event.time >= sample[TAPE.TIME]:
		at = event.get_s
		phase = event.phase
	var status := "LIVE" if _follow else ("PLAY" if _playing else "REVIEW")
	_clock.text = "%s   ·   GET %s   ·   %s" % [status, TAPE.timestamp(at), REPORT.phase_name(phase)]
	_clock.add_theme_color_override("font_color", KIT.MINT if _follow else KIT.TEXT)
	_slider.max_value = maxf(0.01, _source.duration)
	_slider.set_value_no_signal(_cursor)
	_plot.update_view(_source, _comparison, _cursor, WINDOWS[_zoom.selected])
	_play.text = "Pause replay" if _playing else "Play"
	_play.disabled = _source.duration <= 0.0
	_live.disabled = _follow
	_prev.disabled = _selected < 1
	_next.disabled = _selected + 1 >= _source.events.size()
	_issue.disabled = _source.issues.is_empty()
	_issue.text = "Rejections · %d" % _source.issues.size()
	var rejected: bool = event.get("kind") == "Rejected"
	_event.add_theme_color_override("font_color", KIT.AMBER if rejected else KIT.TEXT)
	_event.text = "Waiting for your first input."
	if not event.is_empty():
		_event.text = "%d / %d   ·   %s   ·   %s   ·   %s" % [_selected + 1, _source.events.size(),
				TAPE.timestamp(event.time), event.kind, event.text]
	elif not _source.events.is_empty():
		_event.text = "Before the first recorded event."
	_retry.visible = rejected and _source.retries.has(_selected + _source.omitted)
	_retry.get_parent().visible = _retry.visible
	_cancel.visible = _pending_retry >= 0
	_retry.text = "Confirm retry · Replace live flight" if _pending_retry >= 0 else "Retry before press"
	_notice.visible = not _notice.text.is_empty()
	_summary.text = "%s   ·   %s elapsed   ·   %.2f g peak   ·   %d rejected" % [REPORT.phase_name(_source.origin),
			REPORT.stamp(_source.duration), _source.peak, _source.rejected]
	if _source.landed:
		_summary.text += "   ·   %.0f / 100" % _source.score
	if _source.omitted:
		_summary.text += "\n%d older events dropped at the recording limit." % _source.omitted
	if not _comparison.is_empty():
		_summary.text += "\nComparison   ·   %s   ·   %.2f g peak   ·   %d rejected" % [_comparison.date, _comparison.peak, _comparison.rejected]
		if _comparison.landed:
			_summary.text += "   ·   %.0f / 100" % _comparison.score
	var high: Dictionary = store.best.get(_source.origin, {})
	_best.visible = not high.is_empty()
	if not high.is_empty():
		_best.text = "Best from %s   ·   %.0f / 100   ·   %s" % [REPORT.phase_name(high.origin), high.score, high.date]
