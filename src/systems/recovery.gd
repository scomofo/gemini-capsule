## Landing system (ROADMAP M4D): drogue, pilot/main parachutes and two-point
## suspension. Deployments are MissionSequencer events accepted from the
## source-backed S/C-4 crew controls by SequenceControl. The 40K/10.6K
## barostat indications are cues only; this system contains no altitude-driven
## automatic chute backup. Canopy reefing/cutter timing follows SEDR 300
## XII; drag areas and inflation ramps remain explicit simulator estimates.
## All deployment progress is derived from accepted event GETs, including
## after a checkpoint restore. No independent countdown can restart.
##
## Reads:  mission.event_get.* deployment/release history, dyn.landed
## Writes: recovery.cd_s (m²), recovery.hang_deg (or null), recovery.drogue,
##         recovery.main, recovery.landing_att, recovery.splashdown_get_s,
##         recovery.*_stage, recovery.pilot_attached, recovery.rr_separated,
##         recovery.main_full_open
extends Node

## Numerical boundary tolerance for JSON round trips, not a physical delay.
const TIME_EPSILON := 1e-9

var cfg: Dictionary = {}
var splashdown_get: float = -1.0


func _ready() -> void:
	var f := FileAccess.open("res://assets/data/spacecraft/aero.json", FileAccess.READ)
	cfg = JSON.parse_string(f.get_as_text())["chutes"]
	Bus.set_value("recovery.hang_deg", null)
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func _age(event: String) -> float:
	var fired = Bus.get_value("mission.event_get." + event, null)
	if fired == null:
		return -1.0
	var age := SimClock.get_seconds - float(fired)
	return 0.0 if absf(age) <= TIME_EPSILON else age


func _canopy(event: String, chute: Dictionary) -> Dictionary:
	var age := _age(event)
	if age < 0.0:
		return {"stage": "stowed", "cd_s": 0.0}
	var delay := float(chute["disreef_after_s"])
	var inflate := float(chute["inflate_s"])
	var reefed := float(chute["reefed_cd_s_m2"])
	if age + TIME_EPSILON < delay:
		var k := clampf(age / inflate, 0.0, 1.0)
		return {"stage": "reefed", "cd_s": reefed * k * k}
	var k := clampf((age - delay) / inflate, 0.0, 1.0)
	# Start disreefing at the attained area, not at zero: cutter action must
	# not momentarily remove drag. The ramp is a surrogate, not an opening-load law.
	var initial := reefed * pow(clampf(delay / inflate, 0.0, 1.0), 2.0)
	return {"stage": "open" if age + TIME_EPSILON >= delay + inflate else "disreefing",
		"cd_s": lerpf(initial, float(chute["cd_s_m2"]), k * k)}


func tick(_dt: float) -> void:
	var drogue := _canopy("drogue", cfg["drogue"])
	var main := _canopy("main", cfg["main"])
	var pilot_age := _age("pilot_chute")
	var pilot_stage := "stowed"
	if pilot_age >= 0.0:
		pilot_stage = "reefed" if pilot_age + TIME_EPSILON < float(cfg["pilot"]["disreef_after_s"]) else "open"
	var separated := _event_reached("sep_rr")
	# Normal PARA extracts the pilot using the disconnected drogue. EMERG
	# also cuts its apex connection. Neither route leaves the old drogue
	# acting directly on the landing module during the pilot/R&R interval.
	var drogue_released := _event_reached("drogue_release") or _event_reached("emergency_drogue") or separated or _event_reached("main")
	# SEDR 300 IV 4-59 / XII 12-18: after splashdown, PARA JETT releases
	# the main parachute's forward/aft bridles. MissionSequencer owns the accepted
	# one-shot event; keep its history and suppress all retained canopy/hang
	# effects so neither an older drogue event nor restore can reattach them.
	var released := _event_reached("para_jett")
	if drogue_released or released:
		drogue = {"stage": "released", "cd_s": 0.0}
	if released:
		main = {"stage": "released", "cd_s": 0.0}
	# Pilot attachment/stage is now explicit, but its aerodynamic force is
	# still uncalibrated and omitted. After sep_rr it belongs to the discarded
	# R&R section, including its later six-second disreefing.
	var pilot_attached := pilot_age >= 0.0 and not separated and not _event_reached("main") and not released
	var cd_s := float(main["cd_s"]) + float(drogue["cd_s"])
	Bus.set_value("recovery.cd_s", cd_s)
	Bus.set_value("recovery.drogue", drogue["stage"] not in ["stowed", "released"])
	Bus.set_value("recovery.main", main["stage"] not in ["stowed", "released"])
	Bus.set_value("recovery.drogue_stage", drogue["stage"])
	Bus.set_value("recovery.pilot_stage", pilot_stage)
	Bus.set_value("recovery.pilot_attached", pilot_attached)
	Bus.set_value("recovery.rr_separated", separated)
	Bus.set_value("recovery.main_stage", main["stage"])
	Bus.set_value("recovery.main_full_open", main["stage"] == "open")
	var landing := _event_reached("landing_att") and not released
	Bus.set_value("recovery.landing_att", landing)
	Bus.set_value("recovery.hang_deg", float(cfg["landing_attitude_hang_deg"]) if landing else null)
	if bool(Bus.get_value("dyn.landed", false)) and splashdown_get < 0.0:
		splashdown_get = SimClock.get_seconds
	Bus.set_value("recovery.splashdown_get_s", splashdown_get)


func _event_reached(event: String) -> bool:
	return _age(event) >= 0.0


func snapshot() -> Dictionary:
	return {"splashdown_get": splashdown_get}


func restore(d: Dictionary) -> void:
	splashdown_get = float(d["splashdown_get"])
