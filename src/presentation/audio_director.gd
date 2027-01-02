## Audio director (ROADMAP M5A). Turns bus state into sound. Sampled assets
## promoted through the M5A registry replace the runtime synthesis one key at
## a time; missing/unreviewed assets keep the deterministic fallback.
## Presentation only: it reads the bus, never writes simulation truth.
##
## Reads:  ctl.* changes, prop.thruster.*.on, retro.thrust_n, dyn.accel_g,
##         aero.q_dyn_pa, mission.event.*, comms.capcom.text,
##         comms.cue.*, recovery.*, dyn.landed, elec.load.suit_fan.powered, elec.load.suit_fan_2.powered,
##         elec.load.cabin_fan.powered
## Writes: audio.events, audio.last, audio.rumble_gain, audio.fan_gain,
##         audio.breath_gain
extends Node

const SAMPLE_RATE := 22050.0
const AUDIO_ASSET_REGISTRY_PATH := "res://assets/data/presentation/audio_assets.json"
const RECORDINGS := preload("res://src/presentation/mission_recordings.gd")
const ACTION_CLIPS := "res://assets/data/missions/gemini_4/action_clips.json"
const ACTION_DIR := "res://assets/audio/comms/gemini_4/actions/"
const GENERATED_FRAMES_META := &"_generated_audio_frames"
## Recovery defaults only. Editable working estimates live in the registry;
## these preserve sound when a row/field is absent or malformed.
const DEFAULT_ONE_SHOTS := {
	"click": [0.03, 3200.0, 0.7], "breaker": [0.06, 900.0, 0.8],
	"rotary": [0.04, 1800.0, 0.5], "button": [0.05, 1200.0, 0.6],
	"thump": [0.12, 90.0, 0.9], "retro": [0.5, 60.0, 1.0],
	"shock": [0.3, 70.0, 0.9], "splash": [0.8, 50.0, 1.0],
	"quindar": [0.25, 2525.0, 0.0], "squelch": [0.15, 300.0, 0.9],
}
const DEFAULT_LAYERS := {
	"rumble": {"harmonics": [], "noise_amplitude": 0.5, "modulation_frequency_hz": 0.0, "modulation_depth": 0.0},
	"fan": {"harmonics": [{"frequency_hz": 118.0, "amplitude": 0.5}, {"frequency_hz": 236.0, "amplitude": 0.25}], "noise_amplitude": 0.15, "modulation_frequency_hz": 0.0, "modulation_depth": 0.0},
	"breath": {"harmonics": [], "noise_amplitude": 0.6, "modulation_frequency_hz": 0.4, "modulation_depth": 1.0},
}
## Presentation tolerance, not a historical sample-alignment claim.
const ARCHIVE_SEEK_TOLERANCE_S := 0.25
const REPLAY_WINDOW_S := 12.0

## Every mission event id has a sound or is listed as deliberately silent
## (test_presentation.gd checks mission.json against these two tables).
const EVENT_SOUNDS := {
	"liftoff": "shock", "beco": "shock", "seco": "shock",
	"sep_booster": "shock", "sep_equip": "shock", "sep_elec": "shock", "sep_retro": "shock",
	"sep_oams_line": "shock", "mdf_ring": "shock",
	"retro_1": "retro", "retro_2": "retro", "retro_3": "retro", "retro_4": "retro",
	"drogue": "shock", "pilot_chute": "shock", "main": "shock", "para_jett": "shock",
	"splashdown": "splash",
}
## Events with no structural transient of their own.
# R&R/main share one extraction boundary. MDF supplies the pyro sound;
# do not stack another synthetic shock for every bookkeeping transition.
# The salvo command has no additional sound: each actual retro ignition
# already publishes retro_1..retro_4 and plays its own motor sound.
const SILENT_EVENTS := ["landing_att", "drogue_release", "sep_rr", "abort_salvo"]
## Breathing layer: audible above this g (VR_INTERACTION.md §4).
const BREATH_G := 3.5

