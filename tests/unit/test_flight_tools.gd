extends GutTest

const REPORT := preload("res://src/mission/flight_report.gd")
const SYSTEMS := preload("res://src/presentation/systems_diagram.gd")
const DIRECTOR := preload("res://src/presentation/audio_director.gd")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true


func test_captioned_clips_and_replay_use_audio_position_without_flying_the_ship() -> void:
	var audio := DIRECTOR.new()
	add_child_autofree(audio)
	var epoch := Bus.command_epoch
	assert_false(audio.can_replay())
	var radio := preload("res://src/systems/comms.gd").new()
	autofree(radio)
	radio.load_cues(radio.DEFAULT_CUES_PATH)
	assert_eq(radio.cues.size(), 26)
	for cue in radio.cues:
		var cues: Array = audio._captions.get(cue.id, [])
		assert_false(cues.is_empty(), cue.id)
		if not cues.is_empty():
			assert_lte(float(cues.back()[1]), float(cue.duration_s), cue.id)
	for key in audio._captions:
		if key == "source":
			continue
		var ends := -1.0
		for line in audio._captions[key]:
			assert_gte(line[0], ends)
			assert_gt(line[1], line[0])
			assert_string_contains(audio._caption_at(key, (line[0] + line[1]) / 2), line[3])
			ends = line[1]
	for clip in audio.action_clips:
		var lines: Array = audio._captions[clip.pass_id]
		var has_speech := false
		for line in lines:
			if line[0] >= clip.start_s and line[1] <= clip.end_s:
				has_speech = true
		assert_true(has_speech, clip.id)
	assert_string_contains(audio._caption_at("GT4_CRO_03", 75.5), "GO for EVA")
	assert_eq(audio._caption_at("GT4_CRO_03", 58), "")
	assert_string_contains(audio._caption_at("GT4_CRO_28", 38), "Begin blackout")
	assert_string_contains(audio._caption_at("GT4_CRO_23", 54), "Gemini 4")
	assert_eq(audio._caption_at("GT4_CRO_28", 190), "")
	audio.toggle_action_clip(0)
	assert_string_contains(audio.subtitle_text(), "CAPCOM")
	audio.subtitles_enabled = false
	assert_eq(audio.subtitle_text(), "")
	audio.toggle_action_clip(0)
	assert_true(audio.can_replay())
	audio.replay_last()
	assert_true(audio._action.playing)
	assert_eq(audio.action_title, "Computer power check")
	audio._action.finished.emit()
	audio._remember_pass("GT4_CRO_28", audio.preview_path, 39.0)
	audio.replay_last()
	assert_eq(audio.action_title, "Blackout and landing times")
	audio.flight_restored()
	assert_false(audio.can_replay())
	audio.listen_for_actions = true
	Bus.set_value("comms.capcom.text", "Radio check")
	Bus.set_value("comms.capcom.get_s", 10.0)
	audio._message_until = 0
	assert_false(audio.can_replay())
	audio.replay_last()
	assert_false(audio.subtitles_enabled)
	assert_eq(audio.subtitle_text(), "")
	audio.subtitles_enabled = true
	assert_eq(audio.subtitle_text(), "")
	assert_true(audio.can_replay())
	audio.replay_last()
	assert_string_contains(audio.subtitle_text(), "Radio check")
	assert_eq(Bus.command_epoch, epoch)
	assert_eq(SimClock.get_seconds, 0.0)


func test_replay_retains_speech_in_gaps_and_follows_seeks() -> void:
	var audio := DIRECTOR.new()
	add_child_autofree(audio)
	var epoch := Bus.command_epoch
	audio._remember_pass("GT4_CRO_28", audio.preview_path, 135.0)
	audio._remember_pass("GT4_CRO_28", audio.preview_path, 190.0)
	audio.replay_last()
	assert_eq(audio._current_action.id, "GT4_CRO_28_THRUSTER_CHECK")
	audio._action.finished.emit()
	audio._remember_pass("GT4_CRO_28", audio.preview_path, 215.0)
	assert_eq(audio._last_call.from_s, 198.0)
	assert_eq(audio._last_call.until_s, 202.5)
	audio._remember_pass("GT4_CRO_28", audio.preview_path, 20.0)
	assert_eq(audio._last_call.until_s, 19.0)
	assert_gte(audio._last_call.from_s, 7.0)
	audio._remember_pass("GT4_CRO_28", audio.preview_path, 2.3)
	assert_eq(audio._last_call.id, "GT4_CRO_28_CHECKLIST")
	audio._remember_pass("UNKNOWN", audio.preview_path, 30.0)
	assert_eq(audio._last_call.from_s, 18.0)
	assert_eq(audio._last_call.until_s, 30.0)
	assert_eq(Bus.command_epoch, epoch)
	assert_eq(SimClock.get_seconds, 0.0)


