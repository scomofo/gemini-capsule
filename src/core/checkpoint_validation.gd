## Pure validation of every value consumed by a checkpoint restore. Defaults
## mirror the owners' restore contracts; sparse maps remain sparse. Nothing
## here publishes on the bus or changes a live owner.
extends RefCounted

const Faults := preload("res://src/systems/fault_injection.gd")
const SYSTEM_FIELDS := {
	"electrical": {"charge_ah": "object"},
	"environmental_control": {"valve_open": "bool", "reentry_mode": "bool", "disconnect_latched": "bool", "previous_inputs?": "object"},
	"sequence_control": {"latched?": "object", "previous_inputs?": "object", "rcs_isolation_open?": "bool", "abort_jett_delay_s?": "number"},
	"guidance": {"comp_running?": "bool", "start_previous?": "bool", "indicated_attitude?": "array", "free_reference?": "array", "orb_rate_reference?": "array", "orb_rate_epoch_s?": "number", "auto_free?": "bool", "auto_free_mode?": "integer", "retro_seen?": "bool", "comp_mode_previous?": "integer", "comp_sample?": "object", "comp_sample_get?": "number"},
	"ace": {"pulse_armed": "object", "firing": "object", "pulse_timer": "object", "last_rate?": "object"},
	"retro": {"delta_v": "number"},
	"recovery": {"splashdown_get": "number"},
	"ground_network": {"delivered": "object"},
	"historical_comms": {},
	"event_timer": {"seconds": "number", "running": "bool", "previous_inputs?": "object", "liftoff_count_up?": "bool"},
	"fault_injection": {"active_faults?": "object", "cabin_pressure_psia?": "number"},
	"flight_evaluation": {
		"total_time_s?": "number",
		"att_error_sum?": "number",
		"att_sample_count?": "integer",
		"initial_oams_kg?": "number",
		"initial_rcs_kg?": "number",
		"prop_used_oams_kg?": "number",
		"prop_used_rcs_kg?": "number",
		"active_faults?": "object",
		"fault_response_times?": "array",
		"safety_violations?": "integer",
		"max_g?": "number",
		"min_cabin_pressure_psia?": "number",
		"min_bus_volts?": "number",
		"debrief_notes?": "array",
		"violated_g?": "bool",
		"violated_volts?": "bool",
		"violated_cabin?": "bool"
	},
}
const CONTROL_FIELDS := {"position_index": "integer", "closed": "bool", "value": "scalar", "guard_open": "bool"}


static func is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func is_integer(value: Variant) -> bool:
	return is_number(value) and float(value) == floorf(float(value))


static func _matches(value: Variant, kind: String) -> bool:
	match kind:
		"number": return is_number(value)
		"integer": return is_integer(value)
		"scalar": return value is bool or is_number(value)
		"bool": return value is bool
		"string": return value is String
		"object": return value is Dictionary
		"array": return value is Array
	return false


static func _fields(value: Dictionary, fields: Dictionary, path: String) -> String:
	for field: String in fields:
		var key := field.trim_suffix("?")
		if field.ends_with("?") and not value.has(key):
			continue
		if not _matches(value.get(key), fields[field]):
			return "checkpoint %s.%s must be %s" % [path, key, fields[field]]
	return ""


static func _map(value: Dictionary, kind: String, path: String, required: Array = [], allowed: Array = []) -> String:
	for key in required:
		if not value.has(key):
			return "checkpoint %s is missing %s" % [path, key]
	for key in value:
		if not key is String or (not allowed.is_empty() and not allowed.has(key)):
			return "checkpoint %s has an invalid key: %s" % [path, key]
		if not _matches(value[key], kind):
			return "checkpoint %s.%s must be %s" % [path, key, kind]
	return ""


static func _vector(value: Array, length: int, path: String) -> String:
	if value.size() != length:
		return "checkpoint %s must contain %d numbers" % [path, length]
	for component in value:
		if not is_number(component):
			return "checkpoint %s must contain finite numbers" % path
	return ""


