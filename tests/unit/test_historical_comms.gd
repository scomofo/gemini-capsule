extends GutTest

const COMMS := preload("res://src/systems/comms.gd")
const RECORDINGS := preload("res://src/presentation/mission_recordings.gd")
const CUES := "res://assets/data/missions/gemini_4/audio_cues.csv"
const LINES := "res://assets/data/missions/gemini_4/audio_lines.csv"
const START_GET := 349209.0  # File 28: 097:00:09
const DURATION := 237.0      # 03:57


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _scheduler() -> HistoricalComms:
	var comms := COMMS.new()
	comms.load_cues(CUES)
	comms.load_lines(LINES)
	return comms


func _cue(comms: HistoricalComms, id: String) -> Dictionary:
	for cue in comms.cues:
		if cue["id"] == id:
			return cue
	return {}


func _line(comms: HistoricalComms, id: String) -> Dictionary:
	for exchange in comms.lines:
		if exchange["id"] == id:
			return exchange
	return {}


func test_manifest_contains_only_explicitly_aligned_published_passes() -> void:
	var comms := _scheduler()
	assert_eq(comms.cues.size(), 26)
	assert_eq(comms.cues[0]["id"], "GT4_CRO_01")
	assert_eq(comms.cues[-1]["id"], "GT4_CRO_28")
	assert_true(_cue(comms, "GT4_CRO_12").is_empty(), "JSC replay is not a primary pass cue")
	assert_true(_cue(comms, "GT4_CRO_15").is_empty(), "approximate tape fragment is excluded")
	assert_true(_cue(comms, "GT4_CRO_27").is_empty(), "approximate untranscribed pass is excluded")
	var ids := {}
	var previous_end := -INF
	for cue in comms.cues:
		assert_false(ids.has(cue["id"]), "cue ids must be unique")
		ids[cue["id"]] = true
		assert_gte(float(cue["start_get_s"]), previous_end, "scheduled historical pass windows must not overlap")
		assert_eq(cue["alignment_confidence"], "pass_aligned")
		previous_end = float(cue["end_get_s"])
	comms.free()


func test_line_manifest_is_inside_parent_passes_and_offsets_match_get() -> void:
	var comms := _scheduler()
	assert_eq(comms.lines.size(), 9)
	var ids := {}
	var previous_end := -INF
	for exchange in comms.lines:
		assert_false(ids.has(exchange["id"]), "exchange ids must be unique")
		ids[exchange["id"]] = true
		assert_eq(exchange["alignment_confidence"], "line_aligned")
		var parent := _cue(comms, exchange["parent_pass_id"])
		assert_false(parent.is_empty(), "every exchange must reference a scheduled pass")
		assert_gte(float(exchange["start_get_s"]), float(parent["start_get_s"]))
		assert_lte(float(exchange["end_get_s"]), float(parent["end_get_s"]))
		assert_almost_eq(float(exchange["clip_offset_s"]), float(exchange["start_get_s"]) - float(parent["start_get_s"]), 0.001)
		assert_gte(float(exchange["start_get_s"]), previous_end, "line-aligned exchanges must not overlap")
		previous_end = float(exchange["end_get_s"])
	comms.free()


func test_key_line_offsets_match_three_high_value_passes() -> void:
	var comms := _scheduler()
	assert_almost_eq(float(_line(comms, "GT4_CRO_23_CONFIG")["clip_offset_s"]), 10.0, 1e-9)
	assert_almost_eq(float(_line(comms, "GT4_CRO_26_TRACKING_CONFIG")["clip_offset_s"]), 17.0, 1e-9)
	assert_almost_eq(float(_line(comms, "GT4_CRO_28_CHECKLIST")["clip_offset_s"]), 0.0, 1e-9)
	comms.free()


func test_seed_is_carnarvon_file_28_with_transcript_provenance() -> void:
	var comms := _scheduler()
	var cue := _cue(comms, "GT4_CRO_28")
	assert_false(cue.is_empty())
	assert_eq(cue["source_ref"], "CRO-GT04")
	assert_eq(cue["source_file"], "28_GT4_097-00-09.mp3")
	assert_eq(cue["transcript_ref"], "GT04-TEC")
	assert_eq(cue["transcript_page"], 366)
	assert_eq(cue["alignment_confidence"], "pass_aligned")
	assert_eq(cue["event"], "pre_reentry_times")
	assert_almost_eq(cue["start_get_s"], START_GET, 1e-9)
	assert_almost_eq(cue["duration_s"], DURATION, 1e-9)
	comms.free()


