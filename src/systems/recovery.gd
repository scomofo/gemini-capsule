## Landing system (ROADMAP M4D): drogue, pilot/main parachutes and two-point
## suspension. Deployments are MissionSequencer events accepted from the
## source-backed S/C-4 crew controls by SequenceControl. The 40K/10.6K
## barostat indications are cues only; this system contains no altitude-driven
## automatic chute backup. It turns accepted events into drag area with an
## inflation ramp and the hang attitude, and records splashdown.
##
## Reads:  mission.event_get.drogue|main|landing_att, dyn.landed
## Writes: recovery.cd_s (m²), recovery.hang_deg (or null), recovery.drogue,
##         recovery.main, recovery.landing_att, recovery.splashdown_get_s
extends Node

var cfg: Dictionary = {}
var splashdown_get: float = -1.0


func _ready() -> void:
	var f := FileAccess.open("res://assets/data/spacecraft/aero.json", FileAccess.READ)
	cfg = JSON.parse_string(f.get_as_text())["chutes"]
	Bus.set_value("recovery.hang_deg", null)
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func _ramp(event: String, chute: Dictionary) -> float:
	var fired = Bus.get_value("mission.event_get." + event, null)
	if fired == null:
		return 0.0
	var since := SimClock.get_seconds - float(fired)
	if since < 0.0:
		return 0.0
	var k := clampf(since / float(chute["inflate_s"]), 0.0, 1.0)
	return float(chute["cd_s_m2"]) * k * k


func tick(_dt: float) -> void:
	var drogue := _ramp("drogue", cfg["drogue"])
	var main := _ramp("main", cfg["main"])
	# The drogue is released as the main deploys.
	var cd_s := main if main > 0.0 else drogue
	Bus.set_value("recovery.cd_s", cd_s)
	Bus.set_value("recovery.drogue", drogue > 0.0 and main <= 0.0)
	Bus.set_value("recovery.main", main > 0.0)
	var landing := Bus.get_value("mission.event_get.landing_att", null) != null
	Bus.set_value("recovery.landing_att", landing)
	Bus.set_value("recovery.hang_deg", float(cfg["landing_attitude_hang_deg"]) if landing else null)
	if bool(Bus.get_value("dyn.landed", false)) and splashdown_get < 0.0:
		splashdown_get = SimClock.get_seconds
	Bus.set_value("recovery.splashdown_get_s", splashdown_get)


func snapshot() -> Dictionary:
	return {"splashdown_get": splashdown_get}


func restore(d: Dictionary) -> void:
	splashdown_get = float(d["splashdown_get"])
