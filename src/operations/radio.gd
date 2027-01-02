## Scheduled historical recordings, manual archive and local training calls
## are independent. Only the training calls use current spacecraft telemetry.
extends VBoxContainer

const UI := preload("res://src/operations/kit.gd")
const REPORT := preload("res://src/mission/flight_report.gd")
const READY := preload("res://src/operations/readiness.gd")
const COMMS := preload("res://src/systems/comms.gd")
const PHASES := ["All phases", "Orbit", "EVA", "Return"]
const SOURCES := ["All stations", "Carnarvon", "Network"]
const LIVE := ["Simulated CAPCOM off", "CAPCOM · text", "CAPCOM · text + voice"]
var main: Node
var audio: Node
var cues: Array
var matches := []
var history: Array[String] = []
var mode := 0
var _voice := ""
var _last_key := ""
var _last_call := ""
var _until := 0
var _timer := 0.0
var _last_sent := -10000
var _receiver: Label
var _subject: LineEdit
var _source: OptionButton
var _phase: OptionButton
var _list: OptionButton
var _description: Label
var _position: HSlider
var _playback: Label
var _lines: VBoxContainer
var _log: Label
var _pass: Dictionary = {}
var _dragging := false
var _speaking := false
var _player_error := ""
var _stop: Button


func setup(owner_main: Node) -> void:
	main = owner_main
	audio = main.get_node("Presentation/AudioDirector")
	cues = main._runtime.systems.historical_comms.cues
	# The Linux backend reports TTS support even when libspeechd is absent.
	var backend := OS.get_name() != "Linux" or _speech_library_present()
	if backend and DisplayServer.get_name() != "headless" and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		var voices := DisplayServer.tts_get_voices_for_language("en")
		if not voices.is_empty():
			_voice = voices[0]
	var live := UI.card(self)
	var opts := UI.row(live)
	var sel := UI.choice(opts, LIVE, _mode)
	sel.set_item_disabled(2, _voice == "")
	mode = clampi(int(main._starting_preferences.get("capcom", 0)), 0, 1 if _voice == "" else 2)
	sel.select(mode)
	var archive := CheckButton.new()
	archive.text = "Play at mission time"
	archive.button_pressed = audio.scheduled_archive
	archive.toggled.connect(func(value): audio.scheduled_archive = value)
	opts.add_child(archive)
	_receiver = UI.line(live, "", 15, UI.BLUE)
	UI.line(live, "Training calls use live telemetry at 1× in ground coverage. " + ("No local English voice detected." if _voice == "" else "Optional speech uses your device voice."), 14, UI.DIM)
	var box := UI.card(self)
	UI.line(box, "Historical archive   /   Gemini IV", 20, UI.MINT)
	_subject = LineEdit.new()
	_subject.placeholder_text = "Find a subject, station, speaker or transcript phrase…"
	_subject.clear_button_enabled = true
	_subject.text_changed.connect(_filter)
	box.add_child(_subject)
	var filters := UI.row(box)
	_phase = UI.choice(filters, PHASES, _filter)
	_source = UI.choice(filters, SOURCES, _filter)
	_list = UI.choice(box, [], _select)
	_description = UI.line(box, "", 15, UI.DIM)
	var playback := UI.row(box)
	UI.button(playback, "Play from here", _play)
	_stop = UI.button(playback, "Stop", audio._stop_action)
	_position = HSlider.new()
	_position.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_position.drag_started.connect(func(): _dragging = true)
	_position.drag_ended.connect(_seek)
	playback.add_child(_position)
	_playback = UI.line(box, "", 16, UI.BLUE)
	_lines = VBoxContainer.new()
	box.add_child(_lines)
	_log = UI.line(self, "", 15, UI.DIM)
	_filter()
	restored()


static func _speech_library_present() -> bool:
	for path in ["/usr/lib", "/usr/lib64", "/usr/local/lib", "/usr/lib/x86_64-linux-gnu", "/usr/lib/aarch64-linux-gnu"]:
		if FileAccess.file_exists(path.path_join("libspeechd.so.2")):
			return true
	return false


static func phase_of(cue: Dictionary) -> int:
	if "eva" in cue.event:
		return 2
	return 3 if "reentry" in cue.event else 1


static func source_of(cue: Dictionary) -> int:
	return 2 if "_NET_" in cue.id else 1


func _filter(_unused = null) -> void:
	matches.clear()
	_list.clear()
	var query := _subject.text.strip_edges()
	for cue in cues:
		if _phase.selected > 0 and phase_of(cue) != _phase.selected:
			continue
		if _source.selected > 0 and source_of(cue) != _source.selected:
			continue
		var title := "%s    %s   ·   %s   %s" % [REPORT.stamp(cue.start_get_s), cue.event.capitalize(), SOURCES[source_of(cue)], cue.id]
		if query != "" and title.findn(query) == -1 and str(cue.event).findn(query) == -1:
			var found := false
			for line in audio._captions.get(cue.id, []):
				if (str(line[2]) + " " + str(line[3])).findn(query) >= 0:
					found = true
					break
			if not found:
				continue
		matches.append(cue)
		_list.add_item(title)
	_list.disabled = matches.is_empty()
	_select(0)