func test_network_eva_pass_uses_network_source_provenance() -> void:
	var comms := _scheduler()
	var cue := _cue(comms, "GT4_NET_03A")
	assert_eq(cue["source_ref"], "CRO-GT04-NET")
	assert_eq(cue["transcript_page"], 40)
	assert_eq(cue["event"], "eva")
	comms.free()


func test_pass_window_has_exact_start_and_end_boundaries() -> void:
	var comms := _scheduler()
	assert_true(comms.cue_at(START_GET - 0.001).is_empty())
	assert_eq(comms.cue_at(START_GET)["id"], "GT4_CRO_28")
	assert_eq(comms.cue_at(START_GET + DURATION - 0.001)["id"], "GT4_CRO_28")
	assert_true(comms.cue_at(START_GET + DURATION).is_empty())
	comms.free()


func test_line_boundaries_are_exact_and_gaps_remain_unlabelled() -> void:
	var comms := _scheduler()
	assert_eq(comms.line_at(349209.0)["id"], "GT4_CRO_28_CHECKLIST")
	assert_eq(comms.line_at(349211.999)["id"], "GT4_CRO_28_CHECKLIST")
	assert_true(comms.line_at(349212.0).is_empty())
	assert_true(comms.line_at(349220.0).is_empty())
	assert_eq(comms.cue_at(349220.0)["id"], "GT4_CRO_28", "pass remains active through an unlabelled exchange gap")
	assert_eq(comms.line_at(349239.0)["id"], "GT4_CRO_28_REENTRY_TIMES")
	comms.free()


func test_radio_power_gates_audibility_but_not_historical_window() -> void:
	var comms := _scheduler()
	var off := comms.evaluate_at(START_GET + 10.0, false)
	assert_true(off["in_window"])
	assert_false(off["audible"])
	assert_eq(off["cue_id"], "GT4_CRO_28")
	var on := comms.evaluate_at(START_GET + 10.0, true)
	assert_true(on["in_window"])
	assert_true(on["audible"])
	assert_eq(on["cue_id"], "GT4_CRO_28")
	comms.free()


func test_late_radio_power_uses_get_derived_clip_offset() -> void:
	var comms := _scheduler()
	var state := comms.evaluate_at(START_GET + 83.25, true)
	assert_almost_eq(state["offset_s"], 83.25, 1e-9)
	assert_eq(state["asset_path"], "res://assets/audio/comms/gemini_4/GT4_CRO_28.ogg")
	assert_true(state["asset_ready"], "first promoted CAPCOM cue resolves to its runtime asset")
	comms.free()


func test_evaluate_at_exposes_verified_line_metadata_only_inside_exchange() -> void:
	var comms := _scheduler()
	var line_state := comms.evaluate_at(349240.0, true)
	assert_eq(line_state["line_id"], "GT4_CRO_28_REENTRY_TIMES")
	assert_eq(line_state["line_event"], "reentry_milestone_times")
	assert_eq(line_state["line_alignment"], "line_aligned")
	var gap_state := comms.evaluate_at(349220.0, true)
	assert_eq(gap_state["cue_id"], "GT4_CRO_28")
	assert_eq(gap_state["line_id"], "")
	assert_eq(gap_state["line_event"], "")
	assert_eq(gap_state["line_alignment"], "")
	comms.free()


func test_outside_pass_clears_provenance_state() -> void:
	var comms := _scheduler()
	var state := comms.evaluate_at(START_GET + DURATION + 1.0, true)
	assert_false(state["in_window"])
	assert_false(state["audible"])
	assert_eq(state["cue_id"], "")
	assert_eq(state["source_ref"], "")
	assert_eq(state["source_file"], "")
	assert_eq(state["alignment"], "")
	assert_eq(state["event"], "")
	assert_eq(state["line_id"], "")
	assert_eq(state["transcript_page"], 0)
	comms.free()


