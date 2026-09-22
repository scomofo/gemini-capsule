## Lumped SC4 network: parallel source groups plus the two squib-terminal
## diodes into Common Control. Enumerating at most four diode states avoids
## iterative convergence history and preserves deterministic checkpoint replay.
extends RefCounted

const EPS := 1e-8


static func solve(islands: Dictionary, open_circuit: Callable) -> Dictionary:
	var base := islands.duplicate(true)
	var terminals := {}
	for island in base:
		for source in base[island].sources:
			if source.id != "external" and not bool(source.get("reverse_blocked", false)):
				terminals[source.id] = island
	var edges: Array = []
	for island in base:
		var retained: Array = []
		for source in base[island].sources:
			if bool(source.get("reverse_blocked", false)) and terminals.has(source.id):
				var edge := [terminals[source.id], island]
				if edge[0] != edge[1] and not edges.has(edge):
					edges.append(edge)
			else:
				retained.append(source)
		base[island].sources = retained
	# This solver's topology is a star of diode outputs into one destination.
	# Parallel paths sharing an origin are coalesced; individual ideal-diode
	# currents would otherwise be indeterminate, while battery currents are not.
	# Prefer blocked zero-current paths: an otherwise floating empty terminal
	# must not acquire a powered indication from the diode's cathode.
	for mask in range(1 << edges.size()):
		var groups := {}
		for island in base:
			groups[island] = island
		for index in edges.size():
			if mask & (1 << index):
				var from = groups[edges[index][0]]
				var to = groups[edges[index][1]]
				for island in groups:
					if groups[island] == from:
						groups[island] = to
		var combined := {}
		for island in base:
			var group = groups[island]
			if not combined.has(group):
				combined[group] = {"sources": [], "amps": 0.0}
			combined[group].amps += float(base[island].amps)
			for source in base[island].sources:
				var item: Dictionary = source.duplicate()
				item["origin"] = island
				combined[group].sources.append(item)
		var result := {"volts": {}, "delivered": {}, "source_amps": {}, "injection": {}, "valid": true}
		for island in base:
			result.injection[island] = 0.0
		for group in combined:
			var solved := _parallel(combined[group], open_circuit)
			for branch in solved.currents:
				result.source_amps[branch.id] = float(result.source_amps.get(branch.id, 0.0)) + branch.amps
				result.injection[branch.origin] += branch.amps
			for island in base:
				if groups[island] == group:
					result.volts[island] = solved.volts
					result.delivered[island] = float(base[island].amps) * solved.fraction
		for index in edges.size():
			var origin = edges[index][0]
			var destination = edges[index][1]
			if mask & (1 << index):
				if float(result.injection[origin]) - float(result.delivered[origin]) < -EPS:
					result.valid = false
			elif float(result.volts[origin]) > float(result.volts[destination]) + EPS:
				result.valid = false
		if result.valid:
			return result
	# Do not quietly present an unphysical result if the configured topology
	# outgrows the supported SC4 star circuit.
	push_error("Electrical network has no consistent squib-diode state")
	return {"volts": {}, "delivered": {}, "source_amps": {}, "valid": false}


static func _parallel(group: Dictionary, open_circuit: Callable) -> Dictionary:
	var active: Array = []
	for source in group.sources:
		if bool(source.get("available", true)):
			active.append(source)
	var voltage := 0.0
	while not active.is_empty():
		var g_sum := 0.0
		var gv_sum := 0.0
		for source in active:
			var g := 1.0 / float(source.r_int_ohm)
			g_sum += g
			gv_sum += g * float(open_circuit.call(source))
		voltage = maxf((gv_sum - float(group.amps)) / g_sum, 0.0)
		var removed := false
		for index in range(active.size() - 1, -1, -1):
			var source: Dictionary = active[index]
			if bool(source.get("reverse_blocked", false)) and float(open_circuit.call(source)) < voltage - EPS:
				active.remove_at(index)
				removed = true
		if not removed:
			break
	var supplied := 0.0
	var currents: Array = []
	for source in active:
		var amps := (float(open_circuit.call(source)) - voltage) / float(source.r_int_ohm)
		supplied += amps
		currents.append({"id": source.id, "origin": source.origin, "amps": amps})
	var demand := float(group.amps)
	return {"volts": voltage, "currents": currents,
		"fraction": clampf(supplied / demand, 0.0, 1.0) if demand > 0.0 else 0.0}
