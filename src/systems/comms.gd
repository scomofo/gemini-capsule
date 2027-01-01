## Historical mission communications scheduler.
##
## Schedules archived mission-audio passes and selected transcript-aligned
## exchanges against Ground Elapsed Time without treating recordings as
## simulation truth. Network coverage, electrical power and radio controls
## remain independent inputs; source audio can be ingested later without
## changing this scheduling contract.
##
## Reads:  elec.load.uhf_{1,2}.powered
## Writes: comms.pass.in_window, comms.cue.active, comms.cue.id,
##         comms.cue.offset_s, comms.cue.asset_ready, comms.cue.asset_path,
##         comms.cue.source_ref, comms.cue.source_file,
##         comms.cue.transcript_ref, comms.cue.transcript_page,
##         comms.cue.alignment, comms.cue.event,
##         comms.line.id, comms.line.event, comms.line.alignment
extends Node
class_name HistoricalComms

signal cue_window_entered(cue: Dictionary)
signal cue_window_exited(cue_id: String)
signal cue_audibility_changed(cue_id: String, audible: bool)

const DEFAULT_CUES_PATH := "res://assets/data/missions/gemini_4/audio_cues.csv"
const DEFAULT_LINES_PATH := "res://assets/data/missions/gemini_4/audio_lines.csv"
const RECORDINGS := preload("res://src/presentation/mission_recordings.gd")
const ALIGNMENTS := ["pass_aligned", "line_aligned", "sample_aligned"]

var cues: Array[Dictionary] = []
var lines: Array[Dictionary] = []
var _window_id := ""
var _audible := false


func _ready() -> void:
	if cues.is_empty():
		load_cues(DEFAULT_CUES_PATH)
	if lines.is_empty():
		load_lines(DEFAULT_LINES_PATH)
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)
	_publish(evaluate_at(SimClock.get_seconds, _radio_powered()))


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


## Snapshot contract (ARCHITECTURE.md §11): the scheduler holds no truth,
## everything is derived from GET and radio power, so a checkpoint carries
## nothing and a restore only re-arms the edge detection.
func snapshot() -> Dictionary:
	return {}


func restore(_d: Dictionary) -> void:
	_window_id = ""
	_audible = false


## Republish the derived state for the current GET (restore phase 2).
func publish_state() -> void:
	_publish(evaluate_at(SimClock.get_seconds, _radio_powered()))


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


func load_lines(path: String) -> void:
	lines.clear()
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var header := f.get_csv_line()
	assert(header.size() >= 10, "bad historical comms line header")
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
		var exchange_id := String(raw["id"])
		var parent_id := String(raw["parent_pass_id"])
		var start_get := float(raw["start_get_s"])
		var end_get := float(raw["end_get_s"])
		var clip_offset := float(raw["clip_offset_s"])
		var alignment := String(raw["alignment_confidence"])
		var parent := cue_by_id(parent_id)
		assert(exchange_id != "", "historical comms line requires an id")
		assert(not parent.is_empty(), "historical comms line has unknown parent pass: " + parent_id)
		assert(end_get > start_get, "historical comms line must have positive duration")
		assert(alignment == "line_aligned" or alignment == "sample_aligned", "exchange must be line- or sample-aligned")
		assert(start_get >= float(parent["start_get_s"]) and end_get <= float(parent["end_get_s"]), "exchange lies outside parent pass: " + exchange_id)
		assert(absf(clip_offset - (start_get - float(parent["start_get_s"]))) < 0.001, "exchange clip offset disagrees with GET: " + exchange_id)
		lines.append({
			"id": exchange_id,
			"parent_pass_id": parent_id,
			"start_get_s": start_get,
			"end_get_s": end_get,
			"clip_offset_s": clip_offset,
			"transcript_ref": String(raw["transcript_ref"]),
			"transcript_page": int(raw["transcript_page"]),
			"alignment_confidence": alignment,
			"event": String(raw["event"]),
			"summary": String(raw["summary"]),
		})
	lines.sort_custom(func(a, b): return float(a["start_get_s"]) < float(b["start_get_s"]))


