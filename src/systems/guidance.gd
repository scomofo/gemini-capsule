## Guidance references (ROADMAP M4C subset): the platform target attitude
## for PLATFORM mode and the RETRO ATT indication. Orbit-rate reference is
## the LVLH-aligned body (identity); RETRO ATT ALIGN selects the retro
## attitude from retro.json.
##
## Reads:  ctl.guid.retro_align (0/1), guid.att.lvlh, ctl.guid.bank_mode,
##         ctl.comp.mode (COMPUTER MODE detent), ctl.comp.start (START COMP),
##         elec.load.computer.powered
## Writes: guid.platform.target (Quaternion), guid.retro_att_ok (bool),
##         guid.att_error_deg, guid.bank_cmd_deg (RE-ENT mode bank command:
##         0 LIFT UP, 1 HALF LIFT (bank 60), 2 LIFT DOWN; a stand-in for the
##         onboard re-entry guidance, which is out of scope for v1.0),
##         guid.comp.mode (selected detent label), guid.comp.running (START
##         COMP latched while the computer is powered), guid.comp.mode_implemented
##         (always false: no computer mode has a control law yet; the Gemini IV
##         flown re-entry did not use the computer either, mission.json
##         'reentry_flown')
extends Node

## Physical COMPUTER MODE detents in spec order (C_COMP_MODE).
const COMP_MODES := ["PRE-LN", "ASC", "CTCH-UP", "RNDZ", "RE-ENT"]

var retro_cfg: Dictionary = {}
var comp_running: bool = false
var _start_prev := false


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
	# Computer mode selector and START COMP: a physical inventory, not a computer.
	var comp_powered := bool(Bus.get_value("elec.load.computer.powered", false))
	var start_now := bool(Bus.get_value("ctl.comp.start", false))
	if start_now and not _start_prev and comp_powered:
		comp_running = true
	_start_prev = start_now
	if not comp_powered:
		comp_running = false
	publish_state()


## Publish restored state without sampling START or emitting a transient
## running indication. Pending input belongs to the next real tick.
func publish_state() -> void:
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
	var comp_mode := clampi(int(Bus.get_value("ctl.comp.mode", 0)), 0, COMP_MODES.size() - 1)
	Bus.set_value("guid.comp.mode", COMP_MODES[comp_mode])
	Bus.set_value("guid.comp.running", comp_running)
	Bus.set_value("guid.comp.mode_implemented", false)

func snapshot() -> Dictionary:
	return {"comp_running": comp_running, "start_previous": _start_prev}


func restore(d: Dictionary) -> void:
	comp_running = bool(d.get("comp_running", false))
	# Preserve pending edges in new saves. Legacy saves synchronize held
	# input so restoring cannot manufacture a START press.
	_start_prev = bool(d.get("start_previous", Bus.get_value("ctl.comp.start", false)))
