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
		var recipe: Dictionary = rows[id].get("fallback_recipe", {})
		assert_eq(recipe.get("origin"), "procedural_estimate", id)
		assert_eq(recipe.get("status"), "user_authorized_estimate", id)
		assert_true(FileAccess.file_exists("res://" + String(recipe.get("provenance_path", ""))), id)
	assert_eq(rows["quindar"]["state"], "synthetic_allowed")
	for id in expected:
		if id != "quindar":
			assert_eq(rows[id]["state"], "blocked_source", id + " starts honestly blocked")
			assert_eq(rows[id]["recording_status"], "source_pending", id)


func test_estimated_recipes_generate_audio_for_every_runtime_key() -> void:
	var director := AUDIO_DIRECTOR.new()
	add_child_autofree(director)
	for id in director._sample_assets:
		var raw: Dictionary = director._sample_assets[id]["fallback_recipe"]
		var recipe: Dictionary = director._fallback_recipe(id)
		# No field may silently fall back to code because the working estimate
		# is incomplete. Exercise generated audio as well as recipe coverage.
		for field in recipe:
			assert_true(raw.has(field), id + "." + field)
		if raw["generator"] == "decaying_tone_noise":
			var wav: AudioStreamWAV = director._synth(id)
			assert_almost_eq(wav.get_length(), float(raw["duration_s"]), 1.0 / 22050.0, id)
			assert_gt(wav.data.size(), 0, id)
			var pcm_energy := 0
			for i in range(64):
				pcm_energy += absi(wav.data.decode_s16(i * 2))
			assert_gt(pcm_energy, 0, id)
		else:
			var energy := 0.0
			var bounded := true
			for i in range(200):
				var value: float = director._layer_sample(recipe, float(i) / 22050.0)
				bounded = bounded and is_finite(value) and absf(value) <= 1.0
				energy += value * value
			assert_true(bounded, id)
			assert_gt(energy, 0.0, id)


func test_one_shot_recipe_controls_pcm_duration_tone_noise_and_decay() -> void:
	var director := AUDIO_DIRECTOR.new()
	add_child_autofree(director)
	var recipe: Dictionary = director._sample_assets["click"]["fallback_recipe"]
	recipe.merge({"duration_s": 0.04, "frequency_hz": 100.0, "noise_mix": 0.0, "decay_time_fraction": 0.5}, true)
	var wav: AudioStreamWAV = director._synth("click")
	assert_eq(wav.data.size(), 882 * 2)
	var sample_index := 55 # Near the first quarter-cycle of 100 Hz.
	var t := float(sample_index) / 22050.0
	var expected := int(sin(TAU * 100.0 * t) * exp(-t / 0.02) * 32767.0)
	assert_almost_eq(wav.data.decode_s16(sample_index * 2), expected, 1)
	recipe["frequency_hz"] = 200.0
	var changed: AudioStreamWAV = director._synth("click")
	assert_lt(absi(changed.data.decode_s16(sample_index * 2)), 327, "Double-frequency tone is within 1% of full scale near its first zero crossing")
	recipe["frequency_hz"] = 100.0
	recipe["decay_time_fraction"] = 0.1
	changed = director._synth("click")
	assert_lt(absi(changed.data.decode_s16(sample_index * 2)), absi(expected))
	recipe["noise_mix"] = 1.0
	director._rng.seed = 4
	changed = director._synth("click")
	assert_ne(changed.data.decode_s16(0), 0, "Noise recipe changes PCM, including the zero-phase first sample")
	recipe["duration_s"] = 0.08
	assert_eq(director._synth("click").data.size(), 1764 * 2)
	assert_null(director._registered_sample("click"), "An estimate never promotes a recording")


func test_continuous_recipes_control_hum_noise_and_breath_modulation() -> void:
	var director := AUDIO_DIRECTOR.new()
	add_child_autofree(director)
	var recipe: Dictionary = director._sample_assets["fan"]["fallback_recipe"]
	recipe.merge({"harmonics": [{"frequency_hz": 100.0, "amplitude": 0.4}], "noise_amplitude": 0.0}, true)
	assert_almost_eq(director._layer_sample(director._fallback_recipe("fan"), 0.0025), 0.4, 0.00001)
	recipe["harmonics"][0]["frequency_hz"] = 200.0
	assert_almost_eq(director._layer_sample(director._fallback_recipe("fan"), 0.0025), 0.0, 0.00001)
	recipe = director._sample_assets["rumble"]["fallback_recipe"]
	recipe["noise_amplitude"] = 0.0
	assert_eq(director._layer_sample(director._fallback_recipe("rumble"), 0.5), 0.0)
	recipe["noise_amplitude"] = 0.8
	director._rng.seed = 4
	assert_ne(director._layer_sample(director._fallback_recipe("rumble"), 0.5), 0.0)
	recipe = director._sample_assets["breath"]["fallback_recipe"]
	recipe["modulation_frequency_hz"] = 1.0
	director._rng.seed = 4
	var inhale: float = director._layer_sample(director._fallback_recipe("breath"), 0.25)
	director._rng.seed = 4
	var pause: float = director._layer_sample(director._fallback_recipe("breath"), 0.75)
	assert_ne(inhale, 0.0)
	assert_almost_eq(pause, 0.0, 0.00001)
	recipe["modulation_depth"] = 0.0
	director._rng.seed = 4
	assert_almost_eq(director._layer_sample(director._fallback_recipe("breath"), 0.75), inhale, 0.00001)