func cue_by_id(cue_id: String) -> Dictionary:
	for cue in cues:
		if String(cue["id"]) == cue_id:
			return cue
	return {}


func cue_at(get_s: float) -> Dictionary:
	for cue in cues:
		if get_s >= float(cue["start_get_s"]) and get_s < float(cue["end_get_s"]):
			return cue
	return {}


func line_at(get_s: float) -> Dictionary:
	for exchange in lines:
		if get_s >= float(exchange["start_get_s"]) and get_s < float(exchange["end_get_s"]):
			return exchange
	return {}


## Pure state evaluation used by tests and future checkpoint restore.
## If the UHF becomes powered after acquisition, offset_s points to the
## correct point in the historical recording instead of restarting the pass.
func evaluate_at(get_s: float, radio_powered: bool) -> Dictionary:
	var cue := cue_at(get_s)
	if cue.is_empty():
		return _empty_state()
	var asset_path: String = cue["asset_path"]
	var exchange := line_at(get_s)
	return {
		"in_window": true,
		"audible": radio_powered,
		"cue_id": String(cue["id"]),
		"offset_s": clampf(get_s - float(cue["start_get_s"]), 0.0, float(cue["duration_s"])),
		"asset_ready": RECORDINGS.stream_for(asset_path) != null,
		"asset_path": asset_path,
		"source_ref": String(cue["source_ref"]),
		"source_file": String(cue["source_file"]),
		"transcript_ref": String(cue["transcript_ref"]),
		"transcript_page": int(cue["transcript_page"]),
		"alignment": String(cue["alignment_confidence"]),
		"event": String(cue["event"]),
		"line_id": "" if exchange.is_empty() else String(exchange["id"]),
		"line_event": "" if exchange.is_empty() else String(exchange["event"]),
		"line_alignment": "" if exchange.is_empty() else String(exchange["alignment_confidence"]),
	}


func tick(_dt: float) -> void:
	_publish(evaluate_at(SimClock.get_seconds, _radio_powered()))


func _radio_powered() -> bool:
	return receiver_available()


static func receiver_available(default_one := false) -> bool:
	return (not FaultInjection.engaged("uhf_1_loss") and bool(Bus.get_value("elec.load.uhf_1.powered", default_one))) \
			or bool(Bus.get_value("elec.load.uhf_2.powered", false))


func _empty_state() -> Dictionary:
	return {
		"in_window": false,
		"audible": false,
		"cue_id": "",
		"offset_s": 0.0,
		"asset_ready": false,
		"asset_path": "",
		"source_ref": "",
		"source_file": "",
		"transcript_ref": "",
		"transcript_page": 0,
		"alignment": "",
		"event": "",
		"line_id": "",
		"line_event": "",
		"line_alignment": "",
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
	# Publish cue identity/resource metadata before `active` so presentation
	# listeners see one coherent historical-audio state at the audibility edge.
	Bus.set_value("comms.cue.id", cue_id)
	Bus.set_value("comms.cue.offset_s", state["offset_s"])
	Bus.set_value("comms.cue.asset_ready", state["asset_ready"])
	Bus.set_value("comms.cue.asset_path", state["asset_path"])
	Bus.set_value("comms.cue.source_ref", state["source_ref"])
	Bus.set_value("comms.cue.source_file", state["source_file"])
	Bus.set_value("comms.cue.transcript_ref", state["transcript_ref"])
	Bus.set_value("comms.cue.transcript_page", state["transcript_page"])
	Bus.set_value("comms.cue.alignment", state["alignment"])
	Bus.set_value("comms.cue.event", state["event"])
	Bus.set_value("comms.line.id", state["line_id"])
	Bus.set_value("comms.line.event", state["line_event"])
	Bus.set_value("comms.line.alignment", state["line_alignment"])
	Bus.set_value("comms.cue.active", audible)