static func validate(d: Dictionary, mission: Mission, dynamics: Dynamics, systems: Dictionary, controls: Dictionary) -> String:
	var error := _fields(d["clock"], {"get_s": "number", "liftoff_jd": "number", "rate?": "number", "paused?": "bool"}, "clock")
	if error != "": return error
	error = _fields(d["mission"], {"phase": "string", "phase_entry_get": "number"}, "mission")
	if error != "": return error
	if not mission.phases().has(d["mission"]["phase"]):
		return "checkpoint mission.phase is unknown"
	var fired: Variant = d["mission"].get("fired")
	if fired is Dictionary:
		error = _map(fired, "number", "mission.fired")
		if error != "": return error
	elif fired is Array:
		# Legacy checkpoints stored just the one-shot event IDs.
		for id in fired:
			if not id is String: return "checkpoint mission.fired must contain event IDs"
	else:
		return "checkpoint mission.fired must be an object or legacy array"
	error = _dynamics(d["dynamics"], dynamics)
	if error != "": return error
	error = _systems(d["systems"], systems, dynamics)
	if error != "": return error
	var comp_sample_get := float(d["systems"].get("guidance", {}).get("comp_sample_get", -1.0))
	if comp_sample_get >= 0.0 and comp_sample_get > float(d["clock"]["get_s"]) + 1e-9:
		return "checkpoint systems.guidance.comp_sample_get cannot be in the future"
	var orb_epoch = d["systems"].get("guidance", {}).get("orb_rate_epoch_s", null)
	if is_number(orb_epoch) and float(orb_epoch) > float(d["clock"]["get_s"]) + 1e-9:
		return "checkpoint systems.guidance.orb_rate_epoch_s cannot be in the future"
	error = _controls(d.get("controls", {}), controls)
	if error != "": return error
	for channel in d.get("bus", {}):
		if not channel is String or not (channel.begins_with("ctl.") or channel == "guid.bank_cmd_deg"):
			return "checkpoint bus contains a non-command channel"
		var value: Variant = d["bus"][channel]
		if not value is bool and not is_number(value):
			return "checkpoint bus.%s must be a boolean or finite number" % channel
	return ""


static func _dynamics(d: Dictionary, owner: Dynamics) -> String:
	var error := _fields(d, {
		"r_eci": "array", "v_eci": "array", "q": "array", "omega_body": "array",
		"config": "string", "propellant": "object", "level": "object",
		"driven?": "bool", "landed?": "bool", "use_j2?": "bool", "failed?": "array",
	}, "dynamics")
	if error != "": return error
	for key in ["r_eci", "v_eci", "q", "omega_body"]:
		error = _vector(d[key], 4 if key == "q" else 3, "dynamics." + key)
		if error != "": return error
	var q: Array = d["q"]
	var quaternion := Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3]))
	if not quaternion.is_finite() or not is_finite(quaternion.length_squared()) or quaternion.length_squared() <= 0.0:
		return "checkpoint dynamics.q must have finite nonzero length"
	var w: Array = d["omega_body"]
	if not Vector3(float(w[0]), float(w[1]), float(w[2])).is_finite():
		return "checkpoint dynamics.omega_body exceeds vector precision"
	if not owner.mass_props.has_configuration(d["config"]):
		return "checkpoint dynamics.config is unknown"
	error = _map(d["propellant"], "number", "dynamics.propellant", owner.propellant.keys(), owner.propellant.keys())
	if error != "": return error
	error = _map(d["level"], "number", "dynamics.level", [], owner.level.keys())
	if error != "": return error
	for id in d.get("failed", []):
		if not id is String or not owner.level.has(id):
			return "checkpoint dynamics.failed contains an unknown thruster"
	return ""


