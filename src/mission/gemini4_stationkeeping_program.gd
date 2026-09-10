## Source-backed Gemini IV first-revolution station-keeping program.
##
## This class joins three independent historical fixtures without turning any
## of them into hidden calibration truth:
##   * Table 4-IV maneuver times/durations and firing-direction labels;
##   * the NASA translation-label -> historical OAMS TCA map;
##   * row-level attitude evidence and the separate TCA-9 anomaly record.
##
## It deliberately produces an event program rather than directly commanding
## Dynamics. A scenario runner can choose how to handle the one approximate
## separation attitude and the post-01:13:37 TCA-9 uncertainty explicitly.
class_name Gemini4StationkeepingProgram
extends RefCounted

const LEDGER_PATH := "res://reference/gemini4_stationkeeping_maneuvers.csv"
const ATTITUDE_PATH := "res://reference/gemini4_stationkeeping_attitudes.csv"
const FIRE_MAP_PATH := "res://reference/gemini_oams_translation_fire_map.json"
const TCA9_ANOMALY_PATH := "res://reference/gemini4_oams_tca9_anomaly.json"

const TCA9_PRESERVE_UNCERTAINTY := "preserve_source_uncertainty"
const TCA9_ASSUME_FAILED := "assume_failed"
const TCA9_ASSUME_RECOVERED := "assume_recovered"

var events: Array[Dictionary] = []
var table: ThrusterTable
var fire_map: Dictionary = {}
var anomaly: Dictionary = {}
var attitudes: Dictionary = {}


static func load_default() -> Gemini4StationkeepingProgram:
	var p := Gemini4StationkeepingProgram.new()
	p.table = ThrusterTable.load_default()
	p.load_sources()
	return p


func load_sources() -> void:
	fire_map = _load_json(FIRE_MAP_PATH)
	anomaly = _load_json(TCA9_ANOMALY_PATH)
	attitudes.clear()
	for row in _load_csv(ATTITUDE_PATH):
		attitudes[row["row_id"]] = row
	events.clear()
	for ledger_row in _load_csv(LEDGER_PATH):
		events.append(_build_event(ledger_row))


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var parsed = JSON.parse_string(f.get_as_text())
	assert(parsed is Dictionary, "bad json " + path)
	return parsed


func _load_csv(path: String) -> Array[Dictionary]:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var header := f.get_csv_line()
	var rows: Array[Dictionary] = []
	while not f.eof_reached():
		var cols := f.get_csv_line()
		if cols.is_empty() or (cols.size() == 1 and cols[0].strip_edges() == ""):
			continue
		if cols.size() < header.size():
			cols.resize(header.size())
		var row: Dictionary = {}
		for i in range(header.size()):
			row[header[i].strip_edges()] = cols[i].strip_edges()
		rows.append(row)
	return rows


func _build_event(ledger_row: Dictionary) -> Dictionary:
	var row_id := String(ledger_row["row_id"])
	assert(attitudes.has(row_id), "missing station-keeping attitude row " + row_id)
	var labels: PackedStringArray = String(ledger_row["thruster"]).split("|")
	var burns: PackedStringArray = String(ledger_row["duration_s"]).split("|")
	assert(labels.size() == burns.size(), row_id + " component/duration mismatch")
	var components: Array[Dictionary] = []
	for i in range(labels.size()):
		var label := String(labels[i])
		assert(fire_map["report_label_to_tca"].has(label), row_id + " unmapped historical firing label " + label)
		# JSON numbers parse as floats and Array.has() compares types strictly,
		# so carry the historical TCA numbers as ints.
		var tcas: Array = []
		for raw_tca in fire_map["report_label_to_tca"][label]:
			tcas.append(int(raw_tca))
		var runtime_ids: Array[String] = []
		for tca in tcas:
			var id := table.by_tca("OAMS", tca)
			assert(id != "", row_id + " missing runtime OAMS TCA " + str(tca))
			runtime_ids.append(id)
		components.append({
			"label": label,
			"burn_s": float(burns[i]),
			"tcas": tcas,
			"runtime_ids": runtime_ids,
		})
	var a: Dictionary = attitudes[row_id]
	return {
		"row_id": row_id,
		"get_s": float(ledger_row["get_s"]),
		"source_get": String(ledger_row["get_min_sec"]),
		"components": components,
		"component_burn_count": int(ledger_row["component_burn_count"]),
		"attitude": _parse_attitude(a),
		"tca9_state": tca9_state_for_row(row_id),
		"source_locator": String(ledger_row["locator"]),
	}


