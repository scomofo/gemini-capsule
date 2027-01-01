## Locally generated record files sit beside the active manual save.
## Their compact headers allow listing prior attempts without loading traces.
extends RefCounted

const TAPE := preload("res://src/operations/recording/flight_tape.gd")
const SIGNATURE := "gemini.flight_record.1"
const HISTORY := 8
var prefix: String
var catalog := []
var best := {}


func _init(checkpoint_path: String) -> void:
	prefix = checkpoint_path + ".recorder-"
	refresh()


func _path(id: String) -> String:
	return prefix + id + ".gfr"


func _valid_id(id: String) -> bool:
	return id.length() == 20 and id.is_valid_int() and not id.begins_with("-") and not id.begins_with("+")


func _header(data: Dictionary) -> Dictionary:
	var summary := {"format": SIGNATURE}
	for key in ["id", "date", "origin", "landed", "score", "duration", "peak", "rejected"]:
		summary[key] = data[key]
	return summary


func _valid_header(entry: Variant, id: String) -> bool:
	if not entry is Dictionary or entry.get("format") != SIGNATURE or entry.get("id") != id:
		return false
	if not entry.get("origin") is String or not entry.get("date") is String or not entry.get("landed") is bool:
		return false
	for key in ["score", "duration", "peak", "rejected"]:
		if not _number(entry.get(key)):
			return false
	return entry.duration >= 0


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


func refresh() -> void:
	catalog.clear()
	best.clear()
	var dir := DirAccess.open(prefix.get_base_dir())
	if dir == null:
		return
	for name in dir.get_files():
		if not name.begins_with(prefix.get_file()) or not name.ends_with(".gfr"):
			continue
		var id := name.trim_prefix(prefix.get_file()).trim_suffix(".gfr")
		if not _valid_id(id):
			continue
		var f := FileAccess.open_compressed(_path(id), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if not f:
			continue
		var meta = f.get_var(false)
		if _valid_header(meta, id):
			catalog.append(meta)
			if meta.landed and (not best.has(meta.origin) or meta.score > best[meta.origin].score):
				best[meta.origin] = meta
	catalog.sort_custom(func(a, b): return a.id > b.id)


func save(data: Dictionary) -> bool:
	if not _valid_id(data.id):
		return false
	var path := _path(data.id)
	var f := FileAccess.open_compressed(path + ".tmp", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	f.store_var(_header(data), false)
	f.store_var(data, false)
	var ok := f.get_error() == OK
	f.close()
	if not ok or DirAccess.rename_absolute(path + ".tmp", path) != OK:
		return false
	refresh()
	for entry in catalog.slice(HISTORY):
		# Retain a completed personal best separately for each starting phase.
		if entry.id != best.get(entry.origin, {}).get("id") and DirAccess.remove_absolute(_path(entry.id)) == OK:
			catalog.erase(entry)
	return true


func read(id: String) -> Dictionary:
	if not _valid_id(id):
		return {}
	var f := FileAccess.open_compressed(_path(id), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null or not _valid_header(f.get_var(false), id):
		return {}
	var record = f.get_var(false)
	if not record is Dictionary or not record.has_all(["id", "date", "origin", "duration", "landed", "score", "peak", "rejected"]):
		return {}
	if not _valid_header(_header(record), id) or not record.get("samples") is Array or record.samples.is_empty() \
			or not record.get("events") is Array or not record.get("issues") is Array or not record.get("retries") is Dictionary \
			or not record.get("omitted") is int:
		return {}
	var last := -1.0
	for row in record.samples:
		if not row is Array or row.size() != 7 or not row[TAPE.PHASE] is String:
			return {}
		for n in [TAPE.TIME, TAPE.GET, TAPE.ALTITUDE, TAPE.SPEED, TAPE.LOAD, TAPE.FUEL]:
			if not _number(row[n]):
				return {}
		if row[TAPE.TIME] < last:
			return {}
		last = row[TAPE.TIME]
	last = -1.0
	for e in record.events:
		if not e is Dictionary or not e.has("value") or not _number(e.get("time")) or not _number(e.get("get_s")) \
				or not e.get("text") is String or not e.get("phase") is String or not e.get("kind") is String \
				or not e.get("channel") is String or e.time < last:
			return {}
		last = e.time
	for index in record.issues:
		if not index is int or index < record.omitted or index - record.omitted >= record.events.size():
			return {}
	return record


## Each command retains both the raw input value and a human-readable text
## field. Time columns distinguish the pad clock reset from elapsed time.
func export_csv(data: Dictionary) -> String:
	var path: String = prefix + data.id + ".csv"
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_csv_line(["elapsed_s", "get_s", "phase", "kind", "channel", "value", "description",
			"altitude_m", "speed_mps", "acceleration_g", "oams_and_rcs_kg", "landing_score", "rejections"])
	var i := 0
	var j := 0
	while i < data.samples.size() or j < data.events.size():
		if j >= data.events.size() or (i < data.samples.size() and data.samples[i][TAPE.TIME] <= data.events[j].time):
			var row: Array = data.samples[i]
			f.store_csv_line(["%.3f" % row[TAPE.TIME], "%.3f" % row[TAPE.GET], row[TAPE.PHASE], "Telemetry", "", "", "",
					str(row[TAPE.ALTITUDE]), str(row[TAPE.SPEED]), str(row[TAPE.LOAD]), str(row[TAPE.FUEL]), "", ""])
			i += 1
		else:
			var e: Dictionary = data.events[j]
			f.store_csv_line(["%.3f" % e.time, "%.3f" % e.get_s, e.phase, e.kind, e.channel, str(e.value), e.text, "", "", "", "", "", ""])
			j += 1
	f.store_csv_line(["%.3f" % data.duration, "", data.origin, "Summary", "", "", "%d older events omitted" % data.omitted,
			"", "", str(data.peak), "", "%.1f" % data.score if data.landed else "", str(data.rejected)])
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	return ProjectSettings.globalize_path(path) if ok else ""


## Never load a path supplied by a record. Resolve the selected snapshot
## through the same validation and replacement path as a cockpit restore.
func retry(main: Node, checkpoint: Dictionary) -> bool:
	if checkpoint.is_empty() or main._runtime.validate_checkpoint(checkpoint) != "":
		return false
	var path := prefix + str(Time.get_ticks_usec()) + ".retry.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(SimRuntime.to_json(checkpoint))
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if ok:
		ok = main._load_flight(path)
	DirAccess.remove_absolute(path)
	return ok