func test_missing_and_invalid_recipes_keep_usable_defaults() -> void:
	var director := AUDIO_DIRECTOR.new()
	add_child_autofree(director)
	director._sample_assets = {}
	director._rng.seed = 4
	var fallback: AudioStreamWAV = director._synth("click")
	assert_almost_eq(fallback.get_length(), 0.03, 1.0 / 22050.0)
	director._sample_assets["click"] = {"fallback_recipe": {"duration_s": NAN, "frequency_hz": "invalid", "noise_mix": -1.0, "decay_time_fraction": 0.0}}
	director._rng.seed = 4
	assert_eq(director._synth("click").data, fallback.data)
	director._sample_assets["click"] = {"fallback_recipe": "invalid"}
	director._rng.seed = 4
	assert_eq(director._synth("click").data, fallback.data)
	director._sample_assets["fan"] = {"fallback_recipe": {"harmonics": ["invalid"], "noise_amplitude": INF}}
	var malformed: Dictionary = director._fallback_recipe("fan")
	director._sample_assets.clear()
	director._rng.seed = 4
	var valid_value: float = director._layer_sample(director._fallback_recipe("fan"), 0.002)
	director._rng.seed = 4
	assert_almost_eq(director._layer_sample(malformed, 0.002), valid_value, 0.00001)


func test_continuous_layers_advance_independently_across_unequal_chunks() -> void:
	var director := AUDIO_DIRECTOR.new()
	add_child_autofree(director)
	director.set_process(false)
	# Expose the production sample clock directly as the generated amplitude.
	# Filling all three layers must not accelerate any layer's time coordinate.
	var clock_sample := func(t): return t
	var sizes := [137, 89, 211]
	var players := [director._rumble, director._fan, director._breath]
	for i in range(players.size()):
		var frames: PackedVector2Array = director._generate_layer_frames(players[i], sizes[i], clock_sample)
		assert_almost_eq(frames[0].x, 1.0 / 22050.0, 0.00000001)
		assert_almost_eq(frames[-1].x, float(sizes[i]) / 22050.0, 0.00000001)
		assert_eq(frames[0].x, frames[0].y)
	# Interleave another complete round, with different lengths and ordering.
	for i in [2, 0, 1]:
		var frames: PackedVector2Array = director._generate_layer_frames(players[i], 73, clock_sample)
		assert_almost_eq(frames[0].x, float(sizes[i] + 1) / 22050.0, 0.00000001)
		assert_almost_eq(frames[-1].x, float(sizes[i] + 73) / 22050.0, 0.00000001)


func test_generated_hum_is_contiguous_and_sample_promotion_clears_clock() -> void:
	var director := AUDIO_DIRECTOR.new()
	add_child_autofree(director)
	director.set_process(false)
	var player: AudioStreamPlayer = director._fan
	var reference := AudioStreamPlayer.new()
	add_child_autofree(reference)
	var tone := func(t): return 0.5 * sin(TAU * 118.0 * t)
	var joined: PackedVector2Array = director._generate_layer_frames(player, 117, tone)
	director._generate_layer_frames(director._breath, 999, tone)
	joined.append_array(director._generate_layer_frames(player, 183, tone))
	assert_eq(joined, director._generate_layer_frames(reference, 300, tone), "Chunked hum equals uninterrupted synthesis")
	director._setup_continuous_layer(player, "fan")
	assert_eq(player.get_meta(director.GENERATED_FRAMES_META), 0, "New generator starts its own clock")
	director._generate_layer_frames(player, 200, tone)
	director._sample_assets["fan"]["state"] = "runtime_ready"
	director._sample_assets["fan"]["asset_path"] = archive_clip
	director._setup_continuous_layer(player, "fan")
	assert_false(player.has_meta(director.GENERATED_FRAMES_META), "Promoted sample does not retain procedural state")
	assert_false(player.stream is AudioStreamGenerator)
	director._fill(player, 0.35, tone)
	assert_false(player.has_meta(director.GENERATED_FRAMES_META), "Sample gain updates never create a generator clock")


