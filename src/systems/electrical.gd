## Electrical power system (ROADMAP M3D). Topology is data in
## assets/data/spacecraft/electrical.json. The S/C-4 source-backed topology
## includes Main Bus, Common Control Bus and two OAMS squib buses; BUS-TIE
## switches connect Main Bus to the OAMS squib buses, not to Common Control.
##
## A physical battery may feed more than one protected bus. Sources therefore
## accept either `bus` or `buses`, and a crew-controlled source may require a
## single switch (optionally with explicit connected positions) or `switches_all`.
## This is still a lumped electrical model: source internal resistance and load
## currents remain tagged tuning values in electrical.json.
extends Node

const ADAPTER_INTERFACE := preload("res://src/systems/adapter_interface.gd")

const DEFAULT_PATH := "res://assets/data/spacecraft/electrical.json"

var config: Dictionary = {}
var charge_ah: Dictionary = {}


func _ready() -> void:
	if config.is_empty():
		load_config(DEFAULT_PATH)
	for event in ADAPTER_INTERFACE.EVENTS:
		Bus.subscribe("mission.event." + event, _on_load_inhibit)
	for entry in config["loads"]:
		var inhibit := str(entry.get("inhibit", ""))
		if inhibit != "":
			Bus.subscribe(inhibit, _on_load_inhibit)
	SimClock.add_ticker(tick, SimClock.Stage.POWER_GUIDANCE)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func _on_load_inhibit(_value: Variant) -> void:
	# A relay changes after the power stage. Re-solve without advancing battery
	# charge so load truth/audio and restored checkpoints see the new contact.
	tick(0.0)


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


static func _closed(channel: String) -> bool:
	return _on(channel, true)


static func _position_is(channel: String, positions: Array, default: int = 0) -> bool:
	var value := int(Bus.get_value(channel, default))
	# Compare numerically rather than with Array.has(). on_positions comes from
	# electrical.json, and Godot's JSON parser makes every number a float, so
	# the array is [1.0] while the switch publishes int 1. Array.has() is
	# type-strict where == is not: [1.0].has(1) is false even though 1 == 1.0
	# is true. That silently opened every source whose switch position came
	# from config - the batteries published ON, the sources held 29.3 V, and
	# the buses stayed at 0.0 V with nothing reporting a fault.
	for p in positions:
		if int(p) == value:
			return true
	return false


func _source_switch_on(s: Dictionary) -> bool:
	if s.has("switches_all"):
		for channel in s["switches_all"]:
			if not _position_is(String(channel), [1]):
				return false
		return true
	var channel := String(s.get("switch", ""))
	if channel == "":
		return true
	var positions: Array = s.get("on_positions", [1])
	return _position_is(channel, positions)


static func _source_buses(s: Dictionary) -> Array:
	if s.has("buses"):
		return s["buses"]
	return [s["bus"]]


