## Owns the set of truth owners for one running mission and implements the
## snapshot/restore contract across them (ARCHITECTURE.md §10-§11). Used by
## main.gd and, headless, by procedure and scenario tests.
class_name SimRuntime
extends RefCounted

const SCHEMA_VERSION := 1

var mission: Mission
var dynamics: Dynamics
var sequencer: MissionSequencer
var systems: Dictionary = {}      # name -> Node with snapshot()/restore()
var controls: Dictionary = {}     # cockpit id -> control node
var cabin: Node3D


## Build every truth owner under [param parent]. With [param with_cabin]
## the cabin and its data-driven controls are created so procedures can
## act through real control nodes.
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
	for pair in [["electrical", "res://src/systems/electrical.gd"], ["guidance", "res://src/systems/guidance.gd"], ["ace", "res://src/systems/ace.gd"], ["retro", "res://src/systems/retro.gd"], ["recovery", "res://src/systems/recovery.gd"], ["ground_network", "res://src/systems/ground_network.gd"], ["historical_comms", "res://src/systems/comms.gd"], ["event_timer", "res://src/systems/event_timer.gd"]]:
		var n: Node = load(pair[1]).new()
		n.name = pair[0].capitalize()
		parent.add_child(n)
		rt.systems[pair[0]] = n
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


## Wrap truth owners that already exist in a scene (main.tscn).
static func from_nodes(mission: Mission, dynamics: Dynamics, sequencer: MissionSequencer, systems: Dictionary, controls: Dictionary = {}) -> SimRuntime:
	var rt := SimRuntime.new()
	rt.mission = mission
	rt.dynamics = dynamics
	rt.sequencer = sequencer
	rt.systems = systems
	rt.controls = controls
	return rt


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


## Command channels (ctl.*, guid.bank_cmd_deg) that have no owning control
## node in a headless runtime still need to survive a restore.
func _bus_commands() -> Dictionary:
	var out := {}
	for c in Bus.channels():
		if c.begins_with("ctl.") or c == "guid.bank_cmd_deg":
			out[c] = Bus.get_value(c)
	return out


## Two-phase restore (ARCHITECTURE.md §11.4): load truth while paused, then
## republish. No subsystem ticks in between.
func restore(d: Dictionary) -> void:
	assert(int(d["schema_version"]) == SCHEMA_VERSION)
	assert(d["mission_id"] == mission.id(), "checkpoint is for mission %s" % d["mission_id"])
	var was_paused := SimClock.paused
	SimClock.paused = true
	Bus.reset_values_only()
	for c in d.get("bus", {}):
		Bus.set_value(c, d["bus"][c])
	SimClock.restore(d["clock"])
	sequencer.restore(d["mission"])
	dynamics.restore(d["dynamics"])
	for k in d["systems"]:
		if systems.has(k):
			systems[k].restore(d["systems"][k])
	for id in d.get("controls", {}):
		if controls.has(id):
			for prop in d["controls"][id]:
				controls[id].set(prop, d["controls"][id][prop])
	# Phase 2 (ARCHITECTURE.md §11.4): republish a complete Bus state without
	# advancing time, so nothing reads defaults between a restore and the
	# next step. A system either publishes explicitly or ticks with dt = 0.
	for k in systems:
		var sys_node: Node = systems[k]
		if sys_node.has_method("publish_state"):
			sys_node.publish_state()
		else:
			sys_node.tick(0.0)
	SimClock.paused = was_paused


static func to_json(d: Dictionary) -> String:
	return JSON.stringify(d, "  ")


static func from_json(text: String) -> Dictionary:
	var parsed = JSON.parse_string(text)
	assert(parsed is Dictionary)
	return parsed


func save_checkpoint(path: String, provenance: String = "simulation_checkpoint") -> void:
	var d := snapshot()
	d["provenance"] = provenance
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(to_json(d))


func load_checkpoint(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	assert(f != null, "cannot open " + path)
	restore(from_json(f.get_as_text()))
