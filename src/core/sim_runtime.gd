## Owns the set of truth owners for one running mission and implements the
## snapshot/restore contract across them (ARCHITECTURE.md §10-§11). Used by
## main.gd and, headless, by procedure and scenario tests.
class_name SimRuntime
extends RefCounted

const SCHEMA_VERSION := 1
const CHECKPOINT_REQUIRED_SECTIONS := ["clock", "mission", "dynamics", "systems"]
const CheckpointValidation := preload("res://src/core/checkpoint_validation.gd")

var mission: Mission
var dynamics: Dynamics
var sequencer: MissionSequencer
var systems: Dictionary = {}
var controls: Dictionary = {}
var cabin: Node3D
## Display systems outside the checkpoint set (FlightDirector, Ivi); they
## republish from the restored bus, the IVI with blank counters.
var displays: Dictionary = {}
var last_checkpoint_error: String = ""
## Optional crew bookmarks travel in the same atomic save as the spacecraft.
## They never affect the deterministic snapshot or checkpoint validation.
var restored_guidance: Dictionary = {}


## Use the same fault, evaluation and checkpoint owners in the cockpit and
## in synchronous training runs. Physics-only fixtures can omit both.
func attach_training(parent: Node) -> void:
	if systems.has("fault_injection"):
		return
	var faults := FaultInjection.new()
	var evaluation := FlightEvaluation.new()
	faults.name = "FaultInjection"
	evaluation.name = "FlightEvaluation"
	faults.flight_evaluation = evaluation
	parent.add_child(faults)
	parent.add_child(evaluation)
	systems["fault_injection"] = faults
	systems["flight_evaluation"] = evaluation


static func build(parent: Node, mission_path: String = "", with_cabin: bool = true) -> SimRuntime:
	var rt := SimRuntime.new()
	rt.mission = Mission.load_file(mission_path) if mission_path != "" else Mission.load_default()
	rt.dynamics = Dynamics.new()
	rt.dynamics.name = "Dynamics"
	parent.add_child(rt.dynamics)
	rt.sequencer = MissionSequencer.new()
	rt.sequencer.name = "MissionSequencer"
	rt.sequencer.mission = rt.mission
	rt.sequencer.dynamics = rt.dynamics
	parent.add_child(rt.sequencer)
	for pair in [
		["electrical", "res://src/systems/electrical.gd"],
		["environmental_control", "res://src/systems/environmental_control.gd"],
		["sequence_control", "res://src/systems/sequence_control.gd"],
		["guidance", "res://src/systems/guidance.gd"],
		["ace", "res://src/systems/ace.gd"],
		["retro", "res://src/systems/retro.gd"],
		["recovery", "res://src/systems/recovery.gd"],
		["ground_network", "res://src/systems/ground_network.gd"],
		["historical_comms", "res://src/systems/comms.gd"],
		["event_timer", "res://src/systems/event_timer.gd"],
	]:
		var n: Node = load(pair[1]).new()
		n.name = pair[0].capitalize()
		if pair[0] == "guidance":
			n.configure_computer(rt.mission)
		parent.add_child(n)
		rt.systems[pair[0]] = n
	rt.sequencer.event_fired.connect(rt._on_mission_event)
	var flight_director: Node = load("res://src/systems/flight_director.gd").new()
	flight_director.name = "FlightDirector"
	parent.add_child(flight_director)
	rt.displays["flight_director"] = flight_director
	var ivi: Node = load("res://src/systems/ivi.gd").new()
	ivi.name = "Ivi"
	parent.add_child(ivi)
	rt.displays["ivi"] = ivi
	if with_cabin:
		rt.cabin = load("res://scenes/cabin/cabin_blockout.tscn").instantiate()
		rt.cabin.name = "CabinBlockout"
		parent.add_child(rt.cabin)
		var layout := CockpitLayout.load_default()
		assert(layout.validate(rt.cabin.datum), "\n".join(layout.errors))
		var made := layout.build(rt.cabin)
		for id in made:
			if made[id] is ControlBase:
				rt.controls[id] = made[id]
	return rt


static func from_nodes(mission: Mission, dynamics: Dynamics, sequencer: MissionSequencer, systems: Dictionary, controls: Dictionary = {}) -> SimRuntime:
	var rt := SimRuntime.new()
	rt.mission = mission
	rt.dynamics = dynamics
	rt.sequencer = sequencer
	rt.systems = systems
	rt.controls = controls
	rt.systems["guidance"].configure_computer(mission)
	rt.sequencer.event_fired.connect(rt._on_mission_event)
	return rt


