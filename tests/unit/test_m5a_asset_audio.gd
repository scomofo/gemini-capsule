extends GutTest

const AUDIO_DIRECTOR := preload("res://src/presentation/audio_director.gd")
const HISTORICAL_COMMS := preload("res://src/systems/comms.gd")
const REGISTRY := "res://assets/data/presentation/audio_assets.json"
const CUES := "res://assets/data/missions/gemini_4/audio_cues.csv"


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