func tick(dt: float) -> void:
	# 1. Group buses joined by closed crew-operated ties into islands.
	var island_of := {}
	for b in config["buses"]:
		island_of[b] = b
	for t in config["ties"]:
		if _on(t["switch"]):
			var a: String = island_of[t["a"]]
			var b: String = island_of[t["b"]]
			if a != b:
				for k in island_of:
					if island_of[k] == b:
						island_of[k] = a

	# 2. Collect sources and loads in each island. A multi-bus source is
	# inserted only once per island even when a tie joins two of its outputs.
	var islands := {}
	for b in config["buses"]:
		var isl: String = island_of[b]
		if not islands.has(isl):
			islands[isl] = {"sources": [], "source_ids": {}, "amps": 0.0}
	var vehicle_config: String = str(Bus.get_value("seq.config", ""))
	for s in config["sources"]:
		if not _source_switch_on(s) or charge_ah[s["id"]] <= 0.0 or not source_carried(s, vehicle_config) \
				or (s.get("family", "") == "adapter" and not ADAPTER_INTERFACE.connected()):
			continue
		for bus in _source_buses(s):
			var isl: String = island_of[String(bus)]
			if not islands[isl]["source_ids"].has(s["id"]):
				var output: Dictionary = s.duplicate()
				output["reverse_blocked"] = s.get("reverse_blocked", false) or bus in s.get("protected_buses", [])
				islands[isl]["sources"].append(output)
				islands[isl]["source_ids"][s["id"]] = true

	# Ground support is a scenario input, not an extra cockpit switch. GET and
	# mission phase already persist in checkpoints, so availability is derived.
	var external: Dictionary = config.get("external_power", {})
	var ground_connected := not external.is_empty() and _on("ctl.ground.external_power") \
		and str(Bus.get_value("mission.phase", "")) == "prelaunch" \
		and SimClock.get_seconds < float(external.get("disconnect_get_s", -2.9)) \
		and not bool(Bus.get_value("mission.event.liftoff", false))
	if ground_connected:
		for feed in external.get("feeds", []):
			if not _source_switch_on(feed):
				continue
			var isl: String = island_of[feed["bus"]]
			# An AGE output on tied buses is one supply, not extra conductance.
			if not islands[isl]["source_ids"].has("external"):
				islands[isl]["sources"].append({"id": "external",
					"volts_oc": external["volts"], "r_int_ohm": external["r_ohm"],
					"reverse_blocked": true})
				islands[isl]["source_ids"]["external"] = true
	Bus.set_value("elec.external.connected", ground_connected)

	var load_connected := {}
	var load_amps := {}
	for l in config["loads"]:
		var connected := _closed(l["breaker"]) and _on(l["switch"])
		var inhibit := str(l.get("inhibit", ""))
		if inhibit != "" and bool(Bus.get_value(inhibit, false)):
			connected = false
		load_connected[l["id"]] = connected
		# Explicit scenario fault, downstream of the existing switch and breaker.
		var extra := float(Bus.get_value("ctl.elec.fault.%s.extra_amps" % l["id"], 0.0))
		if not is_finite(extra):
			extra = 0.0
		load_amps[l["id"]] = float(l["amps"]) + clampf(extra, 0.0, 100.0) if connected else 0.0
		if connected:
			islands[island_of[l["bus"]]]["amps"] += load_amps[l["id"]]

	# 3. Solve each island as parallel Thevenin sources. Source current is
	# accumulated across independent output buses, then charge is decremented
	# once per source at the end of the solve.
	var bus_volts := {}
	var bus_amps := {}
	var bus_demand := {}
	var delivered_fraction := {}
	var source_amps := {}
	for s in config["sources"]:
		source_amps[s["id"]] = 0.0
	for isl in islands:
		var srcs: Array = islands[isl]["sources"]
		var i_total: float = islands[isl]["amps"]
		var v := 0.0
		# Ideal diode active-set solve: remove protected outputs that would
		# absorb current, then re-solve the remaining parallel network.
		var active: Array = srcs.duplicate()
		while not active.is_empty():
			var g_sum := 0.0
			var gv_sum := 0.0
			for s in active:
				var g := 1.0 / float(s["r_int_ohm"])
				g_sum += g
				gv_sum += g * _open_circuit(s)
			v = maxf((gv_sum - i_total) / g_sum, 0.0)
			var removed := false
			for index in range(active.size() - 1, -1, -1):
				var s: Dictionary = active[index]
				if bool(s.get("reverse_blocked", false)) and _open_circuit(s) < v:
					active.remove_at(index)
					removed = true
			if not removed:
				break
		var supplied := 0.0
		for s in active:
			var i_s := (_open_circuit(s) - v) / float(s["r_int_ohm"])
			source_amps[s["id"]] = float(source_amps.get(s["id"], 0.0)) + i_s
			supplied += i_s
		# At clamped zero voltage the sources may supply less than the requested
		# constant-current demand. Allocate that available current proportionally;
		# demand remains separately observable. This is not short-circuit physics.
		var delivered := clampf(supplied, 0.0, i_total)
		delivered_fraction[isl] = delivered / i_total if i_total > 0.0 else 0.0
		for b in config["buses"]:
			if island_of[b] == isl:
				bus_volts[b] = v
				bus_amps[b] = delivered if b == isl else 0.0
				bus_demand[b] = i_total if b == isl else 0.0
	var branch_amps := {}
	for load in config["loads"]:
		branch_amps[load["id"]] = float(load_amps[load["id"]]) * float(delivered_fraction[island_of[load["bus"]]])
	_solve_battery_test(source_amps)
	for s in config["sources"]:
		var i_s := float(source_amps[s["id"]])
		charge_ah[s["id"]] = maxf(charge_ah[s["id"]] - maxf(i_s, 0.0) * dt / 3600.0, 0.0)

	# Synthetic instantaneous threshold protection: evaluate only on a real
	# step. Restore/publication must not consume a pending trip. Fault current
	# is charged for this step; reopening is then solved without advancing time.
	var protection := _on("ctl.elec.protection_enabled")
	Bus.set_value("elec.protection.enabled", protection)
	var opened := false
	if protection and dt > 0.0:
		var ratings: Dictionary = config.get("protection", {}).get("ratings_amps", {})
		for load in config["loads"]:
			var rating := float(ratings.get(load["id"], 0.0))
			if is_finite(rating) and rating > 0.0 and float(branch_amps[load["id"]]) > rating:
				Bus.set_value(load["breaker"], false)
				opened = true
	if opened:
		tick(0.0)
		return

	# Primary batteries cannot recover capacity from reverse current. Negative
	# current on unprotected main outputs remains visible; damage is unmodeled.
	Bus.set_value("elec.external.amps", source_amps.get("external", 0.0))
	# 4. Publish buses, sources and loads.
	Bus.set_value("elec.adapter.interface_connected", ADAPTER_INTERFACE.connected() \
		and vehicle_config in ["", "launch", "orbit"])
	var min_v := float(config["min_volts"])
	for b in config["buses"]:
		Bus.set_value("elec.bus.%s.volts" % b, bus_volts.get(b, 0.0))
		Bus.set_value("elec.bus.%s.amps" % b, bus_amps.get(b, 0.0))
		Bus.set_value("elec.bus.%s.demand_amps" % b, bus_demand.get(b, 0.0))
		Bus.set_value("elec.bus.%s.powered" % b, float(bus_volts.get(b, 0.0)) >= min_v)
		Bus.set_value("elec.bus.%s.undervolt" % b, float(bus_volts.get(b, 0.0)) > 0.0 and float(bus_volts.get(b, 0.0)) < float(config["undervolt_volts"]))
		Bus.set_value("elec.ind.%s" % b, float(bus_volts.get(b, 0.0)) >= min_v)
	for s in config["sources"]:
		Bus.set_value("elec.source.%s.volts" % s["id"], _open_circuit(s))
		Bus.set_value("elec.source.%s.amps" % s["id"], source_amps.get(s["id"], 0.0))
		Bus.set_value("elec.source.%s.charge" % s["id"], charge_ah[s["id"]] / float(s["capacity_ah"]))
	# Source-traced logic feeds have no invented continuous current or rating.
	for feed in config.get("feeds", []):
		var volts: float = float(bus_volts.get(feed["bus"], 0.0)) if _closed(feed["breaker"]) else 0.0
		Bus.set_value("elec.feed.%s.volts" % feed["id"], volts)
		Bus.set_value("elec.feed.%s.powered" % feed["id"], volts >= min_v)
	for l in config["loads"]:
		var powered: bool = load_connected[l["id"]] and float(bus_volts.get(l["bus"], 0.0)) >= min_v
		Bus.set_value("elec.load.%s.powered" % l["id"], powered)
		Bus.set_value("elec.load.%s.demand_amps" % l["id"], load_amps[l["id"]])
		Bus.set_value("elec.load.%s.amps" % l["id"], branch_amps[l["id"]])
	Bus.set_value("elec.cabin_lights.on", Bus.get_value("elec.load.cabin_lights.powered", false))
	preload("res://src/systems/sequence_feeds.gd").publish()
	_publish_meter(bus_volts, bus_amps, source_amps)