static func _systems(d: Dictionary, owners: Dictionary, dynamics: Dynamics) -> String:
	for name in owners:
		if not d.has(name) and name in ["fault_injection", "flight_evaluation"]:
			continue
		if not d.get(name) is Dictionary:
			return "checkpoint systems.%s must be an object" % name
		if not SYSTEM_FIELDS.has(name):
			return "checkpoint validation has no contract for system %s" % name
		var error := _fields(d[name], SYSTEM_FIELDS[name], "systems." + name)
		if error != "": return error
		var state: Dictionary = d[name]
		match name:
			"fault_injection":
				if float(state.get("cabin_pressure_psia", 0.0)) < 0.0:
					return "checkpoint systems.fault_injection.cabin_pressure_psia cannot be negative"
				var faults: Dictionary = state.get("active_faults", {})
				error = _map(faults, "object", "systems.fault_injection.active_faults")
				if error != "": return error
				for id in faults:
					if not Faults.valid_fault(id, faults[id]):
						return "checkpoint systems.fault_injection.active_faults has invalid fault or parameters: %s" % id
			"flight_evaluation":
				error = _evaluation(state)
			"guidance":
				error = _computer_sample(state)
				if error != "": return error
				if state.has("indicated_attitude"):
					var q: Array = state["indicated_attitude"]
					error = _vector(q, 4, "systems.guidance.indicated_attitude")
					if error != "": return error
					var attitude := Quaternion(q[0], q[1], q[2], q[3])
					if not attitude.is_finite() or not is_finite(attitude.length_squared()) or attitude.length_squared() <= 0.0:
						return "checkpoint systems.guidance.indicated_attitude must have finite nonzero length"
				if state.has("free_reference"):
					var f: Array = state["free_reference"]
					error = _vector(f, 4, "systems.guidance.free_reference")
					if error != "": return error
					var reference := Quaternion(f[0], f[1], f[2], f[3])
					if not reference.is_finite() or reference.length_squared() <= 0.0:
						return "checkpoint systems.guidance.free_reference must have finite nonzero length"
				if state.has("orb_rate_reference"):
					var o: Array = state["orb_rate_reference"]
					error = _vector(o, 4, "systems.guidance.orb_rate_reference")
					if error != "": return error
					var anchor := Quaternion(o[0], o[1], o[2], o[3])
					if not anchor.is_finite() or anchor.length_squared() <= 0.0:
						return "checkpoint systems.guidance.orb_rate_reference must have finite nonzero length"
					if not state.has("orb_rate_epoch_s"):
						return "checkpoint systems.guidance.orb_rate_reference needs orb_rate_epoch_s"
			"environmental_control":
				if state.has("previous_inputs"):
					error = _map(state["previous_inputs"], "bool", "systems.environmental_control.previous_inputs", [], owners[name].INPUT_CHANNELS)
			"event_timer":
				if state.has("previous_inputs"):
					var actions := ["start", "stop", "reset"]
					error = _map(state["previous_inputs"], "bool", "systems.event_timer.previous_inputs", actions, actions)
			"electrical":
				var keys: Array = owners[name].snapshot()["charge_ah"].keys()
				error = _map(state["charge_ah"], "number", "systems.electrical.charge_ah", keys, keys)
				if error != "": return error
				for source in owners[name].config["sources"]:
					var charge := float(state["charge_ah"][source["id"]])
					if charge < 0.0 or charge > float(source["capacity_ah"]):
						return "checkpoint systems.electrical.charge_ah.%s must be within battery capacity" % source["id"]
			"sequence_control":
				if state.has("abort_jett_delay_s") and float(state["abort_jett_delay_s"]) not in [7.0, 45.0]:
					return "checkpoint systems.sequence_control.abort_jett_delay_s must be 7 or 45"
				error = _map(state.get("latched", {}), "bool", "systems.sequence_control.latched")
				if error != "": return error
				if state.has("previous_inputs"):
					error = _map(state["previous_inputs"], "bool", "systems.sequence_control.previous_inputs", [], owners[name].INPUT_CHANNELS)
			"ace":
				var axes := ["pitch", "yaw", "roll"]
				if state.has("last_rate"):
					error = _map(state["last_rate"], "number", "systems.ace.last_rate", axes, axes)
					if error != "": return error
				error = _map(state["pulse_armed"], "bool", "systems.ace.pulse_armed", axes, axes)
				if error != "": return error
				error = _map(state["firing"], "integer", "systems.ace.firing", axes, axes)
				if error != "": return error
				for sign_value in state["firing"].values():
					if absf(float(sign_value)) > 1.0:
						return "checkpoint systems.ace.firing must contain -1, 0 or 1"
				error = _map(state["pulse_timer"], "number", "systems.ace.pulse_timer", [], dynamics.level.keys())
			"ground_network":
				error = _map(state["delivered"], "number", "systems.ground_network.delivered")
				if error != "": return error
				for key: String in state["delivered"]:
					if not key.is_valid_int() or str(int(key)) != key or int(key) < 0:
						return "checkpoint systems.ground_network.delivered requires nonnegative integer keys"
		if error != "": return error
	if owners.has("fault_injection") and owners.has("flight_evaluation"):
		var active: Variant = d.get("fault_injection", {}).get("active_faults")
		var starts: Variant = d.get("flight_evaluation", {}).get("active_faults")
		if active is Dictionary and starts is Dictionary:
			if starts.size() != active.size() or not starts.has_all(active.keys()):
				return "checkpoint systems.flight_evaluation.active_faults must match the injected faults"
	return ""