func _select(index: int) -> void:
	_pass = {}
	_player_error = ""
	UI.clear(_lines)
	_position.value = 0
	if index >= matches.size():
		_description.text = "No results. Clear the search or change filters."
		_playback.text = ""
		return
	_pass = matches[index]
	_position.max_value = floorf(_pass.duration_s - 0.01)
	var lines: Array = audio._captions.get(_pass.id, [])
	_description.text = "%d of %d recordings   ·   Transcript p. %d   ·   %d selected exchanges" % [matches.size(), cues.size(), _pass.transcript_page, lines.size()]
	var query := _subject.text.strip_edges()
	var first_hit := -1
	for line in lines:
		var row := UI.row(_lines)
		UI.button(row, REPORT.stamp(line[0]), _clip.bind(line))
		var phrase := "%s   %s" % [line[2], line[3]]
		var hit := query != "" and phrase.findn(query) != -1
		if hit and first_hit == -1:
			first_hit = row.get_index()
			_position.value = line[0]
		UI.line(row, phrase, 15, UI.AMBER if hit else UI.TEXT)
	if first_hit > 0:
		# Put transcript matches within reach without losing chronological order.
		var focus := _lines.get_child(first_hit)
		UI.button(_lines, "Jump to matching exchange", func(): focus.get_child(0).grab_focus())
		_lines.move_child(_lines.get_child(-1), 0)
	_update_player()


func _play() -> void:
	_player_error = ""
	if not _pass.is_empty() and not audio.play_pass(_pass, _position.value):
		_player_error = "Recording unavailable in this installation."


func _clip(line: Array) -> void:
	_player_error = ""
	if not audio.play_pass(_pass, float(line[0]), float(line[1])):
		_player_error = "Recording unavailable in this installation."


func _seek(changed: bool) -> void:
	_dragging = false
	if changed and _same():
		_play()


func _same() -> bool:
	return not _pass.is_empty() and audio._current_action.get("id", "") == _pass.id


func _update_player() -> void:
	_stop.disabled = audio._current_action.is_empty()
	if _pass.is_empty():
		return
	if _player_error != "":
		_playback.text = _player_error
		return
	if not _dragging and _same():
		_position.value = audio._action.get_playback_position()
	var at := REPORT.stamp(_position.value) + " / " + REPORT.stamp(_pass.duration_s)
	_playback.text = at + "    " + (audio.subtitle_text() if _same() else "Choose a time or play a selected exchange.")


func _mode(i: int) -> void:
	_silence()
	mode = i
	_last_key = ""
	_last_sent = -10000


func _silence() -> void:
	_until = 0
	if _speaking:
		DisplayServer.tts_stop()
		_speaking = false


func restored() -> void:
	_silence()
	history.clear()
	_last_key = ""
	_last_sent = -10000
	_log.text = ""


func _exit_tree() -> void:
	_silence()


func unavailable() -> String:
	if Bus.get_value("aero.blackout", false):
		return "Radio blackout"
	if not COMMS.receiver_available():
		return "No powered UHF receiver"
	if not Bus.get_value("comms.in_coverage", false):
		return "Outside ground coverage"
	if SimClock.paused or SimClock.rate != 1:
		return "Return to 1× for calls"
	if Bus.get_value("present.comfort.authentic", false):
		return "Training calls muted in Authentic"
	if not audio._current_action.is_empty() or audio._preview.playing or audio._archive.playing or audio.subtitle_text() != "":
		return "Radio channel occupied"
	return ""


func live_text() -> String:
	return _last_call if mode > 0 and Time.get_ticks_msec() < _until and unavailable().is_empty() else ""


func _process(dt: float) -> void:
	_timer += dt
	if _timer < 0.25:
		return
	_timer = 0
	if is_visible_in_tree():
		_update_player()
	if mode == 0 and not is_visible_in_tree():
		return
	var issue := unavailable()
	var station := str(Bus.get_value("comms.station", ""))
	_receiver.text = issue if issue != "" else "UHF  /  " + station + " in range"
	if issue != "" or mode == 0:
		_silence()
		return
	var now := Time.get_ticks_msec()
	if now - _last_sent < 8500:
		return
	var assist: Node = main._guide.assist
	var state := READY.status(main._controls, assist)
	var phase: String = main._sequencer.phase
	var instructor: Node = main._flight.instructor
	var rejection: String = instructor._rejected
	var main_power: bool = Bus.get_value("elec.bus.main.powered", false)
	var key := str([phase, station, state.title, state.target, assist.path, assist.step, rejection,
			main_power, Bus.get_value("sim.faults.count", 0)])
	if key == _last_key:
		return
	_last_key = key
	var msg: String = state.reason
	if phase == "orbit_coast" and not assist.coast_pending():
		msg = "Tracking you at %.0f kilometres. Main bus %.1f volts." % [
				Bus.get_value("dyn.alt_m", 0.0) / 1000.0, Bus.get_value("elec.bus.main.volts", 0.0)]
	elif assist.coast_pending() or (state.ready and assist.path.ends_with("/full_flight.json")):
		msg = assist.step_text()
	if not main_power:
		msg = "Main bus power lost. Check the battery and adapter supplies."
	if Bus.get_value("sim.faults.count", 0) > 0:
		msg = "Anomaly on telemetry. Check your systems and the emergency procedure."
	if rejection != "":
		msg = instructor._command_issue(rejection).get("text", "Last command unconfirmed. Check power and interlocks.")
	if msg.is_empty():
		return
	_last_sent = now
	_until = now + 8000
	_last_call = "Sim CAPCOM · %s    %s" % [station, msg]
	history.push_front(SimClock.get_display() + "    " + _last_call)
	history.resize(mini(20, history.size()))
	_log.text = "\n".join(history)
	var volume: int = roundi(main._ops.pages.Experience.settings.radio * 100)
	if mode == 2 and _voice != "" and volume > 0:
		DisplayServer.tts_speak("Gemini Four. " + msg, _voice, volume)
		_speaking = true