func test_tick_publishes_pass_and_line_metadata_to_bus() -> void:
	var comms := _scheduler()
	SimClock.get_seconds = START_GET + 42.0
	Bus.set_value("elec.load.uhf_1.powered", true)
	comms.tick(SimClock.FIXED_DT)
	assert_true(Bus.get_value("comms.pass.in_window"))
	assert_true(Bus.get_value("comms.cue.active"))
	assert_eq(Bus.get_value("comms.cue.id"), "GT4_CRO_28")
	assert_almost_eq(Bus.get_value("comms.cue.offset_s"), 42.0, 1e-9)
	assert_eq(Bus.get_value("comms.cue.source_ref"), "CRO-GT04")
	assert_eq(Bus.get_value("comms.cue.source_file"), "28_GT4_097-00-09.mp3")
	assert_eq(Bus.get_value("comms.cue.transcript_ref"), "GT04-TEC")
	assert_eq(Bus.get_value("comms.cue.transcript_page"), 366)
	assert_eq(Bus.get_value("comms.cue.alignment"), "pass_aligned")
	assert_eq(Bus.get_value("comms.cue.event"), "pre_reentry_times")
	assert_eq(Bus.get_value("comms.line.id"), "GT4_CRO_28_REENTRY_TIMES")
	assert_eq(Bus.get_value("comms.line.event"), "reentry_milestone_times")
	assert_eq(Bus.get_value("comms.line.alignment"), "line_aligned")
	comms.free()


func test_runtime_carries_historical_comms_and_checkpoint_restores_it() -> void:
	var host := Node.new()
	add_child_autofree(host)
	var rt := SimRuntime.build(host, "res://assets/data/missions/gemini_4/mission.json", false)
	assert_true(rt.systems.has("historical_comms"))
	rt.sequencer.start("orbit_coast")
	SimClock.get_seconds = START_GET + 30.0
	# Power UHF from the source-correct S/C-4 adapter-module section/stack
	# controls. One section is enough for this electrical wiring test.
	for c in ["sect1_pwr", "sect1_cntl", "stack_1a", "stack_1b", "stack_1c"]:
		Bus.set_value("ctl.elec." + c, 1)
	Bus.set_value("ctl.comms.uhf.on", 1)
	SimClock.advance(0.1)
	assert_true(Bus.get_value("comms.pass.in_window"), "File 28 pass at GET 097:00:39")
	assert_true(Bus.get_value("comms.cue.active"), "audible through the powered UHF")
	assert_eq(Bus.get_value("comms.cue.id"), "GT4_CRO_28")
	assert_almost_eq(float(Bus.get_value("comms.cue.offset_s")), 30.1, 0.05)
	var snap := rt.snapshot()
	assert_eq(snap["systems"]["historical_comms"], {})
	var host2 := Node.new()
	add_child_autofree(host2)
	var rt2 := SimRuntime.build(host2, "res://assets/data/missions/gemini_4/mission.json", false)
	rt2.restore(snap)
	assert_eq(Bus.get_value("comms.cue.id"), "GT4_CRO_28")
	assert_almost_eq(float(Bus.get_value("comms.cue.offset_s")), 30.1, 0.05)
	assert_true(Bus.get_value("comms.cue.active"))
	assert_gt(float(Bus.get_value("elec.bus.main.volts", 0.0)), 27.0, "electrical republished on restore")
	assert_true(Bus.has_channel("retro.thrust_n"))
	assert_true(Bus.has_channel("recovery.cd_s"))
	SimClock.advance(0.02)
	assert_almost_eq(float(Bus.get_value("comms.cue.offset_s")), 30.12, 0.05)
	Bus.set_value("ctl.elec.cb.uhf_1", false)
	SimClock.advance(0.1)
	assert_true(Bus.get_value("comms.pass.in_window"))
	assert_false(Bus.get_value("comms.cue.active"))


func test_reel_derived_cues_17_and_23_resolve_to_runtime_assets() -> void:
	var comms := _scheduler()
	for id in ["GT4_CRO_17", "GT4_CRO_23"]:
		var cue := _cue(comms, id)
		var state := comms.evaluate_at(float(cue["start_get_s"]) + 5.0, true)
		assert_eq(state["cue_id"], id)
		assert_eq(state["asset_path"], "res://assets/audio/comms/gemini_4/%s.ogg" % id)
		assert_true(state["asset_ready"], "%s derived from its NASA/JSC reel is playable" % id)
	comms.free()


func test_exact_copy_carnarvon_cues_load_as_mp3() -> void:
	var comms := _scheduler()
	var ready := 0
	for cue in comms.cues:
		var state := comms.evaluate_at(float(cue["start_get_s"]) + 1.0, true)
		if state["asset_ready"]:
			ready += 1
	assert_eq(ready, comms.cues.size(), "every scheduled pass has playable audio")
	var stream = RECORDINGS.stream_for("res://assets/audio/comms/gemini_4/GT4_CRO_01.mp3")
	assert_true(stream is AudioStreamMP3, "Carnarvon exact copies load through the native MP3 loader")
	assert_gt(stream.get_length(), 60.0)
	comms.free()