func _solve_battery_test(source_amps: Dictionary) -> void:
	# Fig. 5-4: MAIN TEST contacts share the resistor/shunt path. Selector
	# position changes indication, not loading. Resistance is estimated in data.
	var test: Dictionary = config.get("battery_test", {})
	var resistance := float(test.get("load_ohm", 0.0))
	var valid := is_finite(resistance) and resistance > 0.0
	var selected: Array = []
	var active: Array = []
	var conductance := 0.0
	var weighted_voltage := 0.0
	for source in config["sources"]:
		if source.get("family", "") != "reentry_main" \
				or not _position_is(str(source.get("switch", "")), [2]):
			continue
		selected.append(source["id"])
		if not valid or float(charge_ah[source["id"]]) <= 0.0:
			continue
		active.append(source)
		var g := 1.0 / float(source["r_int_ohm"])
		conductance += g
		weighted_voltage += g * _open_circuit(source)
	var volts := 0.0
	var amps := 0.0
	if not active.is_empty():
		volts = weighted_voltage / (conductance + 1.0 / resistance)
		amps = volts / resistance
		for source in active:
			source_amps[source["id"]] = (_open_circuit(source) - volts) / float(source["r_int_ohm"])
	Bus.set_value("elec.test.selected", selected)
	Bus.set_value("elec.test.model_valid", valid)
	Bus.set_value("elec.test.volts", volts)
	Bus.set_value("elec.test.amps", amps)
	Bus.set_value("elec.test.watts", volts * amps)