var counts: Dictionary = {}
var last: String = ""
var _thruster_on: Dictionary = {}
var _events_seen: Dictionary = {}
var _last_capcom: String = ""
var _players: Dictionary = {}   # name -> AudioStreamPlayer
var _sample_assets: Dictionary = {}
var _rumble: AudioStreamPlayer
var _rumble_gain: float = 0.0
var _fan: AudioStreamPlayer
var _breath: AudioStreamPlayer
var _archive: AudioStreamPlayer
var _preview: AudioStreamPlayer
var _action: AudioStreamPlayer
## AudioStreamPlayer.playing is false while paused. Retain the active
## exchange until the clip ends, is interrupted or is explicitly stopped.
var _current_action: Dictionary = {}
var _automatic := false
var subtitles_enabled := true
var _captions: Dictionary = {}
var _last_call: Dictionary = {}
var _message := ""
var _message_until := 0
var action_clips: Array[Dictionary] = []
var action_enabled := true
var action_index := 0
var action_title: String:
	get: return _current_action.get("title", "")
## Initial control positions and checkpoint publication are not crew actions.
var listen_for_actions := false
var preview_path: String = RECORDINGS.SAMPLE_PATH
var effects_level := 1.0
var ambience_level := 1.0
var spatial := true
var scheduled_archive := true
var _positions := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _voice_index := 0
var _radio_gain := 1.0
var _archive_cue_id := ""
var _archive_asset_path := ""
var _archive_sync_queued := false
var _rng := RandomNumberGenerator.new()
var _last_relay := -1000
## Off in headless tests: no stream playback, only counters.
var enabled: bool = true


func locate_switches(controls: Dictionary) -> void:
	for control in controls.values():
		if control is ControlBase and control.channel != "":
			_positions[control.channel] = control
	if enabled:
		for i in 6:
			var voice := AudioStreamPlayer3D.new()
			voice.unit_size = 0.60
			voice.max_db = 0.0
			add_child(voice)
			_voices.append(voice)


func radio_level(level: float) -> void:
	_radio_gain = level
	for p in [_action, _preview, _archive, _players.squelch, _players.quindar]:
		p.volume_db = linear_to_db(maxf(level, 0.0001))


func _ready() -> void:
	_rng.seed = 4
	enabled = DisplayServer.get_name() != "headless"
	_sample_assets = _load_audio_asset_registry()
	Bus.value_changed.connect(_on_bus)
	SimClock.paused_changed.connect(_queue_archive_sync)
	SimClock.rate_changed.connect(_queue_archive_sync)
	for id in ["click", "breaker", "rotary", "button", "thump", "retro", "shock", "splash", "quindar", "squelch", "relay"]:
		var p := AudioStreamPlayer.new()
		p.name = id
		add_child(p)
		_players[id] = p
	_rumble = AudioStreamPlayer.new()
	_rumble.name = "Rumble"
	add_child(_rumble)
	_fan = AudioStreamPlayer.new()
	_fan.name = "Fan"
	add_child(_fan)
	_breath = AudioStreamPlayer.new()
	_breath.name = "Breath"
	add_child(_breath)
	_archive = AudioStreamPlayer.new()
	_archive.name = "ArchiveComms"
	add_child(_archive)
	_preview = AudioStreamPlayer.new()
	_preview.name = "ArchivePreview"
	_preview.finished.connect(stop_archive_preview)
	add_child(_preview)
	_action = AudioStreamPlayer.new()
	_action.name = "ActionClip"
	_action.finished.connect(_stop_action)
	add_child(_action)
	var captions = JSON.parse_string(FileAccess.get_file_as_string(ACTION_CLIPS.get_base_dir().path_join("radio_captions.json")))
	if captions is Dictionary:
		_captions = captions
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(ACTION_CLIPS))
	if manifest is Array:
		for clip in manifest:
			if clip is Dictionary and clip.has_all(["id", "title", "trigger", "file"]) \
					and RECORDINGS.stream_for(ACTION_DIR + clip.file) != null:
				# Clip IDs append a label to the parent ID. Pass IDs vary in length.
				clip.pass_id = ""
				for pass_id in _captions:
					if clip.id.begins_with(pass_id + "_") and pass_id.length() > clip.pass_id.length():
						clip.pass_id = pass_id
				action_clips.append(clip)
	_publish_preview()
	if enabled:
		_setup_continuous_layer(_rumble, "rumble")
		_setup_continuous_layer(_fan, "fan")
		_setup_continuous_layer(_breath, "breath")


