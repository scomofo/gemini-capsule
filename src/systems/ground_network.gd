## Ground network (ROADMAP M4E hooks): ground-station coverage computed
## geometrically from the vehicle's ECEF position, and a GET/event-keyed
## CAPCOM script. Calls are delivered only in coverage and outside
## blackout, each exactly once. The historical audio pass scheduler
## (HistoricalComms, PR #8) is a separate system; this one owns the
## comms.station / comms.in_coverage / comms.capcom.* channels only.
##
## Reads:  dyn.pos_ecef, aero.blackout,
##         mission.event_get.*, elec.load.uhf_{1,2}.powered
## Writes: comms.station (id or ""), comms.in_coverage, comms.capcom.text,
##         comms.capcom.get_s, comms.calls_delivered
extends Node

var cfg: Dictionary = {}
var delivered: Dictionary = {}   # call index -> GET
var _pending: Array = []          # indices due but waiting for coverage


func _ready() -> void:
	if cfg.is_empty():
		var f := FileAccess.open("res://assets/data/missions/gemini_4/comms.json", FileAccess.READ)
		cfg = JSON.parse_string(f.get_as_text())
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


## Elevation of a vehicle at ECEF [param v] above the horizon of a station
## at geocentric latitude/longitude on the reference sphere, degrees.
static func elevation_deg_ecef(st_lat: float, st_lon: float, v: Vector3) -> float:
	var s := Vector3(cos(st_lat) * cos(st_lon), cos(st_lat) * sin(st_lon), sin(st_lat)) * Orbit.RE
	var d := v - s
	if d.length() < 20000.0:
		return 90.0   # on or beside the station (the pad is 4 km from the Cape site)
	return rad_to_deg(asin(clampf(d.normalized().dot(s.normalized()), -1.0, 1.0)))


## Convenience for tests: vehicle given as geocentric lat/lon/alt.
static func elevation_deg(st_lat: float, st_lon: float, lat: float, lon: float, alt: float) -> float:
	var v := Vector3(cos(lat) * cos(lon), cos(lat) * sin(lon), sin(lat)) * (Orbit.RE + alt)
	return elevation_deg_ecef(st_lat, st_lon, v)


func station_in_view() -> String:
	var v = Bus.get_value("dyn.pos_ecef", null)
	if not (v is Vector3):
		return ""
	var best := ""
	var best_el := float(cfg["min_elevation_deg"])
	for st in cfg["stations"]:
		var el := elevation_deg_ecef(deg_to_rad(float(st["lat_deg"])), deg_to_rad(float(st["lon_deg"])), v)
		if el >= best_el:
			best_el = el
			best = st["id"]
	return best


func _call_due(c: Dictionary, t: float) -> bool:
	if c.has("get_s"):
		return t >= float(c["get_s"])
	var fired = Bus.get_value("mission.event_get.%s" % c["event"], null)
	return fired != null and t >= float(fired) + float(c.get("offset_s", 0.0))


func tick(_dt: float) -> void:
	var t := SimClock.get_seconds
	var station := station_in_view()
	var blackout := bool(Bus.get_value("aero.blackout", false))
	var radio := bool(Bus.get_value("elec.load.uhf_1.powered", true)) or bool(Bus.get_value("elec.load.uhf_2.powered", false))
	var can_hear := station != "" and not blackout and radio
	Bus.set_value("comms.station", station)
	Bus.set_value("comms.in_coverage", station != "")
	var calls: Array = cfg["calls"]
	for i in range(calls.size()):
		if delivered.has(i):
			continue
		if _call_due(calls[i], t) and can_hear:
			delivered[i] = t
			Bus.set_value("comms.capcom.text", calls[i]["text"])
			Bus.set_value("comms.capcom.who", calls[i].get("who", "CAPCOM"))
			Bus.set_value("comms.capcom.get_s", t)
			break   # one call per step
	Bus.set_value("comms.calls_delivered", delivered.size())


## Restore phase 2: coverage and the last delivered call, without
## delivering anything (delivery stays on the tick so replay is exact).
func publish_state() -> void:
	var station := station_in_view()
	Bus.set_value("comms.station", station)
	Bus.set_value("comms.in_coverage", station != "")
	var last := -1
	var last_t := -1.0
	for i in delivered:
		if float(delivered[i]) >= last_t:
			last_t = float(delivered[i])
			last = int(i)
	if last >= 0:
		var c: Dictionary = cfg["calls"][last]
		Bus.set_value("comms.capcom.text", c["text"])
		Bus.set_value("comms.capcom.who", c.get("who", "CAPCOM"))
		Bus.set_value("comms.capcom.get_s", last_t)
	Bus.set_value("comms.calls_delivered", delivered.size())


func snapshot() -> Dictionary:
	var d := {}
	for i in delivered:
		d[str(i)] = delivered[i]
	return {"delivered": d}


func restore(d: Dictionary) -> void:
	delivered.clear()
	for k in d["delivered"]:
		delivered[int(k)] = float(d["delivered"][k])