func test_pass_replay_uses_the_full_network_id_and_original_audio_offset() -> void:
	var audio := DIRECTOR.new()
	add_child_autofree(audio)
	var path := "res://assets/audio/comms/gemini_4/GT4_NET_03A.mp3"
	audio._remember_pass("GT4_NET_03A", path, 70.0)
	audio.replay_last()
	assert_eq(audio._current_action.pass_id, "GT4_NET_03A")
	assert_eq(audio._current_action.from_s, 35.23)
	assert_eq(audio._current_action.until_s, 38.02)
	assert_string_contains(audio.subtitle_text(), "Hawaii")
	assert_eq(SimClock.get_seconds, 0.0)


func test_live_diagrams_follow_feed_changes_without_control_writes() -> void:
	Bus.set_value("elec.bus.main.volts", 24.5)
	Bus.set_value("elec.load.uhf_1.powered", true)
	Bus.set_value("ecs.o2.high_rate_open", true)
	Bus.set_value("prop.rcs_b.qty_kg", 12.6)
	var epoch := Bus.command_epoch
	assert_string_contains(SYSTEMS.rows(0)[1][0][1], "24.5 V")
	assert_eq(SYSTEMS.rows(0)[2][1][1], "Powered")
	Bus.set_value("elec.load.uhf_1.powered", false)
	assert_eq(SYSTEMS.rows(0)[2][1][1], "Off")
	assert_eq(SYSTEMS.rows(1)[1][0][1], "Open")
	assert_eq(SYSTEMS.rows(2)[0][2][1], "12.6 kg")
	assert_eq(Bus.command_epoch, epoch)


func test_report_compares_flight_to_the_historical_record_and_handles_dateline() -> void:
	var target := {"lat_deg": 0.0, "lon_deg": 179.5}
	assert_almost_eq(REPORT.range_km(0.0, -179.5, target), 111.3, 0.5)
	assert_eq(REPORT.range_km(0.0, 179.5, target), 0.0)
	var rt := SimRuntime.build(self, "", false)
	rt.attach_training(self)
	for node in [rt.dynamics, rt.sequencer] + rt.systems.values() + rt.displays.values():
		autofree(node)
	rt.sequencer.start("orbit_coast")
	assert_string_contains(REPORT.timeline(rt), "Practice orbit start")
	Bus.set_value("dyn.accel_g", 6.1)
	rt.systems.flight_evaluation.tick(0.02)
	rt.sequencer.fired.merge({"retro_1": 400.0, "sep_retro": 445.0, "splashdown": 1900.0})
	Bus.set_value("dyn.lat_deg", rt.mission.data.landing_target.lat_deg)
	Bus.set_value("dyn.lon_deg", rt.mission.data.landing_target.lon_deg)
	var report := REPORT.debrief(rt, ["Try again"], 1.25)
	for label in ["6.10 g", "1.25°", "Try again", "0.0 km", "97:56:12", "46.3 s"]:
		assert_string_contains(report, label)
	Bus.set_value("mission.event.splashdown", true)
	Bus.set_value("dyn.accel_g", 9.2)
	rt.systems.flight_evaluation.tick(30.0)
	assert_eq(REPORT.debrief(rt, ["Try again"], 1.25), report, "Reading the report must not change the result")