static func _evaluation(state: Dictionary) -> String:
	const PATH := "systems.flight_evaluation."
	var elapsed := float(state.get("total_time_s", 0.0))
	if elapsed < 0.0:
		return "checkpoint %stotal_time_s cannot be negative" % PATH
	for key in ["att_sample_count", "safety_violations"]:
		var count := float(state.get(key, 0))
		if count < 0.0 or count >= 9223372036854775808.0:
			return "checkpoint %s%s is out of range" % [PATH, key]
	var starts: Dictionary = state.get("active_faults", {})
	var error := _map(starts, "number", PATH + "active_faults", [], Faults.PARAMS.keys())
	if error != "": return error
	for id in starts:
		if float(starts[id]) < 0.0 or float(starts[id]) > elapsed:
			return "checkpoint %sactive_faults.%s must be within elapsed flight time" % [PATH, id]
	for duration in state.get("fault_response_times", []):
		if not is_number(duration) or float(duration) < 0.0:
			return "checkpoint %sfault_response_times must contain finite nonnegative durations" % PATH
	for note in state.get("debrief_notes", []):
		if not note is String:
			return "checkpoint %sdebrief_notes must contain strings" % PATH
	return ""


static func _computer_sample(state: Dictionary) -> String:
	var path := "systems.guidance"
	var mode := float(state.get("comp_mode_previous", -1))
	if mode < -1.0 or mode > 4.0:
		return "checkpoint %s.comp_mode_previous must be -1 through 4" % path
	var get_s := float(state.get("comp_sample_get", -1.0))
	if get_s < -1.0:
		return "checkpoint %s.comp_sample_get must be -1 or nonnegative" % path
	var sample: Dictionary = state.get("comp_sample", {})
	if sample.is_empty():
		return "" if get_s == -1.0 else "checkpoint %s empty computer sample must have GET -1" % path
	if get_s < 0.0:
		return "checkpoint %s computer sample must have a nonnegative GET" % path
	var program := preload("res://src/systems/orbit_adjust_program.gd")
	if not sample.get("status") is String or not program.STATUSES.has(sample.status):
		return "checkpoint %s.comp_sample.status is unknown" % path
	for key in program.RESULT_FIELDS:
		if not is_number(sample.get(key)):
			return "checkpoint %s.comp_sample.%s must be a finite number" % [path, key]
	if sample.status == "VALID" and (float(sample.perigee_alt_m) <= 0.0 or float(sample.apogee_alt_m) < float(sample.perigee_alt_m)):
		return "checkpoint %s.comp_sample apsides are invalid" % path
	return ""


static func _controls(d: Dictionary, owners: Dictionary) -> String:
	for id in d:
		if not id is String or not d[id] is Dictionary:
			return "checkpoint controls must map control IDs to objects"
		for prop in d[id]:
			if not CONTROL_FIELDS.has(prop):
				return "checkpoint controls.%s has an unknown property" % id
			if not _matches(d[id][prop], CONTROL_FIELDS[prop]):
				return "checkpoint controls.%s.%s must be %s" % [id, prop, CONTROL_FIELDS[prop]]
			if prop == "position_index" and (float(d[id][prop]) < 0.0 or float(d[id][prop]) >= 9223372036854775808.0):
				return "checkpoint controls.%s.position_index is out of range" % id
			if owners.has(id) and not CockpitLayout._has_property(owners[id], prop):
				return "checkpoint controls.%s has no property %s" % [id, prop]
			if owners.has(id):
				var current: Variant = owners[id].get(prop)
				if (current is bool and not d[id][prop] is bool) or (is_number(current) and not is_number(d[id][prop])):
					return "checkpoint controls.%s.%s has the wrong value type" % [id, prop]
				if prop == "position_index" and CockpitLayout._has_property(owners[id], "positions"):
					if float(d[id][prop]) >= float(owners[id].get("positions")):
						return "checkpoint controls.%s.position_index exceeds its detents" % id
	return ""
