## Loads assets/data/spacecraft/thrusters.csv and exposes thrusters by id,
## system, and ACE command group. Torque and force are computed here from
## geometry so the control logic never hard-codes which jet does what.
class_name ThrusterTable
extends RefCounted

const DEFAULT_PATH := "res://assets/data/spacecraft/thrusters.csv"

## id -> {id, system, group, pos: Vector3, dir: Vector3, thrust: N, isp: s, min_impulse: s}
var thrusters: Dictionary = {}
var groups: Dictionary = {}   # group -> Array[String] ids


static func load_default() -> ThrusterTable:
	var t := ThrusterTable.new()
	t.load_csv(DEFAULT_PATH)
	return t


func load_csv(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var header: PackedStringArray = []
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		var cols := line.split(",")
		if header.is_empty():
			header = cols
			continue
		var row := {}
		for i in range(header.size()):
			row[header[i]] = cols[i]
		var t := {
			"id": row["id"],
			"system": row["system"],
			"group": row["group"],
			"pos": Vector3(float(row["x"]), float(row["y"]), float(row["z"])),
			"dir": Vector3(float(row["dx"]), float(row["dy"]), float(row["dz"])).normalized(),
			"thrust": Units.lbf_to_n(float(row["thrust_lbf"])),
			"isp": float(row["isp_s"]),
			"min_impulse": float(row["min_impulse_ms"]) / 1000.0,
		}
		thrusters[t["id"]] = t
		if not groups.has(t["group"]):
			groups[t["group"]] = []
		groups[t["group"]].append(t["id"])


## Body-frame torque (N·m) of one thruster at full thrust about [param cg].
func torque(id: String, cg: Vector3 = Vector3.ZERO) -> Vector3:
	var t: Dictionary = thrusters[id]
	return (t["pos"] - cg).cross(t["dir"] * t["thrust"])


func force(id: String) -> Vector3:
	var t: Dictionary = thrusters[id]
	return t["dir"] * t["thrust"]


## Ids in [param group] belonging to [param system] (e.g. "OAMS", "RCS_A").
func group_in_system(group: String, system: String) -> Array:
	var out := []
	for id in groups.get(group, []):
		if thrusters[id]["system"] == system:
			out.append(id)
	return out


## Net torque of a whole group in one system.
func group_torque(group: String, system: String, cg: Vector3 = Vector3.ZERO) -> Vector3:
	var sum := Vector3.ZERO
	for id in group_in_system(group, system):
		sum += torque(id, cg)
	return sum