func test_uningested_historical_cue_exposes_empty_runtime_asset_path() -> void:
	# Every scheduled cue is now promoted, so an uningested one is a fixture.
	var path := "user://uningested_cue_fixture.csv"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_line("id,start_get_s,duration_s,source_ref,source_file,transcript_ref,transcript_page,alignment_confidence,event,audio_source_ref,audio_source_file,derivation_manifest,asset_path")
	f.store_line("GT4_FIXTURE_UNINGESTED,1000,60,CRO-GT04,fixture.mp3,GT04-TEC,1,pass_aligned,comms,,,,")
	f.close()
	var comms: HistoricalComms = HISTORICAL_COMMS.new()
	comms.load_cues(path)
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


func test_bundled_recording_decodes_and_has_the_promoted_duration() -> void:
	var stream: AudioStream = AUDIO_DIRECTOR.RECORDINGS.stream_for(AUDIO_DIRECTOR.RECORDINGS.SAMPLE_PATH)
	assert_not_null(stream, "the distributable must contain speech, not an LFS pointer")
	if stream != null:
		assert_almost_eq(stream.get_length(), 237.0, 0.1)


func test_missing_lfs_payload_is_never_advertised_as_playable() -> void:
	var path := "user://missing-recording-%s.ogg" % Time.get_ticks_usec()
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("version https://git-lfs.github.com/spec/v1\noid sha256:missing\nsize 1000\n")
	f.close()
	assert_null(AUDIO_DIRECTOR.RECORDINGS.stream_for(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_archive_preview_plays_real_speech_without_changing_flight_or_radio() -> void:
	var director := AUDIO_DIRECTOR.new()
	add_child_autofree(director)
	SimClock.manual = true
	SimClock.get_seconds = -10.0
	Bus.set_value("elec.load.uhf_1.powered", false)
	var epoch := Bus.command_epoch
	director.toggle_archive_preview()
	assert_true(director._preview.playing)
	assert_true(Bus.get_value("audio.archive.preview", false))
	assert_eq(SimClock.get_seconds, -10.0)
	assert_eq(Bus.command_epoch, epoch)
	assert_false(Bus.get_value("elec.load.uhf_1.powered"))
	assert_eq(director._preview.pitch_scale, 1.0)
	director.toggle_archive_preview()
	assert_false(director._preview.playing)
	assert_false(Bus.get_value("audio.archive.preview", true))


func test_preview_suppresses_overlapping_speech_and_rejoins_live_get_on_finish() -> void:
	var director := _archive_director()
	director.toggle_archive_preview()
	director._sync_archive()
	assert_false(director._archive.playing)
	Bus.set_value("comms.cue.offset_s", 65.0)
	director._preview.finished.emit()
	director._sync_archive()
	assert_false(Bus.get_value("audio.archive.preview", true))
	assert_true(director._archive.playing)
	assert_almost_eq(director._archive.get_playback_position(), 65.0, 0.25)


func _action_director() -> Node:
	var director := AUDIO_DIRECTOR.new()
	add_child_autofree(director)
	director.enabled = true
	director.set_process(false)
	director.listen_for_actions = true
	Bus.set_value("elec.load.uhf_1.powered", true)
	return director


func test_action_clips_are_individual_playable_excerpts_of_indexed_exchanges() -> void:
	var director := _action_director()
	var history := HISTORICAL_COMMS.new()
	autofree(history)
	history.load_cues(CUES)
	history.load_lines(HISTORICAL_COMMS.DEFAULT_LINES_PATH)
	var ids := []
	for line in history.lines:
		ids.append(line.id)
	assert_eq(director.action_clips.size(), 9)
	var epoch := Bus.command_epoch
	for index in director.action_clips.size():
		var clip: Dictionary = director.action_clips[index]
		assert_has(ids, clip.id)
		ids.erase(clip.id)
		director.toggle_action_clip(index)
		assert_true(director._action.playing, clip.title)
		assert_eq(director.action_title, clip.title)
		assert_almost_eq(director._action.stream.get_length(), clip.end_s - clip.start_s, 0.1, clip.file)
		director._action.finished.emit()
		assert_eq(director.action_title, "")
	assert_eq(ids.size(), 0)
	assert_eq(Bus.command_epoch, epoch)


func test_clips_follow_accepted_effects_and_normal_separations_only() -> void:
	var director := _action_director()
	Bus.set_value("ctl.comp.on", 1)
	Bus.set_value("ctl.timer.start", true)
	Bus.set_value("prop.thruster.oams_9.on", true)
	Bus.set_value("mission.phase", "launch_shutdown")
	Bus.set_value("mission.event.sep_equip", true)
	Bus.set_value("mission.phase", "abort_retrofire")
	Bus.set_value("mission.event.sep_retro", true)
	assert_false(director._action.playing, "unpowered presses, a single valve and abort history")
	Bus.set_value("elec.load.computer.powered", true)
	assert_eq(director.action_title, "Computer power check")
	Bus.set_value("time.event_timer_running", true)
	assert_eq(director.action_title, "Event timer and entry data")
	Bus.set_value("prop.thruster.oams_10.on", true)
	assert_eq(director.action_title, "Check thrusters 9 and 10")
	Bus.set_value("mission.event.sep_equip", false)
	Bus.set_value("mission.phase", "retro_prep")
	Bus.set_value("mission.event.sep_equip", true)
	assert_eq(director.action_title, "Pre-retro checklist complete")
	Bus.set_value("mission.event.sep_retro", false)
	Bus.set_value("mission.phase", "retrofire")
	Bus.set_value("mission.event.sep_retro", true)
	assert_eq(director.action_title, "Blackout and landing times")
	director.toggle_action_audio()
	assert_false(director._action.playing)
	Bus.set_value("ctl.comms.ant_sel", 1)
	assert_false(director._action.playing)


func test_automatic_clips_obey_radio_blackout_clock_and_restore() -> void:
	var director := _action_director()
	Bus.set_value("elec.load.uhf_1.powered", false)
	Bus.set_value("ctl.comms.ant_sel", 1)
	Bus.set_value("elec.load.uhf_2.powered", true)
	Bus.set_value("time.event_timer_running", true)
	assert_false(director._action.playing, "no late action on radio power or automatic timer start")
	Bus.set_value("ctl.comms.beacon.c_rnty", 1)
	assert_eq(director.action_title, "Reentry beacon and antenna")
	SimClock.paused = true
	director._sync_archive()
	assert_true(director._action.stream_paused, "pause the current clip")
	SimClock.paused = false
	director._sync_archive()
	assert_false(director._action.stream_paused, "resume after pause")
	Bus.set_value("aero.blackout", true)
	director._sync_archive()
	assert_false(director._action.playing, "stop at blackout onset")
	Bus.set_value("ctl.comms.ant_sel", 0)
	Bus.set_value("ctl.comms.ant_sel", 1)
	assert_false(director._action.playing, "stay muted in blackout")
	Bus.set_value("aero.blackout", false)
	director.listen_for_actions = false
	Bus.set_value("ctl.comp.on", 1)
	Bus.set_value("elec.load.computer.powered", true)
	assert_false(director._action.playing, "checkpoint publication is silent")
	director.flight_restored()
	director.listen_for_actions = true
	assert_false(director._action.playing, "silent on restore")
	Bus.set_value("ctl.comms.ant_sel", 0)
	Bus.set_value("ctl.comms.ant_sel", 1)
	assert_true(director._action.playing, "new input after restore")
	SimClock.rate = 10.0
	director._sync_archive()
	assert_false(director._action.playing, "no speech while accelerated")


func test_radio_loss_and_an_incoming_pass_preempt_automatic_clips() -> void:
	var director := _action_director()
	Bus.set_value("ctl.comms.ant_sel", 1)
	assert_true(director._action.playing)
	Bus.set_value("elec.load.uhf_1.powered", false)
	director._sync_archive()
	assert_eq(director.action_title, "")
	Bus.set_value("elec.load.uhf_1.powered", true)
	Bus.set_value("ctl.comms.beacon.c_rnty", 1)
	assert_true(director._action.playing)
	Bus.set_value("comms.cue.asset_ready", true)
	Bus.set_value("comms.cue.asset_path", archive_clip)
	Bus.set_value("comms.cue.id", "GT4_CRO_28")
	Bus.set_value("comms.cue.active", true)
	director._sync_archive()
	assert_false(director._action.playing)
	assert_true(director._archive.playing)


func test_manual_clips_and_preview_take_priority_and_rejoin_current_pass() -> void:
	var director := _archive_director()
	director.listen_for_actions = true
	Bus.set_value("elec.load.uhf_2.powered", true)
	Bus.set_value("ctl.comms.ant_sel", 1)
	assert_true(director._archive.playing)
	assert_false(director._action.playing)
	director.toggle_action_clip(0)
	director._sync_archive()
	assert_false(director._archive.playing)
	assert_true(director._action.playing)
	director.toggle_archive_preview()
	assert_false(director._action.playing)
	assert_true(director._preview.playing)
	director.toggle_action_clip(1)
	assert_false(director._preview.playing)
	assert_false(Bus.get_value("audio.archive.preview"))
	Bus.set_value("comms.cue.offset_s", 72.0)
	director._action.finished.emit()
	director._sync_archive()
	assert_true(director._archive.playing)
	assert_almost_eq(director._archive.get_playback_position(), 72.0, 0.25)