func _on_mission_event(id: String) -> void:
	if id == "liftoff":
		# A launch command may arrive between fixed ticks, immediately after a
		# battery/breaker change. Resolve the live feed without draining charge.
		systems["electrical"].tick(0.0)
		systems["event_timer"].on_liftoff()


func snapshot() -> Dictionary:
	var sys := {}
	for k in systems:
		sys[k] = systems[k].snapshot()
	var ctl := {}
	for id in controls:
		var c: Node = controls[id]
		for prop in ["position_index", "closed", "value", "guard_open"]:
			if CockpitLayout._has_property(c, prop):
				if not ctl.has(id):
					ctl[id] = {}
				ctl[id][prop] = c.get(prop)
	return {
		"schema_version": SCHEMA_VERSION,
		"mission_id": mission.id(),
		"mission_data_version": mission.data.get("data_version", 0),
		"clock": SimClock.snapshot(),
		"mission": sequencer.snapshot(),
		"dynamics": dynamics.snapshot(),
		"systems": sys,
		"controls": ctl,
		"bus": _bus_commands(),
	}


func _bus_commands() -> Dictionary:
	var out := {}
	for c in Bus.channels():
		# ctl.* includes ctl.guid.bank_mode, a row-less test/dev channel with
		# no cockpit control (guidance.gd STAND-IN BANK LAW).
		if c.begins_with("ctl.") or c == "guid.bank_cmd_deg":
			out[c] = Bus.get_value(c)
	return out


func validate_checkpoint(value: Variant) -> String:
	if not value is Dictionary:
		return "checkpoint root must be a JSON object"
	var d: Dictionary = value
	if not d.has("schema_version"):
		return "checkpoint is missing schema_version"
	if not CheckpointValidation.is_integer(d["schema_version"]):
		return "checkpoint schema_version must be a finite integer"
	if d["schema_version"] != SCHEMA_VERSION:
		return "checkpoint schema %s is incompatible with runtime schema %d" % [d["schema_version"], SCHEMA_VERSION]
	if not d.has("mission_id"):
		return "checkpoint is missing mission_id"
	if not d["mission_id"] is String:
		return "checkpoint mission_id must be a string"
	if String(d["mission_id"]) != mission.id():
		return "checkpoint is for mission %s, not %s" % [d["mission_id"], mission.id()]
	if not d.has("mission_data_version"):
		return "checkpoint is missing mission_data_version"
	if not CheckpointValidation.is_integer(d["mission_data_version"]):
		return "checkpoint mission_data_version must be a finite integer"
	var expected_version = mission.data.get("data_version", 0)
	if d["mission_data_version"] != expected_version:
		return "checkpoint mission data version %s is incompatible with version %s" % [d["mission_data_version"], expected_version]
	for section in CHECKPOINT_REQUIRED_SECTIONS:
		if not d.get(section) is Dictionary:
			return "checkpoint section %s must be a JSON object" % section
	if d.has("bus") and not d["bus"] is Dictionary:
		return "checkpoint section bus must be a JSON object"
	if d.has("controls") and not d["controls"] is Dictionary:
		return "checkpoint section controls must be a JSON object"
	return CheckpointValidation.validate(d, mission, dynamics, systems, controls)


