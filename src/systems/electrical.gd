## Electrical power system (ROADMAP M3D). Topology is data in
## assets/data/spacecraft/electrical.json: sources feed buses through
## switches, ties parallel buses, loads hang off buses through breakers and
## switches. Each tick solves a simple lumped model: paralleled battery
## sources with internal resistance under the connected load current.
##
## Reads:  every source/tie/load switch and breaker channel from the JSON,
##         ctl.elec.meter_sel (int), seq.config (sources carried by configuration)
## Writes: elec.bus.<bus>.volts, elec.bus.<bus>.amps, elec.bus.<bus>.undervolt,
##         elec.bus.<bus>.powered, elec.load.<id>.powered,
##         elec.source.<id>.volts, elec.source.<id>.amps, elec.source.<id>.charge,
##         elec.meter.volts, elec.meter.amps
##
## Compatibility aliases kept for instruments: elec.ind.main_bus,
## elec.ind.common_control, elec.cabin_lights.on.
extends Node

const DEFAULT_PATH := "res://assets/data/spacecraft/electrical.json"

var config: Dictionary = {}
var charge_ah: Dictionary = {}   # source id -> Ah remaining


func _ready() -> void:
	if config.is_empty():
		load_config(DEFAULT_PATH)
	SimClock.add_ticker(tick, SimClock.Stage.POWER_GUIDANCE)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func load_config(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	config = JSON.parse_string(f.get_as_text())
	for s in config["sources"]:
		charge_ah[s["id"]] = float(s["capacity_ah"])


static func _on(channel: String, default: bool = false) -> bool:
	if channel == "":
		return true
	var v = Bus.get_value(channel, null)
	if v == null:
		return default
	return bool(v) if v is bool else int(v) != 0


## Breakers default closed (pre-flight configuration) until pulled.
static func _closed(channel: String) -> bool:
	return _on(channel, true)


func tick(dt: float) -> void:
	# 1. Group buses joined by closed ties into islands.
	var island_of := {}
	for b in config["buses"]:
		island_of[b] = b
	for t in config["ties"]:
		if _on(t["switch"]):
			var a: String = island_of[t["a"]]
			var b: String = island_of[t["b"]]
			for k in island_of:
				if island_of[k] == b:
					island_of[k] = a
	# 2. Per island: connected sources and load current.
	var islands := {}
	for b in config["buses"]:
		var isl: String = island_of[b]
		if not islands.has(isl):
			islands[isl] = {"sources": [], "amps": 0.0}
	var vehicle_config: String = str(Bus.get_value("seq.config", ""))
	for s in config["sources"]:
		if _on(s["switch"]) and charge_ah[s["id"]] > 0.0 and source_carried(s, vehicle_config):
			islands[island_of[s["bus"]]]["sources"].append(s)
	var load_connected := {}
	for l in config["loads"]:
		var connected := _closed(l["breaker"]) and _on(l["switch"])
		load_connected[l["id"]] = connected
		if connected:
			islands[island_of[l["bus"]]]["amps"] += float(l["amps"])
	# 3. Solve each island: parallel Thevenin sources.
	var bus_volts := {}
	var bus_amps := {}
	var source_amps := {}
	for isl in islands:
		var srcs: Array = islands[isl]["sources"]
		var i_total: float = islands[isl]["amps"]
		var v := 0.0
		if not srcs.is_empty():
			var g_sum := 0.0
			var gv_sum := 0.0
			for s in srcs:
				var g := 1.0 / float(s["r_int_ohm"])
				g_sum += g
				gv_sum += g * _open_circuit(s)
			v = maxf((gv_sum - i_total) / g_sum, 0.0)
			for s in srcs:
				var i_s := (_open_circuit(s) - v) / float(s["r_int_ohm"])
				source_amps[s["id"]] = i_s
				charge_ah[s["id"]] = maxf(charge_ah[s["id"]] - i_s * dt / 3600.0, 0.0)
		for b in config["buses"]:
			if island_of[b] == isl:
				bus_volts[b] = v
				bus_amps[b] = i_total if b == isl else 0.0
	# 4. Publish.
	var min_v := float(config["min_volts"])
	for b in config["buses"]:
		Bus.set_value("elec.bus.%s.volts" % b, bus_volts[b])
		Bus.set_value("elec.bus.%s.amps" % b, bus_amps[b])
		Bus.set_value("elec.bus.%s.powered" % b, bus_volts[b] >= min_v)
		Bus.set_value("elec.bus.%s.undervolt" % b, bus_volts[b] > 0.0 and bus_volts[b] < float(config["undervolt_volts"]))
		Bus.set_value("elec.ind.%s" % b, bus_volts[b] >= min_v)
	for s in config["sources"]:
		Bus.set_value("elec.source.%s.volts" % s["id"], _open_circuit(s))
		Bus.set_value("elec.source.%s.amps" % s["id"], source_amps.get(s["id"], 0.0))
		Bus.set_value("elec.source.%s.charge" % s["id"], charge_ah[s["id"]] / float(s["capacity_ah"]))
	for l in config["loads"]:
		var powered: bool = load_connected[l["id"]] and bus_volts[l["bus"]] >= min_v
		Bus.set_value("elec.load.%s.powered" % l["id"], powered)
	Bus.set_value("elec.cabin_lights.on", Bus.get_value("elec.load.cabin_lights.powered", false))
	# Meter selector.
	var sel := int(Bus.get_value("ctl.elec.meter_sel", 0))
	var positions: Array = config["meter_positions"]
	var pick: String = positions[clampi(sel, 0, positions.size() - 1)]
	if bus_volts.has(pick):
		Bus.set_value("elec.meter.volts", bus_volts[pick])
		Bus.set_value("elec.meter.amps", bus_amps[pick])
	else:
		Bus.set_value("elec.meter.volts", Bus.get_value("elec.source.%s.volts" % pick, 0.0) if source_amps.has(pick) else 0.0)
		Bus.set_value("elec.meter.amps", source_amps.get(pick, 0.0))


## A source listing 'configurations' is physically present only while the
## vehicle is in one of them (adapter batteries leave with the equipment
## section). An empty vehicle configuration (no sequencer) carries everything.
static func source_carried(s: Dictionary, vehicle_config: String) -> bool:
	if not s.has("configurations") or vehicle_config == "":
		return true
	return s["configurations"].has(vehicle_config)


## Open-circuit voltage: flat, falling over the last 20% of charge.
func _open_circuit(s: Dictionary) -> float:
	var frac: float = charge_ah[s["id"]] / float(s["capacity_ah"])
	return float(s["volts_oc"]) * clampf(frac / 0.2, 0.6, 1.0)


func load_ids() -> Array:
	var out := []
	for l in config["loads"]:
		out.append(l["id"])
	return out


func snapshot() -> Dictionary:
	return {"charge_ah": charge_ah.duplicate()}


func restore(d: Dictionary) -> void:
	for k in d["charge_ah"]:
		charge_ah[k] = float(d["charge_ah"][k])
