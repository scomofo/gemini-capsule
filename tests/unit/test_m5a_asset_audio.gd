extends GutTest

const AUDIO_DIRECTOR := preload("res://src/presentation/audio_director.gd")
const HISTORICAL_COMMS := preload("res://src/systems/comms.gd")
const REGISTRY := "res://assets/data/presentation/audio_assets.json"
const CUES := "res://assets/data/missions/gemini_4/audio_cues.csv"
var archive_clip: String


func before_all() -> void:
	# Synthetic transport fixture: source checkouts can contain only LFS pointers
	# for historical recordings. Never mistake those pointers for playable audio.
	archive_clip = "user://archive-transport-%s.res" % Time.get_ticks_usec()
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = 8000
	var samples := PackedByteArray()
	samples.resize(120 * 8000)
	stream.data = samples
	assert_eq(ResourceSaver.save(stream, archive_clip), OK)


func after_all() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(archive_clip))


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _registry() -> Dictionary:
	var f := FileAccess.open(REGISTRY, FileAccess.READ)
	assert_not_null(f)
	var parsed = JSON.parse_string(f.get_as_text())
	assert_true(parsed is Dictionary)
	return parsed


func test_audio_registry_covers_every_runtime_sound_key() -> void:
	var rows: Dictionary = _registry()["assets"]
	var expected := ["click", "breaker", "rotary", "button", "thump", "retro", "shock", "splash", "squelch", "quindar", "rumble", "fan", "breath"]
	assert_eq(rows.size(), expected.size())
	for id in expected:
		assert_true(rows.has(id), id)
	assert_eq(rows["quindar"]["state"], "synthetic_allowed")
	for id in expected:
		if id != "quindar":
			assert_eq(rows[id]["state"], "blocked_source", id + " starts honestly blocked")


func test_uningested_historical_cue_exposes_empty_runtime_asset_path() -> void:
	var comms: HistoricalComms = HISTORICAL_COMMS.new()
	comms.load_cues(CUES)
	var first: Dictionary = comms.cues[0]
	var state := comms.evaluate_at(float(first["start_get_s"]) + 1.0, true)
	assert_true(state.has("asset_path"))
	assert_eq(state["asset_path"], "")
	assert_false(state["asset_ready"])
	comms.free()


func test_audio_director_keeps_synth_fallback_until_sample_is_promoted() -> void:
	var director := AUDIO_DIRECTOR.new()
	add_child_autofree(director)
	assert_null(director._registered_sample("click"))
	assert_null(director._registered_sample("quindar"))
	Bus.set_value("comms.cue.asset_ready", false)
	Bus.set_value("comms.cue.active", true)
	assert_eq(director.counts.get("squelch", 0), 1)


func _archive_director() -> Node:
	var director := AUDIO_DIRECTOR.new()
	add_child_autofree(director)
	# Exercise the real AudioStreamPlayer on Godot's headless audio driver.
	# This establishes transport behavior, not an audible/headset acceptance.
	director.enabled = true
	director.set_process(false)
	Bus.set_value("comms.cue.asset_ready", true)
	Bus.set_value("comms.cue.asset_path", archive_clip)
	Bus.set_value("comms.cue.id", "GT4_CRO_28")
	Bus.set_value("comms.cue.offset_s", 20.0)
	Bus.set_value("comms.cue.active", true)
	director._sync_archive()
	return director


func test_archive_transport_pauses_and_resumes_at_current_get() -> void:
	var director := _archive_director()
	assert_true(director._archive.playing)
	SimClock.paused = true
	await get_tree().process_frame
	assert_true(director._archive.stream_paused)
	Bus.set_value("comms.cue.offset_s", 45.0)
	director._sync_archive()
	SimClock.paused = false
	await get_tree().process_frame
	assert_false(director._archive.stream_paused)
	assert_almost_eq(director._archive.get_playback_position(), 45.0, 0.25)


func test_archive_same_pass_restore_seeks_in_both_directions() -> void:
	var director := _archive_director()
	var stream: AudioStream = director._archive.stream
	for offset in [80.0, 5.0]:
		Bus.set_value("comms.cue.offset_s", offset)
		director._sync_archive()
		assert_eq(director._archive.stream, stream)
		assert_almost_eq(director._archive.get_playback_position(), offset, 0.25)
	# Normal small clock updates do not seek/restart every simulation tick.
	var position: float = director._archive.get_playback_position()
	Bus.set_value("comms.cue.offset_s", position + 0.02)
	director._sync_archive()
	assert_almost_eq(director._archive.get_playback_position(), position, 0.005)


func test_archive_acceleration_mutes_and_one_x_rejoins_current_pass() -> void:
	var director := _archive_director()
	for rate in [10.0, 100.0, 1000.0]:
		SimClock.rate = rate
		await get_tree().process_frame
		assert_false(director._archive.playing)
	Bus.set_value("comms.cue.offset_s", 100.0)
	SimClock.rate = 1.0
	await get_tree().process_frame
	assert_true(director._archive.playing)
	assert_eq(director._archive.pitch_scale, 1.0)
	assert_almost_eq(director._archive.get_playback_position(), 100.0, 0.25)


func test_archive_bad_replacement_and_unavailable_audio_stop_previous_speech() -> void:
	var director := _archive_director()
	Bus.set_value("comms.cue.asset_path", "res://assets/audio/missing-recording.ogg")
	director._sync_archive()
	assert_false(director._archive.playing)
	Bus.set_value("comms.cue.asset_path", archive_clip)
	for offset in [-1.0, NAN, 10000.0]:
		Bus.set_value("comms.cue.offset_s", offset)
		director._sync_archive()
		assert_false(director._archive.playing)
	Bus.set_value("comms.cue.offset_s", 10.0)
	director._sync_archive()
	assert_true(director._archive.playing)
	Bus.set_value("comms.cue.active", false)
	director._sync_archive()
	assert_false(director._archive.playing)