func _parse_attitude(row: Dictionary) -> Dictionary:
	var kind := String(row["attitude_kind"])
	var out := {
		"kind": kind,
		"provenance": String(row["provenance"]),
		"status": String(row["status"]),
		"locator": String(row["locator"]),
		"notes": String(row["notes"]),
	}
	if kind == "reported_gimbals" or kind == "event_snapshot":
		out["pitch_deg"] = float(row["pitch_deg"])
		out["yaw_deg"] = float(row["yaw_deg"])
		out["roll_deg"] = float(row["roll_deg"])
	if String(row["attitude_constraint"]) != "":
		out["constraint"] = String(row["attitude_constraint"])
	return out


func component_count() -> int:
	var total := 0
	for event in events:
		total += int(event["component_burn_count"])
	return total


func tca9_state_for_row(row_id: String) -> String:
	var known_failed: Array = anomaly["replay_policy"]["known_failed_rows"]
	if known_failed.has(row_id):
		return "known_failed"
	var n := int(row_id.get_slice("-", 2))
	var first_uncertain := int(String(anomaly["facts"]["thirteenth_subsequent_firing_row_id"]).get_slice("-", 2))
	if n >= first_uncertain:
		return "uncertain_intermittent_or_cg_shift"
	return "no_failure_evidence"


## Resolve the runtime ids for one component under an explicit TCA-9 policy.
## Known-failed rows always remove TCA 9. After the report's 13th subsequent
## firing, PRESERVE returns resolved=false instead of inventing a recovery.
func runtime_ids_for_component(event: Dictionary, component: Dictionary,
		tca9_policy: String = TCA9_PRESERVE_UNCERTAINTY) -> Dictionary:
	var ids: Array = Array(component["runtime_ids"]).duplicate()
	if not Array(component["tcas"]).has(9):
		return {"resolved": true, "runtime_ids": ids, "reason": "TCA 9 not in component"}
	var state := String(event["tca9_state"])
	var tca9_id := table.by_tca("OAMS", 9)
	if state == "known_failed":
		ids.erase(tca9_id)
		return {"resolved": true, "runtime_ids": ids, "reason": "Mission Report says TCA 9 did not fire"}
	if state == "uncertain_intermittent_or_cg_shift":
		if tca9_policy == TCA9_PRESERVE_UNCERTAINTY:
			return {"resolved": false, "runtime_ids": ids, "reason": "Mission Report does not prove whether TCA 9 recovered after the 13th subsequent firing"}
		if tca9_policy == TCA9_ASSUME_FAILED:
			ids.erase(tca9_id)
			return {"resolved": true, "runtime_ids": ids, "reason": "explicit replay assumption: TCA 9 remains failed"}
		assert(tca9_policy == TCA9_ASSUME_RECOVERED, "unknown TCA 9 replay policy")
		return {"resolved": true, "runtime_ids": ids, "reason": "explicit replay assumption: TCA 9 recovered"}
	return {"resolved": true, "runtime_ids": ids, "reason": "no TCA 9 failure evidence yet"}


## Resolve body attitude for an event. Reported post-alignment gimbals use the
## sourced Y-Z-X transform plus the Gemini-IV 246.4 deg/hr ORB-RATE reference.
## BEF prose constraints are resolved directly against the instantaneous LVLH
## basis. The separation snapshot is deliberately not treated as an exact burn-
## start attitude unless the caller explicitly allows the approximation.
func body_basis_for_event(event: Dictionary, alignment_anchor_basis_in_eci: Basis,
		instantaneous_lvlh_basis_in_eci: Basis, allow_approximate_snapshot: bool = false) -> Dictionary:
	var a: Dictionary = event["attitude"]
	match String(a["kind"]):
		"reported_gimbals":
			return {
				"resolved": true,
				"basis": GeminiPlatformKinematics.gemini4_stationkeeping_body_basis_in_eci(
					alignment_anchor_basis_in_eci,
					float(event["get_s"]),
					float(a["pitch_deg"]),
					float(a["yaw_deg"]),
					float(a["roll_deg"])),
				"provenance": a["provenance"],
			}
		"prose_constraint":
			if String(a.get("constraint", "")) == "BEF":
				return {
					"resolved": true,
					"basis": instantaneous_lvlh_basis_in_eci * GeminiPlatformKinematics.bef_body_basis_in_platform(),
					"provenance": a["provenance"],
				}
		"event_snapshot":
			if allow_approximate_snapshot:
				return {
					"resolved": true,
					"basis": instantaneous_lvlh_basis_in_eci * GeminiPlatformKinematics.body_basis_in_platform_deg(
						float(a["pitch_deg"]), float(a["yaw_deg"]), float(a["roll_deg"])),
					"provenance": "explicit_approximation_from_nearby_source_event_snapshot",
				}
	return {"resolved": false, "reason": "attitude evidence is insufficient for an exact burn-start body basis"}
