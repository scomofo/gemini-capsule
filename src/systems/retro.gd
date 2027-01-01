## Retrograde rocket system (ROADMAP M4C). Each motor burns for its burn
## time from the GET at which the sequencer fired its event; the total
## thrust is published as a body force that Dynamics applies. Delta-v is
## integrated from the applied acceleration.
##
## Reads:  mission.event_get.retro_<n> (GET each motor was fired), dyn.mass_kg
## Writes: retro.motor.<id>.on, retro.thrust_n, retro.force_body (Vector3),
##         retro.mass_flow_kg_s (solid propellant leaving, thrust / (Isp g0)),
##         retro.delta_v_mps, retro.complete
extends Node

const DEFAULT_PATH := "res://assets/data/spacecraft/retro.json"

var config: Dictionary = {}
var delta_v: float = 0.0


func _ready() -> void:
	if config.is_empty():
		var f := FileAccess.open(DEFAULT_PATH, FileAccess.READ)
		config = JSON.parse_string(f.get_as_text())
	SimClock.add_ticker(tick, SimClock.Stage.SYSTEMS)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func tick(dt: float) -> void:
	var t := SimClock.get_seconds
	var thrust := 0.0
	var all_done := true
	for m in config["motors"]:
		var fired = Bus.get_value("mission.event_get.%s" % m["id"], null)
		var on := false
		if fired != null:
			var since := t - float(fired)
			on = since >= 0.0 and since < float(m["burn_s"])
			if since < float(m["burn_s"]):
				all_done = false
		else:
			all_done = false
		# The sequencer records the ignition command. A failed grain leaves
		# the event intact but contributes no thrust or propellant flow.
		var scale := 1.0
		if on and m.id == "retro_3":
			if FaultInjection.engaged("retro_3_out"):
				on = false
			elif FaultInjection.engaged("retro_3_partial"):
				scale = 0.5
		if on:
			thrust += float(m["thrust_n"]) * scale
		Bus.set_value("retro.motor.%s.on" % m["id"], on)
	var dir: Array = config["direction_body"]
	var force := Vector3(float(dir[0]), float(dir[1]), float(dir[2])) * thrust
	var mass := float(Bus.get_value("dyn.mass_kg", 1.0))
	if thrust > 0.0 and mass > 0.0:
		delta_v += thrust / mass * dt
	Bus.set_value("retro.thrust_n", thrust)
	Bus.set_value("retro.mass_flow_kg_s", Units.mass_flow(thrust, float(config.get("isp_s", 230.0))))
	Bus.set_value("retro.force_body", force)
	Bus.set_value("retro.delta_v_mps", delta_v)
	Bus.set_value("retro.complete", all_done)


func snapshot() -> Dictionary:
	return {"delta_v": delta_v}


func restore(d: Dictionary) -> void:
	delta_v = float(d["delta_v"])