func _publish_meter(bus_volts: Dictionary, bus_amps: Dictionary, source_amps: Dictionary) -> void:
	var positions: Array = config["meter_positions"]
	var sel := clampi(int(Bus.get_value("ctl.elec.meter_sel", 0)), 0, positions.size() - 1)
	var pick: String = positions[sel]
	if bus_volts.has(pick):
		Bus.set_value("elec.meter.volts", bus_volts[pick])
		Bus.set_value("elec.meter.amps", bus_amps[pick])
		return
	if pick == "battery_test":
		Bus.set_value("elec.meter.volts", Bus.get_value("elec.test.volts", 0.0))
		Bus.set_value("elec.meter.amps", Bus.get_value("elec.test.amps", 0.0))
		return

	# An isolated battery retains open-circuit voltage in its own state, but
	# the cabin meter cannot read it across the severed adapter wiring.
	for source in config["sources"]:
		if source["id"] == pick and source.get("family", "") == "adapter":
			if not ADAPTER_INTERFACE.upper_wires_intact() or not source_carried(source, str(Bus.get_value("seq.config", ""))):
				Bus.set_value("elec.meter.volts", 0.0)
				Bus.set_value("elec.meter.amps", 0.0)
				return
	Bus.set_value("elec.meter.volts", Bus.get_value("elec.source.%s.volts" % pick, 0.0) if source_amps.has(pick) else 0.0)
	Bus.set_value("elec.meter.amps", source_amps.get(pick, 0.0))


static func source_carried(s: Dictionary, vehicle_config: String) -> bool:
	if not s.has("configurations") or vehicle_config == "":
		return true
	return s["configurations"].has(vehicle_config)


func _open_circuit(s: Dictionary) -> float:
	if s["id"] == "external":
		return float(s["volts_oc"])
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
		if charge_ah.has(k):
			charge_ah[k] = float(d["charge_ah"][k])
