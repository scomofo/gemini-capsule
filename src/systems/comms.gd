## Historical mission communications scheduler.
##
## This system schedules archived mission-audio cues against Ground Elapsed
## Time without treating audio as simulation truth. Tracking/network coverage,
## electrical power and radio controls remain independent inputs; audio assets
## may be added later without changing the scheduling contract.
##
## Reads:  elec.load.uhf.powered
## Writes: comms.pass.in_window, comms.cue.active, comms.cue.id,
##         comms.cue.offset_s, comms.cue.asset_ready, comms.cue.source_ref,
##         comms.cue.source_file, comms.cue.transcript_ref,
##         comms.cue.transcript_page, comms.cue.alignment, comms.cue.event
extends Node
class_name HistoricalComms

signal cue_window_entered(cue: Dictionary)
signal cue_window_exited(cue_id: String)
signal cue_audibility_changed(cue_id: String, audible: bool)

const DEFAULT_CUES_PATH := "res://assets/data/missions/gemini_4/audio_cues.csv"
const ALIGNMENTS := ["pass_aligned", "line_aligned", "sample_aligned"]

var cues: Array[Dictionary] = []
var _window_id := ""
var _audible := false


func _ready() -> void:
	if cues.is_empty():
		load_cues(DEFAULT_CUES_PATH)
	SimClock.add_ticker(tick)
	_publish(evaluate_at(SimClock.get_seconds, _radio_powered()))


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func load_cues(path: String) -> void:
	cues.clear()
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var header := f.get_csv_line()
	assert(header.size() >= 10, "bad historical comms cue header")
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.is_empty() or (row.size() == 1 and row[0].strip_edges() == ""):
			continue
		if row[0].strip_edges().begins_with("#"):
			continue
		if row.size() < header.size():
			row.resize(header.size())
		var raw := {}
		for i in range(header.size()):
			raw[header[i].strip_edges()] = row[i].strip_edges()
		var start_get := float(raw["start_get_s"])
		var duration := float(raw["duration_s"])
		var alignment := String(raw["alignment_confidence"])
		assert(String(raw["id"]) != "", "historical comms cue requires an id")
		assert(duration > 0.0, "historical comms cue duration must be positive")
		assert(ALIGNMENTS.has(alignment), "unknown historical comms alignment: " + alignment)
		cues.append({
			"id": String(raw["id"]),
			"start_get_s": start_get,
			"duration_s": duration,
			"end_get_s": start_get + duration,
			"source_ref": String(raw["source_ref"]),
			"source_file": String(raw["source_file"]),
			"transcript_ref": String(raw["transcript_ref"]),
			"transcript_page": int(raw["transcript_page"]),
			"alignment_confidence": alignment,
			"event": String(raw["event"]),
			"asset_path": String(raw["asset_path"]),
		})
	cues.sort_custom(func(a, b): return float(a["start_get_s"]) < float(b["start_get_s"]))


func cue_at(get_s: float) -> Dictionary:
	for cue in cues:
		if get_s >= float(cue["start_get_s"]) and get_s < float(cue["end_get_s"]):
			return cue
	return {}


## Pure state evaluation used by tests and future checkpoint restore.
## If the UHF becomes powered after acquisition, offset_s points to the
## correct point in the historical recording instead of restarting the pass.
func evaluate_at(get_s: float, radio_powered: bool) -> Dictionary:
	var cue := cue_at(get_s)
	if cue.is_empty():
		return _empty_state()
	var asset_path: String = cue["asset_path"]
	return {
		"in_window": true,
		"audible": radio_powered,
		"cue_id": String(cue["id"]),
		"offset_s": clampf(get_s - float(cue["start_get_s"]), 0.0, float(cue["duration_s"])),
		"asset_ready": asset_path != "" and ResourceLoader.exists(asset_path),
		"source_ref": String(cue["source_ref"]),
		"source_file": String(cue["source_file"]),
		"transcript_ref": String(cue["transcript_ref"]),
		"transcript_page": int(cue["transcript_page"]),
		"alignment": String(cue["alignment_confidence"]),
		"event": String(cue["event"]),
	}


func tick(_dt: float) -> void:
	_publish(evaluate_at(SimClock.get_seconds, _radio_powered()))


func _radio_powered() -> bool:
	return bool(Bus.get_value("elec.load.uhf.powered", false))


func _empty_state() -> Dictionary:
	return {
		"in_window": false,
		"audible": false,
		"cue_id": "",
		"offset_s": 0.0,
		"asset_ready": false,
		"source_ref": "",
		"source_file": "",
		"transcript_ref": "",
		"transcript_page": 0,
		"alignment": "",
		"event": "",
	}


func _publish(state: Dictionary) -> void:
	var cue_id: String = state["cue_id"]
	var audible: bool = state["audible"]
	if cue_id != _window_id:
		if _window_id != "":
			cue_window_exited.emit(_window_id)
		_window_id = cue_id
		if cue_id != "":
			var cue := cue_at(SimClock.get_seconds)
			if not cue.is_empty():
				cue_window_entered.emit(cue)
	if audible != _audible:
		if cue_id != "":
			cue_audibility_changed.emit(cue_id, audible)
		_audible = audible
	Bus.set_value("comms.pass.in_window", state["in_window"])
	Bus.set_value("comms.cue.active", audible)
	Bus.set_value("comms.cue.id", cue_id)
	Bus.set_value("comms.cue.offset_s", state["offset_s"])
	Bus.set_value("comms.cue.asset_ready", state["asset_ready"])
	Bus.set_value("comms.cue.source_ref", state["source_ref"])
	Bus.set_value("comms.cue.source_file", state["source_file"])
	Bus.set_value("comms.cue.transcript_ref", state["transcript_ref"])
	Bus.set_value("comms.cue.transcript_page", state["transcript_page"])
	Bus.set_value("comms.cue.alignment", state["alignment"])
	Bus.set_value("comms.cue.event", state["event"])