func _load_audio_asset_registry() -> Dictionary:
	var f := FileAccess.open(AUDIO_ASSET_REGISTRY_PATH, FileAccess.READ)
	if f == null:
		push_warning("M5A audio asset registry missing: " + AUDIO_ASSET_REGISTRY_PATH)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	if not parsed is Dictionary:
		push_warning("M5A audio asset registry is not a JSON object")
		return {}
	var rows = parsed.get("assets", {})
	return rows if rows is Dictionary else {}


func _registered_sample(kind: String):
	var row = _sample_assets.get(kind, {})
	if not row is Dictionary:
		return null
	if String(row.get("state", "")) not in ["runtime_ready", "release_ready"]:
		return null
	var path := String(row.get("asset_path", ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var stream = load(path)
	return stream if stream is AudioStream else null


func _recipe_number(row: Dictionary, key: String, fallback: float, minimum: float, maximum: float) -> float:
	var value = row.get(key, fallback)
	if not (value is float or value is int):
		return fallback
	var number := float(value)
	return number if is_finite(number) and number >= minimum and number <= maximum else fallback


## Return bounded usable sound parameters; provenance never makes an estimate
## eligible for the recorded-sample promotion path above.
func _fallback_recipe(kind: String) -> Dictionary:
	var row = _sample_assets.get(kind, {})
	var recipe = row.get("fallback_recipe", {}) if row is Dictionary else {}
	if not recipe is Dictionary:
		recipe = {}
	if not DEFAULT_LAYERS.has(kind):
		var defaults: Array = DEFAULT_ONE_SHOTS.get(kind, [0.08, 2000.0, 0.6])
		return {
			"duration_s": _recipe_number(recipe, "duration_s", defaults[0], 0.001, 10.0),
			"frequency_hz": _recipe_number(recipe, "frequency_hz", defaults[1], 0.0, SAMPLE_RATE * 0.5),
			"noise_mix": _recipe_number(recipe, "noise_mix", defaults[2], 0.0, 1.0),
			"decay_time_fraction": _recipe_number(recipe, "decay_time_fraction", 0.35, 0.001, 10.0),
		}
	var defaults: Dictionary = DEFAULT_LAYERS[kind]
	var harmonics = recipe.get("harmonics", defaults["harmonics"])
	var valid_harmonics: bool = harmonics is Array and harmonics.size() <= 8
	if valid_harmonics:
		for harmonic in harmonics:
			if not harmonic is Dictionary or _recipe_number(harmonic, "frequency_hz", -1.0, 0.0, SAMPLE_RATE * 0.5) < 0.0 or _recipe_number(harmonic, "amplitude", -1.0, 0.0, 1.0) < 0.0:
				valid_harmonics = false
				break
	return {
		"harmonics": harmonics if valid_harmonics else defaults["harmonics"],
		"noise_amplitude": _recipe_number(recipe, "noise_amplitude", defaults["noise_amplitude"], 0.0, 1.0),
		"modulation_frequency_hz": _recipe_number(recipe, "modulation_frequency_hz", defaults["modulation_frequency_hz"], 0.0, 20.0),
		"modulation_depth": _recipe_number(recipe, "modulation_depth", defaults["modulation_depth"], 0.0, 1.0),
	}


func _setup_continuous_layer(player: AudioStreamPlayer, kind: String) -> void:
	if player.has_meta(GENERATED_FRAMES_META):
		player.remove_meta(GENERATED_FRAMES_META)
	var sample = _registered_sample(kind)
	if sample != null:
		player.stream = sample
	else:
		var gen := AudioStreamGenerator.new()
		gen.mix_rate = SAMPLE_RATE
		gen.buffer_length = 0.2
		player.stream = gen
		player.set_meta(GENERATED_FRAMES_META, 0)
	player.volume_db = -80.0
	player.play()


func _count(kind: String) -> void:
	counts[kind] = counts.get(kind, 0) + 1
	last = kind
	Bus.set_value("audio.events", counts.duplicate())
	Bus.set_value("audio.last", kind)


var _cue_active := false


func _on_bus(channel: String, value: Variant) -> void:
	# A new flight publishes its initial switch positions after the old
	# scene leaves the tree but before its queued deletion disconnects Bus.
	if not is_inside_tree():
		return
	if listen_for_actions and enabled and action_enabled:
		_on_flight_action(channel, value)
	if channel.begins_with("ctl."):
		if channel.begins_with("ctl.hand_controller") or channel.begins_with("ctl.timer"):
			return
		var kind := "click"
		if channel.begins_with("ctl.elec.cb."):
			kind = "breaker"
		elif channel.begins_with("ctl.ace.mode") or channel.ends_with("_sel") or channel.ends_with("source"):
			kind = "rotary"
		elif value is bool:
			if not value:
				return   # button release is silent
			kind = "button"
		_play(kind, channel)
	elif channel in ["elec.bus.common_control.powered", "elec.bus.main.powered", "elec.load.ace.powered", "elec.load.computer.powered"]:
		# Multiple relay contacts can follow one input in the same tick.
		var now := Time.get_ticks_msec()
		if listen_for_actions and now - _last_relay > 75 and SimClock.rate == 1.0:
			_last_relay = now
			_play("relay")
	elif channel in ["comms.in_coverage", "aero.blackout"]:
		if listen_for_actions and SimClock.rate == 1.0 and not SimClock.paused and preload("res://src/systems/comms.gd").receiver_available() \
				and (channel == "aero.blackout" or not Bus.get_value("aero.blackout", false)):
			_play("squelch")
	elif channel.begins_with("prop.thruster.") and channel.ends_with(".on"):
		var was: bool = _thruster_on.get(channel, false)
		_thruster_on[channel] = bool(value)
		if bool(value) and not was:
			_play("thump")
	elif channel.begins_with("mission.event.") and bool(value) and not _events_seen.has(channel):
		_events_seen[channel] = true
		var id := channel.trim_prefix("mission.event.")
		if EVENT_SOUNDS.has(id) and not (id == "retro_3" and FaultInjection.engaged("retro_3_out")):
			_play(EVENT_SOUNDS[id])
	elif channel == "comms.capcom.text" and str(value) != _last_capcom and str(value) != "":
		_last_capcom = str(value)
		_play("quindar")
	elif channel == "comms.capcom.get_s" and listen_for_actions and SimClock.rate == 1.0:
		_message = "%s   %s" % [Bus.get_value("comms.capcom.who", "CAPCOM"), Bus.get_value("comms.capcom.text", "")]
		_message_until = Time.get_ticks_msec() + 8000
		if _current_action.is_empty() and not _preview.playing and _archive_cue_id.is_empty():
			_last_call = {"message": _message}
	elif channel == "comms.cue.active" and bool(value) != _cue_active:
		_cue_active = bool(value)
		# Keep the existing synthetic squelch at un-ingested pass boundaries.
		# A promoted archive recording replaces it once asset_ready is true.
		if not bool(Bus.get_value("comms.cue.asset_ready", false)):
			_play("squelch")
		_queue_archive_sync()
	elif channel in ["comms.cue.id", "comms.cue.offset_s", "comms.cue.asset_ready", "comms.cue.asset_path"]:
		_queue_archive_sync()


## These are historical illustrations, never a source of mission state.
## Use accepted effects for interlocked controls, including actual valve
## and timer operation. Selector clips illustrate the chosen switch position.
func _on_flight_action(channel: String, value: Variant) -> void:
	var id := ""
	match channel:
		"elec.load.computer.powered":
			if value and Bus.get_value("ctl.comp.on", 0) == 1:
				id = "GT4_CRO_23_CONFIG"
		"ctl.comms.beacon.c_rnty", "ctl.comms.ant_sel":
			if value == 1:
				id = "GT4_CRO_26_TRACKING_CONFIG"
		"prop.thruster.oams_9.on", "prop.thruster.oams_10.on":
			if value and Bus.get_value("prop.thruster.oams_9.on", false) and Bus.get_value("prop.thruster.oams_10.on", false):
				id = "GT4_CRO_28_THRUSTER_CHECK"
		"time.event_timer_running":
			if value and Bus.get_value("ctl.timer.start", false):
				id = "GT4_CRO_28_ENTRY_PARAMS"
		"mission.event.sep_equip":
			if value and Bus.get_value("mission.phase", "") == "retro_prep":
				id = "GT4_CRO_28_CHECKLIST"
		"mission.event.sep_retro":
			if value and Bus.get_value("mission.phase", "") == "retrofire":
				id = "GT4_CRO_28_REENTRY_TIMES"
		_:
			return
	if id.is_empty() or SimClock.paused or not _can_receive_action() or _preview.playing:
		return
	# Never cut off a manual selection or restart the same call for two
	# adjacent switches. A new event supersedes an older automatic call.
	if not _current_action.is_empty() and (not _automatic or _current_action.id == id):
		return
	for clip in action_clips:
		if clip.id == id:
			_play_action(clip, true)
			return


func _can_receive_action() -> bool:
	return SimClock.rate == 1.0 and not Bus.get_value("aero.blackout", false) and not Bus.get_value("present.comfort.authentic", false) \
		and preload("res://src/systems/comms.gd").receiver_available() \
		and not (scheduled_archive and Bus.get_value("comms.cue.active", false) and Bus.get_value("comms.cue.asset_ready", false))


## Positions in archival recordings are independent of current flight GET.
## Short clips and their parent passes share one set of caption boundaries.
func _last_caption_index(lines: Array, seconds: float) -> int:
	for index in lines.size():
		if seconds < lines[index][0]:
			return index - 1
	return lines.size() - 1


func _caption_at(pass_id: String, seconds: float) -> String:
	var lines: Array = _captions.get(pass_id, [])
	var index := _last_caption_index(lines, seconds)
	if index >= 0 and seconds < lines[index][1]:
		var line: Array = lines[index]
		return "Archive · %s   %s" % [line[2], line[3]]
	return ""


func subtitle_text() -> String:
	if not subtitles_enabled:
		return ""
	if not _current_action.is_empty():
		return _caption_at(_current_action.pass_id, _current_action.start_s + _action.get_playback_position())
	if _preview.playing:
		return _caption_at(preview_path.get_file().get_basename(), _preview.get_playback_position())
	if not _archive_cue_id.is_empty():
		return _caption_at(_archive_cue_id, _archive.get_playback_position())
	if Time.get_ticks_msec() < _message_until:
		return _message
	return ""


func can_replay() -> bool:
	return not _last_call.is_empty() and (subtitles_enabled or not _last_call.has("message"))


func replay_last() -> void:
	if not can_replay():
		return
	if _last_call.has("message"):
		# Scripted ground messages have no corresponding sound file.
		_message = _last_call.message
		_message_until = Time.get_ticks_msec() + 8000
	else:
		_play_action(_last_call, false)


func play_pass(cue: Dictionary, offset := 0.0, until := -1.0) -> bool:
	if not cue.has_all(["asset_path", "id", "event", "duration_s"]) or offset < 0 or offset >= cue.duration_s:
		return false
	if RECORDINGS.stream_for(cue.asset_path) == null:
		return false
	var clip := {"pass_id": cue.id, "id": cue.id, "recording": cue.asset_path,
		"title": cue.event.capitalize(), "start_s": 0.0, "from_s": offset}
	if until > offset:
		clip.until_s = until
	else:
		clip.full_pass = true
	_play_action(clip, false)
	return true


## Resolve from playback position so a seek also resets the replay target.
## In a gap retain the latest indexed exchange until new speech begins.
func _remember_pass(pass_id: String, path: String, pos: float) -> void:
	var lines: Array = _captions.get(pass_id, [])
	var index := _last_caption_index(lines, pos)
	var latest: Dictionary = {}
	for clip in action_clips:
		if clip.pass_id == pass_id and clip.start_s <= pos and (latest.is_empty() or clip.start_s > latest.start_s):
			latest = clip
	if not latest.is_empty() and (pos < latest.end_s or index < 0 or lines[index][0] < latest.end_s):
		_last_call = latest
		return
	var start := maxf(0.0, pos - REPLAY_WINDOW_S)
	var end := maxf(pos, 2.0)
	if index >= 0:
		# Replay complete adjacent lines, ending on speech rather than silence.
		start = lines[index][0]
		end = lines[index][1]
		while index > 0 and end - lines[index - 1][0] <= REPLAY_WINDOW_S and start - lines[index - 1][1] <= 2.0:
			index -= 1
			start = lines[index][0]
	_last_call = {"id": pass_id, "pass_id": pass_id, "title": "Recent transmission", "recording": path,
		"start_s": 0.0, "from_s": start, "until_s": end}


func toggle_action_audio() -> void:
	action_enabled = not action_enabled
	if not action_enabled and _automatic:
		_stop_action()


func toggle_action_clip(index: int) -> void:
	if not _current_action.is_empty():
		_stop_action()
	elif index >= 0 and index < action_clips.size():
		_play_action(action_clips[index], false)


func _play_action(clip: Dictionary, automatic: bool) -> void:
	var stream := RECORDINGS.stream_for(clip.recording if clip.has("recording") else ACTION_DIR + clip.file)
	if stream == null:
		return
	if _preview.playing:
		stop_archive_preview()
	_stop_archive()
	_action.stop()
	_action.stream_paused = false
	_action.stream = stream
	_action.play(clip.get("from_s", 0.0))
	_last_call = clip
	_automatic = automatic
	_current_action = clip


func _stop_action() -> void:
	_action.stop()
	_action.stream_paused = false
	_current_action = {}
	_automatic = false
	_queue_archive_sync()


func flight_restored() -> void:
	_last_call = {}
	_message_until = 0
	_stop_action()
	_publish_preview()


func _queue_archive_sync(_value: Variant = null) -> void:
	if not _archive_sync_queued:
		_archive_sync_queued = true
		call_deferred("_sync_archive")


func _stop_archive() -> void:
	_archive.stop()
	_archive.stream_paused = false
	_archive_cue_id = ""
	_archive_asset_path = ""


## Optional museum-style listening. It never advances GET or changes radio
## power. Stop/finish rejoins scheduled communications at the current GET.
func toggle_archive_preview() -> void:
	if _preview.playing:
		stop_archive_preview()
		return
	var stream := RECORDINGS.stream_for(preview_path)
	if stream == null:
		_publish_preview()
		return
	_stop_action()
	_stop_archive()
	_preview.stream = stream
	_preview.play()
	_publish_preview()


func stop_archive_preview() -> void:
	_preview.stop()
	_publish_preview()
	_queue_archive_sync()


func _publish_preview() -> void:
	Bus.set_value("audio.archive.available", RECORDINGS.stream_for(preview_path) != null)
	Bus.set_value("audio.archive.preview", _preview != null and _preview.playing)


## Native-speed speech follows GET, including pause and same-pass restores.
## Time acceleration mutes archival speech; returning to 1x starts at current
## GET instead of playing stale dialogue or pitch-shifting historical voices.
func _sync_archive() -> void:
	_archive_sync_queued = false
	if not is_inside_tree() or not enabled or _archive == null:
		return
	if _preview != null and _preview.playing:
		_stop_archive()
		return
	if not _current_action.is_empty():
		if not _automatic:
			return
		if _can_receive_action():
			_action.stream_paused = SimClock.paused
			return
		_stop_action()
	var active := bool(Bus.get_value("comms.cue.active", false))
	var ready := bool(Bus.get_value("comms.cue.asset_ready", false))
	var cue_id := String(Bus.get_value("comms.cue.id", ""))
	var asset_path := String(Bus.get_value("comms.cue.asset_path", ""))
	if not scheduled_archive or Bus.get_value("aero.blackout", false) or not active or not ready or cue_id == "" or asset_path == "" or SimClock.rate != 1.0:
		_stop_archive()
		return
	var offset := float(Bus.get_value("comms.cue.offset_s", 0.0))
	if not is_finite(offset) or offset < 0.0:
		_stop_archive()
		return
	if cue_id == _archive_cue_id and asset_path == _archive_asset_path and _archive.playing:
		if offset >= _archive.stream.get_length():
			_stop_archive()
			return
		var resuming := _archive.stream_paused and not SimClock.paused
		_archive.stream_paused = SimClock.paused
		if resuming or absf(_archive.get_playback_position() - offset) > ARCHIVE_SEEK_TOLERANCE_S:
			_archive.seek(offset)
		return
	_stop_archive()
	var stream := RECORDINGS.stream_for(asset_path)
	if stream == null:
		return
	if offset >= stream.get_length():
		return
	_archive.stream = stream
	_archive_cue_id = cue_id
	_archive_asset_path = asset_path
	_archive.play(offset)
	_archive.stream_paused = SimClock.paused


## Continuous layers: thruster hiss, retro rumble, ascent g, aero noise.
func _process(_delta: float) -> void:
	_sync_archive()
	if _current_action.has("until_s") and _action.get_playback_position() >= _current_action.until_s:
		_stop_action()
	elif _current_action.get("full_pass", false):
		_remember_pass(_current_action.pass_id, _current_action.recording, _action.get_playback_position())
	elif _preview.playing:
		_remember_pass(preview_path.get_file().get_basename(), preview_path, _preview.get_playback_position())
	elif _archive.playing:
		_remember_pass(_archive_cue_id, _archive_asset_path, _archive.get_playback_position())
	var thrust := float(Bus.get_value("retro.thrust_n", 0.0))
	var g := float(Bus.get_value("dyn.accel_g", 0.0))
	var q := float(Bus.get_value("aero.q_dyn_pa", 0.0))
	var phase: String = Bus.get_value("mission.phase", "")
	var gain := 0.0
	if thrust > 0.0:
		gain = maxf(gain, 0.8)
	if phase == "launch":
		gain = maxf(gain, clampf(g / 4.0, 0.3, 1.0))
	if q > 0.0:
		gain = maxf(gain, clampf(q / 20000.0, 0.0, 1.0))
	_rumble_gain = gain
	Bus.set_value("audio.rumble_gain", gain)
	# Fan hum whenever a suit fan or the cabin fan runs (the cabin's sound in
	# orbit); breathing effort above BREATH_G in launch and entry.
	var fan_on := bool(Bus.get_value("elec.load.suit_fan.powered", false)) or bool(Bus.get_value("elec.load.suit_fan_2.powered", false)) \
		or bool(Bus.get_value("elec.load.cabin_fan.powered", false))
	var fan_gain := 0.35 if fan_on else 0.0
	var breath_gain := clampf((g - BREATH_G) / 3.0, 0.0, 1.0) if phase in ["launch", "entry", "reentry"] else 0.0
	Bus.set_value("audio.fan_gain", fan_gain)
	Bus.set_value("audio.breath_gain", breath_gain)
	if not enabled:
		return
	var rumble_recipe := _fallback_recipe("rumble")
	var fan_recipe := _fallback_recipe("fan")
	var breath_recipe := _fallback_recipe("breath")
	_fill(_rumble, gain, func(t): return _layer_sample(rumble_recipe, t))
	_fill(_fan, fan_gain, func(t): return _layer_sample(fan_recipe, t))
	_fill(_breath, breath_gain, func(t): return _layer_sample(breath_recipe, t))


func _layer_sample(recipe: Dictionary, t: float) -> float:
	var value := 0.0
	for harmonic in recipe["harmonics"]:
		value += float(harmonic["amplitude"]) * sin(TAU * float(harmonic["frequency_hz"]) * t)
	value += (_rng.randf() * 2.0 - 1.0) * float(recipe["noise_amplitude"])
	var depth := float(recipe["modulation_depth"])
	var modulation := 1.0 - depth * 0.5 + depth * 0.5 * sin(TAU * float(recipe["modulation_frequency_hz"]) * t)
	return clampf(value * modulation, -1.0, 1.0)


## Push a generator layer's frames from [param f](t) at [param gain]. For a
## promoted sampled loop, this same function only drives the layer gain.
func _fill(p: AudioStreamPlayer, gain: float, f: Callable) -> void:
	p.volume_db = linear_to_db(maxf(gain * ambience_level, 0.0001))
	if not p.stream is AudioStreamGenerator:
		if p.has_meta(GENERATED_FRAMES_META):
			p.remove_meta(GENERATED_FRAMES_META)
		return
	var pb := p.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb == null:
		return
	var n := pb.get_frames_available()
	if n > 0:
		pb.push_buffer(_generate_layer_frames(p, n, f))


## Each player owns its sample clock. Other layers and unequal buffer sizes
## cannot skip this layer's phase or change the recipe's frequency in Hz.
## Player metadata also disappears with the player, without retained ids.
func _generate_layer_frames(p: AudioStreamPlayer, n: int, f: Callable) -> PackedVector2Array:
	var frame_count := int(p.get_meta(GENERATED_FRAMES_META, 0))
	var frames := PackedVector2Array()
	frames.resize(n)
	for i in range(n):
		frame_count += 1
		var s: float = f.call(float(frame_count) / SAMPLE_RATE)
		frames[i] = Vector2(s, s)
	p.set_meta(GENERATED_FRAMES_META, frame_count)
	return frames


func _play(kind: String, channel := "") -> void:
	_count(kind)
	if not enabled:
		return
	var p: AudioStreamPlayer = _players[kind]
	var sample = _registered_sample(kind)
	if spatial and _positions.has(channel) and not _voices.is_empty() and is_instance_valid(_positions[channel]):
		var voice := _voices[_voice_index]
		_voice_index = (_voice_index + 1) % _voices.size()
		voice.position = _positions[channel].global_position
		voice.volume_db = linear_to_db(maxf(effects_level, 0.0001))
		voice.stream = sample if sample != null else _synth(kind)
		voice.play()
		return
	var level := _radio_gain if kind in ["squelch", "quindar"] else effects_level
	if kind == "relay":
		# A lower, quieter mechanical click at the power contactor.
		p.pitch_scale = 0.42
		level *= 0.42
		kind = "click"
	p.volume_db = linear_to_db(maxf(level, 0.0001))
	p.stream = sample if sample != null else _synth(kind)
	p.play()


## Tiny synthesised one-shots retained as deterministic fallbacks until a
## registry row is promoted to runtime_ready/release_ready.
func _synth(kind: String) -> AudioStreamWAV:
	var recipe := _fallback_recipe(kind)
	var dur: float = recipe["duration_s"]
	var freq: float = recipe["frequency_hz"]
	var noise: float = recipe["noise_mix"]
	var n := int(dur * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / SAMPLE_RATE
		var env := exp(-t / (dur * float(recipe["decay_time_fraction"])))
		var v := (1.0 - noise) * sin(TAU * freq * t) + noise * (_rng.randf() * 2.0 - 1.0)
		var sample := int(clampf(v * env, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(SAMPLE_RATE)
	wav.data = data
	return wav
