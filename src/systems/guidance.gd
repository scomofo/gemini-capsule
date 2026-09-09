## Guidance references (ROADMAP M4C subset): the platform target attitude
## for PLATFORM mode and the RETRO ATT indication. Orbit-rate reference is
## the LVLH-aligned body (identity); RETRO ATT ALIGN selects the retro
## attitude from retro.json.
##
## Reads:  ctl.guid.retro_align (0/1), guid.att.lvlh, ctl.guid.bank_mode
## Writes: guid.platform.target (Quaternion), guid.retro_att_ok (bool),
##         guid.att_error_deg, guid.bank_cmd_deg (RE-ENT mode bank command:
##         0 LIFT UP, 1 HALF LIFT (bank 60), 2 LIFT DOWN; a stand-in for the
##         onboard re-entry guidance, which is out of scope for v1.0)
extends Node

var retro_cfg: Dictionary = {}


func _ready() -> void:
	var f := FileAccess.open("res://assets/data/spacecraft/retro.json", FileAccess.READ)
	retro_cfg = JSON.parse_string(f.get_as_text())
	SimClock.add_ticker(tick, SimClock.Stage.POWER_GUIDANCE)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func retro_attitude() -> Quaternion:
	var ra: Dictionary = retro_cfg["retro_attitude"]
	return (Quaternion(Vector3(0, 0, 1), deg_to_rad(float(ra["yaw_deg"])))
		* Quaternion(Vector3(0, 1, 0), deg_to_rad(float(ra["pitch_deg"])))).normalized()


func tick(_dt: float) -> void:
	var align := int(Bus.get_value("ctl.guid.retro_align", 0)) == 1
	var target := retro_attitude() if align else Quaternion.IDENTITY
	Bus.set_value("guid.platform.target", target)
	var cur = Bus.get_value("guid.att.lvlh", null)
	if cur is Quaternion:
		var err: Quaternion = ((cur as Quaternion).inverse() * retro_attitude()).normalized()
		var ang := rad_to_deg(absf(err.get_angle()))
		if ang > 180.0:
			ang = 360.0 - ang
		Bus.set_value("guid.att_error_deg", ang)
		Bus.set_value("guid.retro_att_ok", ang <= float(retro_cfg["retro_att_tolerance_deg"]))
	var bank_mode := int(Bus.get_value("ctl.guid.bank_mode", 0))
	Bus.set_value("guid.bank_cmd_deg", [0.0, 60.0, 180.0][clampi(bank_mode, 0, 2)])


func snapshot() -> Dictionary:
	return {}


func restore(_d: Dictionary) -> void:
	pass
