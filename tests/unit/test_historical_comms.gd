extends GutTest

const COMMS := preload("res://src/systems/comms.gd")
const CUES := "res://assets/data/missions/gemini_4/audio_cues.csv"
const START_GET := 349209.0  # File 28: 097:00:09
const DURATION := 237.0      # 03:57


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func _scheduler() -> HistoricalComms:
	var comms := COMMS.new()
	comms.load_cues(CUES)
	return comms


func _cue(comms: HistoricalComms, id: String) -> Dictionary:
	for cue in comms.cues:
		if cue["id"] == id:
			return cue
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
	# No binary has been ingested yet; scheduling still works without one.
	assert_false(state["asset_ready"])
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
	assert_eq(state["transcript_page"], 0)
	comms.free()


func test_tick_publishes_current_cue_to_bus() -> void:
	var comms := _scheduler()
	SimClock.get_seconds = START_GET + 42.0
	Bus.set_value("elec.load.uhf.powered", true)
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
	comms.free()
