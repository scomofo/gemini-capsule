## Atmospheric density from the US Standard Atmosphere 1976 table,
## interpolated in log density between rows. Zero above the top of the table.
class_name Atmosphere
extends RefCounted

const DEFAULT_PATH := "res://assets/data/environment/atmosphere_us76.csv"

var alts: PackedFloat64Array = []
var log_rho: PackedFloat64Array = []


static func load_default() -> Atmosphere:
	var a := Atmosphere.new()
	a.load_csv(DEFAULT_PATH)
	return a


func load_csv(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	var header_seen := false
	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		if not header_seen:
			header_seen = true
			continue
		var c := line.split(",")
		alts.append(float(c[0]))
		log_rho.append(log(float(c[1])))


## Density in kg/m³ at geometric altitude [param h] metres.
func density(h: float) -> float:
	if alts.is_empty() or h >= alts[-1]:
		return 0.0
	if h <= alts[0]:
		return exp(log_rho[0])
	var lo := 0
	var hi := alts.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if alts[mid] <= h:
			lo = mid
		else:
			hi = mid
	var t := (h - alts[lo]) / (alts[hi] - alts[lo])
	return exp(lerpf(log_rho[lo], log_rho[hi], t))