func test_real_flight_autosave_retry_manual_bookmark_and_surprise_drill() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	var path := "user://flight-tools-test-%d.json" % Time.get_ticks_usec()
	main._checkpoint_path = path
	add_child_autofree(main)
	var tools: Node = main._flight
	var guide: Node = main._guide
	main._menu.comfort.mode = "assisted"
	main._menu.comfort.update_from_bus()
	main._update_messages(13)
	assert_false(main._help.visible)
	tools.show_help()
	main._update_messages(0)
	assert_true(main._help.visible)
	guide.show_view("systems")
	var epoch := Bus.command_epoch
	for i in 3:
		for row in SYSTEMS.rows(i):
			for component in row:
				if not component[3].is_empty():
					assert_true(main._controls.has(component[3]), component[3])
	guide._diagram.locate.emit("MainBatt1")
	assert_eq(guide._reader_id, "MainBatt1")
	assert_eq(Bus.command_epoch, epoch)
	guide.show_view("checklist")
	SimClock.advance(SimClock.FIXED_DT)
	guide.acknowledge()
	var saved_step: int = guide.assist.step
	assert_true(tools.save(path))
	var saved := FileAccess.get_file_as_string(path)
	guide.select_index(5)
	main._controls.RetroPowerArm.set_position_index(1)
	SimClock.advance(SimClock.FIXED_DT)
	assert_true(tools.can_retry())
	assert_string_contains(tools.retry_label(), "Retro preparation")
	assert_eq(FileAccess.get_file_as_string(path), saved)
	var when := SimClock.get_seconds
	SimClock.advance(0.2)
	tools.retry()
	assert_almost_eq(SimClock.get_seconds, when, 0.0001)
	assert_eq(guide.selected_index, 5)
	assert_true(main._load_flight(path))
	assert_eq(guide.assist.step, saved_step)
	assert_eq(guide.selected_index, 0)
	tools.toggle_surprise()
	assert_gt(tools._surprise_at, SimClock.get_seconds)
	tools.toggle_surprise()
	assert_lt(tools._surprise_at, 0.0)
	assert_eq(Bus.get_value("sim.faults.count"), 0)
	tools.toggle_surprise()
	var armed_path := path + ".armed"
	var armed_at: float = tools._surprise_at
	assert_true(tools.save(armed_path))
	tools.toggle_surprise()
	assert_true(main._load_flight(armed_path))
	assert_almost_eq(tools._surprise_at, armed_at, 0.0001)
	# Choose the thruster drill reproducibly without depending on a
	# particular engine version's random sequence.
	var rng: RandomNumberGenerator = tools._random
	for seed_value in range(1, 100):
		rng.seed = seed_value
		if rng.randi_range(0, 2) == 0:
			rng.seed = seed_value
			break
	tools._surprise_at = SimClock.get_seconds
	SimClock.advance(SimClock.FIXED_DT)
	assert_eq(Bus.get_value("sim.faults.count"), 1)
	assert_true(guide.assist.proc.training)
	assert_eq(tools._drill, "oams_thruster_runaway")
	assert_eq(SimClock.rate, 1.0)
	SimClock.advance(2.1)
	main._controls.AttControl.set_position_index(2) # DIRECT
	SimClock.advance(SimClock.FIXED_DT)
	assert_true(guide.assist.can_acknowledge())
	guide.acknowledge()
	SimClock.advance(SimClock.FIXED_DT)
	assert_eq(guide.assist.current().target, "AttControl")
	var recovery_step: int = guide.assist.step
	tools.toggle_surprise()
	assert_eq(guide.assist.step, recovery_step)
	guide.select_index(0)
	SimClock.advance(SimClock.FIXED_DT)
	assert_eq(tools.surprise_label(), "Resume emergency drill")
	tools.toggle_surprise()
	assert_eq(guide.assist.step, recovery_step, "Keep the recovery step after fault clearance")
	main._controls.AttControl.set_position_index(1) # RATE CMD
	SimClock.advance(SimClock.FIXED_DT)
	assert_eq(tools._drill, "")
	assert_eq(guide.selected_index, 0)
	assert_eq(guide.assist.step, saved_step)
	assert_string_contains(tools.debrief(), "Last fault resolved")
	assert_true(main._load_flight(path))
	assert_eq(Bus.get_value("sim.faults.count"), 0)
	assert_eq(guide.selected_index, 0)
	for file in [path, armed_path, tools._path("retro_prep")]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	await get_tree().process_frame # Flush the main scene's queued UI replacements.