func restore(value: Variant) -> bool:
	var validation_error := validate_checkpoint(value)
	if validation_error != "":
		return _checkpoint_failed(validation_error)
	var d: Dictionary = value
	var was_paused := SimClock.paused
	SimClock.paused = true
	Bus.reset_values_only()
	for c in d.get("bus", {}):
		Bus.set_value(c, d["bus"][c])
	SimClock.restore(d["clock"])
	sequencer.restore(d["mission"])
	# Publish navigation first. Forces need the restored actuator latches,
	# retro motors and canopy area before any subscriber sees the sample.
	dynamics.restore(d["dynamics"], true)
	# Every installed owner must replace its old state. Validation only permits
	# missing sections for training systems added after the first checkpoints.
	for k in systems:
		var state: Dictionary = d["systems"].get(k, {})
		if k == "fault_injection" and systems.has("flight_evaluation"):
			var timers: Dictionary = d["systems"].get("flight_evaluation", {}).get("active_faults", {})
			systems[k].restore(state, timers)
			continue
		if k == "flight_evaluation" and systems.has("fault_injection"):
			# A partial save may carry faults but no timers, or the reverse.
			# Time only faults actually restored, starting missing timers now.
			var starts := {}
			for id in d["systems"].get("fault_injection", {}).get("active_faults", {}):
				starts[id] = state.get("active_faults", {}).get(id, state.get("total_time_s", 0.0))
			state = state.duplicate()
			state["active_faults"] = starts
		systems[k].restore(state)
	for id in d.get("controls", {}):
		if controls.has(id):
			for prop in d["controls"][id]:
				controls[id].set(prop, d["controls"][id][prop])
	# Sparse/headless checkpoints may omit installed control properties.
	# Keep each newly mapped OAMS handle consistent with the restored bus;
	# absent circuit state has the same closed default as Dynamics.
	for number in range(1, 17):
		var id := "CbOamsTca%d" % number
		if not controls.has(id) or d.get("controls", {}).get(id, {}).has("closed"):
			continue
		var breaker: Node = controls[id]
		breaker.set("closed", bool(Bus.get_value(breaker.get("channel"), breaker.get("initial_closed"))))
	# CB8-14 and the overhead LIGHTS ATT IND / OAMS CNTL PROP / CABIN FAN
	# breakers restore from the bus, or their closed default when a sparse
	# save predates them.
	for id in ["CbEventTimer", "CbAttIndLights", "CbOamsCntlProp", "CbCabinFan"]:
		if not controls.has(id) or d.get("controls", {}).get(id, {}).has("closed"):
			continue
		var breaker: Node = controls[id]
		breaker.set("closed", bool(Bus.get_value(breaker.get("channel"), breaker.get("initial_closed"))))
	# Sparse checkpoints still carry the platform/indicator switches on the bus.
	# Value-mapped selectors restore from their published values.
	for id in ["AttIndCmd", "AttIndPlt", "AcPower", "SuitFanSel", "DcdcConv", "MainBatt1", "MainBatt2", "MainBatt3", "MainBatt4"]:
		if not controls.has(id) or d.get("controls", {}).get(id, {}).has("position_index"):
			continue
		var selector: Node = controls[id]
		var restored := int(Bus.get_value(selector.channel, selector.value_at(selector.initial_position)))
		for i in selector.positions:
			if selector.value_at(i) == restored:
				selector.set_position_index(i)
	if controls.has("PlatformMode") and not d.get("controls", {}).get("PlatformMode", {}).has("position_index"):
		var selector: Node = controls["PlatformMode"]
		selector.set("position_index", selector.position_of_value(int(Bus.get_value("ctl.platform.mode", 0))))
	for id in controls:
		var control: Node = controls[id]
		if not id.begins_with("CbSeqFeed") or d.get("controls", {}).get(id, {}).has("closed"):
			continue
		control.set("closed", bool(Bus.get_value(control.get("channel"), true)))
	# Headless/sparse snapshots still carry the mechanical reset contact on
	# the bus. Its visible grip must agree, or the next pull/release can stick.
	if controls.has("O2Recock") and not d.get("controls", {}).get("O2Recock", {}).has("value"):
		var handle: Node = controls["O2Recock"]
		handle.set("value", bool(Bus.get_value(handle.get("channel"), false)))
	for k in systems:
		var sys_node: Node = systems[k]
		if sys_node.has_method("publish_state"):
			sys_node.publish_state()
		else:
			sys_node.tick(0.0)
	var launch_g := float(mission.ascent_row(SimClock.get_seconds)["accel_g"]) if sequencer.phase == "launch" else 0.0
	dynamics.reconcile_availability(launch_g)
	for k in displays:
		displays[k].publish_state()
	SimClock.paused = was_paused
	restored_guidance = d.guidance if d.get("guidance") is Dictionary else {}
	return _checkpoint_succeeded()


static func to_json(d: Dictionary) -> String:
	return JSON.stringify(d, "  ")


static func from_json(text: String) -> Variant:
	return JSON.parse_string(text)


func save_checkpoint(path: String, provenance: String = "simulation_checkpoint", guidance: Dictionary = {}) -> bool:
	# A preceding interrupted save may have left only the backup. Recover it
	# before touching any transaction files, including on a subsequent save.
	if not _recover_checkpoint(path):
		return false
	var d := snapshot()
	d["provenance"] = provenance
	if not guidance.is_empty():
		d["guidance"] = guidance
	var text := to_json(d)
	var temp_path := path + ".tmp"
	var backup_path := path + ".bak"
	var temp_global := ProjectSettings.globalize_path(temp_path)
	var path_global := ProjectSettings.globalize_path(path)
	var backup_global := ProjectSettings.globalize_path(backup_path)
	DirAccess.remove_absolute(temp_global)
	var f := FileAccess.open(temp_path, FileAccess.WRITE)
	if f == null:
		return _checkpoint_failed("cannot open temporary checkpoint %s for writing (error %d)" % [temp_path, FileAccess.get_open_error()])
	f.store_string(text)
	f.flush()
	var write_error := f.get_error()
	f.close()
	if write_error != OK:
		DirAccess.remove_absolute(temp_global)
		return _checkpoint_failed("cannot write temporary checkpoint %s (error %d)" % [temp_path, write_error])
	var verify := _read_checkpoint(temp_path)
	if not verify["ok"]:
		DirAccess.remove_absolute(temp_global)
		return _checkpoint_failed("temporary checkpoint verification failed: " + String(verify["error"]))
	var validation_error := validate_checkpoint(verify["checkpoint"])
	if validation_error != "":
		DirAccess.remove_absolute(temp_global)
		return _checkpoint_failed("temporary checkpoint verification failed: " + validation_error)
	DirAccess.remove_absolute(backup_global)
	var had_previous := FileAccess.file_exists(path)
	if had_previous:
		var backup_error := DirAccess.rename_absolute(path_global, backup_global)
		if backup_error != OK:
			DirAccess.remove_absolute(temp_global)
			return _checkpoint_failed("cannot preserve previous checkpoint %s (error %d)" % [path, backup_error])
	var replace_error := DirAccess.rename_absolute(temp_global, path_global)
	if replace_error != OK:
		var rollback_error := OK
		if had_previous:
			rollback_error = DirAccess.rename_absolute(backup_global, path_global)
		DirAccess.remove_absolute(temp_global)
		if rollback_error != OK:
			return _checkpoint_failed("cannot install checkpoint %s (error %d); previous checkpoint retained at %s (recovery error %d)" % [path, replace_error, backup_path, rollback_error])
		return _checkpoint_failed("cannot install checkpoint %s (error %d)" % [path, replace_error])
	DirAccess.remove_absolute(backup_global)
	return _checkpoint_succeeded()


func load_checkpoint(path: String) -> bool:
	if not _recover_checkpoint(path):
		return false
	var result := _read_checkpoint(path)
	if not result["ok"]:
		return _checkpoint_failed(result["error"])
	return restore(result["checkpoint"])


func _recover_checkpoint(path: String) -> bool:
	# Recover the previous complete file if the process stopped after moving it
	# aside but before installing the verified replacement.
	var path_global := ProjectSettings.globalize_path(path)
	var backup_global := ProjectSettings.globalize_path(path + ".bak")
	if not FileAccess.file_exists(path) and FileAccess.file_exists(path + ".bak"):
		var recovery_error := DirAccess.rename_absolute(backup_global, path_global)
		if recovery_error != OK:
			return _checkpoint_failed("cannot recover previous checkpoint %s (error %d)" % [path, recovery_error])
	return true


func _read_checkpoint(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {"ok": false, "error": "cannot open checkpoint %s (error %d)" % [path, FileAccess.get_open_error()]}
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	var parse_error := json.parse(text)
	if parse_error != OK:
		return {"ok": false, "error": "invalid checkpoint JSON at line %d: %s" % [json.get_error_line(), json.get_error_message()]}
	if not json.data is Dictionary:
		return {"ok": false, "error": "checkpoint root must be a JSON object"}
	return {"ok": true, "checkpoint": json.data, "error": ""}


func _checkpoint_failed(message: String) -> bool:
	last_checkpoint_error = message
	Bus.set_value("checkpoint.ok", false)
	Bus.set_value("checkpoint.error", message)
	return false


func _checkpoint_succeeded() -> bool:
	last_checkpoint_error = ""
	Bus.set_value("checkpoint.ok", true)
	Bus.set_value("checkpoint.error", "")
	return true
