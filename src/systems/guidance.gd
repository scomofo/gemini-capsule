## Guidance references (ROADMAP M4C subset): the platform target attitude
## for PLATFORM mode and the RETRO ATT indication. Orbit-rate reference is
## the LVLH-aligned body (identity); RETRO ATT ALIGN selects the retro
## attitude from retro.json.
##
## Reads:  ctl.guid.retro_align (0/1), guid.att.lvlh, ctl.guid.bank_mode,
##         ctl.comp.mode (COMPUTER MODE detent), ctl.comp.start (START COMP),
##         elec.load.computer/platform/att_ind.powered
## Writes: guid.platform.target (Quaternion or null), guid.platform.valid,
##         guid.indicator.attitude (held Quaternion), guid.indicator.valid,
##         guid.retro_att_ok (bool),
##         guid.att_error_deg, guid.bank_cmd_deg (RE-ENT mode bank command:
##         0 LIFT UP, 1 HALF LIFT (bank 60), 2 LIFT DOWN; a stand-in for the
##         onboard re-entry guidance, which is out of scope for v1.0),
##         guid.comp.mode (selected detent label), guid.comp.running (START
##         COMP latched while the computer is powered), guid.comp.mode_implemented
##         (whole modes remain incomplete). ASC now runs its orbit-adjust
##         subprogram; see COMPUTER_PROGRAMS.md for its source and limits.
extends Node

## Physical COMPUTER MODE detents in spec order (C_COMP_MODE).
const COMP_MODES := ["PRE-LN", "ASC", "CTCH-UP", "RNDZ", "RE-ENT"]
const ORBIT_ADJUST := preload("res://src/systems/orbit_adjust_program.gd")
const OBC_PROGRAMS := preload("res://src/computer/obc_programs.gd")

var retro_cfg: Dictionary = {}
var comp_running: bool = false
var _start_prev := false
var _comp_mode_previous := -1
var _comp_sample: Dictionary = {}
var _comp_sample_get := -1.0
var _target_perigee_m := 0.0
var _target_apogee_m := 0.0
var _spacecraft := 0
# Last powered FDAI sample; held through either supply loss and checkpointed.
var indicated_attitude := Quaternion.IDENTITY


func _ready() -> void:
	var f := FileAccess.open("res://assets/data/spacecraft/retro.json", FileAccess.READ)
	retro_cfg = JSON.parse_string(f.get_as_text())
	SimClock.add_ticker(tick, SimClock.Stage.POWER_GUIDANCE)
	SimClock.add_ticker(sample_computer, SimClock.Stage.DEPENDENT)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)
	SimClock.remove_ticker(sample_computer)


func configure_computer(mission: Mission) -> void:
	_spacecraft = int(mission.data.get("spacecraft", 0))
	# Mission insertion apsides are the scenario target, not a recovered
	# SC4 onboard constant table. Both runtime construction paths call here.
	var target: Dictionary = mission.data.get("insertion", {})
	_target_perigee_m = float(target.get("perigee_km", 0.0)) * 1000.0
	_target_apogee_m = float(target.get("apogee_km", 0.0)) * 1000.0
	_clear_computer_sample()


func retro_attitude() -> Quaternion:
	var ra: Dictionary = retro_cfg["retro_attitude"]
	return (Quaternion(Vector3(0, 0, 1), deg_to_rad(float(ra["yaw_deg"])))
		* Quaternion(Vector3(0, 1, 0), deg_to_rad(float(ra["pitch_deg"])))).normalized()


func tick(_dt: float) -> void:
	var comp_powered := bool(Bus.get_value("elec.load.computer.powered", false))
	var start_now := bool(Bus.get_value("ctl.comp.start", false))
	var mode := _computer_mode()
	if mode != _comp_mode_previous:
		_clear_computer_sample()
	_comp_mode_previous = mode
	if start_now and not _start_prev and comp_powered:
		comp_running = true
		_clear_computer_sample()
	_start_prev = start_now
	if not comp_powered:
		comp_running = false
	if _computer_status() != "READY":
		_clear_computer_sample()
	if _indicator_available():
		indicated_attitude = Bus.get_value("guid.att.lvlh")
	publish_state()


func _computer_mode() -> int:
	return clampi(int(Bus.get_value("ctl.comp.mode", 0)), 0, COMP_MODES.size() - 1)


func _clear_computer_sample() -> void:
	_comp_sample.clear()
	_comp_sample_get = -1.0


func _computer_status() -> String:
	if not bool(Bus.get_value("elec.load.computer.powered", false)):
		return "POWER_OFF"
	if not comp_running:
		return "WAIT_START"
	if OBC_PROGRAMS.historical_status(_spacecraft, _computer_mode()) == "NOT_FLOWN_ON_SC4":
		return "NOT_FLOWN_ON_SC4"
	if _computer_mode() != 1:
		return "STANDBY" if _computer_mode() == 0 else "MODE_UNIMPLEMENTED"
	if not _platform_available():
		return "PLATFORM_UNAVAILABLE"
	var phase := String(Bus.get_value("mission.phase", ""))
	if phase not in ["insertion", "orbit_coast"]:
		return "WAIT_INSERTION" if phase in ["prelaunch", "launch"] else "OUTSIDE_INSERTION"
	var seco: Variant = Bus.get_value("mission.event_get.seco", null)
	if seco == null:
		return "WAIT_SECO"
	if SimClock.get_seconds - float(seco) < ORBIT_ADJUST.POST_SECO_DELAY_S - 1e-9:
		return "THRUST_DECAY"
	return "READY"


## Sample after Dynamics publishes the state for this GET. Publication and
## checkpoint restoration never sample, consume START, or advance a timer.
func sample_computer(dt: float) -> void:
	if dt <= 0.0 or _computer_status() != "READY":
		return
	if _comp_sample.is_empty() or SimClock.get_seconds - _comp_sample_get >= ORBIT_ADJUST.SAMPLE_PERIOD_S - 1e-9:
		_comp_sample = ORBIT_ADJUST.solve(Bus.get_value("dyn.r_eci_m"), Bus.get_value("dyn.v_eci_mps"), _target_perigee_m, _target_apogee_m)
		_comp_sample_get = SimClock.get_seconds
	_publish_computer()


func _publish_computer() -> void:
	var mode := _computer_mode()
	var status := _computer_status()
	var ready := status == "READY"
	if ready:
		status = String(_comp_sample.get("status", "WAIT_SAMPLE"))
	var valid := ready and status == "VALID"
	Bus.set_value("guid.comp.mode", COMP_MODES[mode])
	Bus.set_value("guid.comp.running", comp_running)
	# A completed subprogram does not certify the whole ASC mode.
	Bus.set_value("guid.comp.mode_implemented", false)
	Bus.set_value("guid.comp.historical_program", OBC_PROGRAMS.program_identity(_spacecraft))
	Bus.set_value("guid.comp.historical_status", OBC_PROGRAMS.historical_status(_spacecraft, mode))
	Bus.set_value("guid.comp.execution", "FUNCTIONAL_RECONSTRUCTION" if mode == 1 else "NONE")
	Bus.set_value("guid.comp.program", "ORBIT_ADJUST" if mode == 1 else "NONE")
	Bus.set_value("guid.comp.status", status)
	if not valid:
		Bus.set_value("guid.comp.output_valid", false)
	Bus.set_value("guid.comp.sample_get_s", _comp_sample_get if valid else null)
	Bus.set_value("guid.comp.requires_fine_step", ready or status == "THRUST_DECAY")
	for key in ORBIT_ADJUST.RESULT_FIELDS:
		Bus.set_value("guid.comp." + key, _comp_sample.get(key) if valid else null)
	Bus.set_value("guid.comp.output_valid", valid)


func _platform_available() -> bool:
	return bool(Bus.get_value("elec.load.platform.powered", false)) and Bus.get_value("guid.att.lvlh") is Quaternion


func _indicator_available() -> bool:
	return _platform_available() and bool(Bus.get_value("elec.load.att_ind.powered", false))


## Publish restored state without sampling START or emitting a transient
## running indication or taking a new FDAI sample. Pending input belongs to
## the next real tick.
func publish_state() -> void:
	var align := int(Bus.get_value("ctl.guid.retro_align", 0)) == 1
	var target := retro_attitude() if align else Quaternion.IDENTITY
	var available := _platform_available()
	Bus.set_value("guid.platform.valid", available)
	Bus.set_value("guid.platform.target", target if available else null)
	Bus.set_value("guid.indicator.valid", _indicator_available())
	Bus.set_value("guid.indicator.attitude", indicated_attitude)
	var cur = Bus.get_value("guid.att.lvlh", null)
	if available:
		var err: Quaternion = ((cur as Quaternion).inverse() * retro_attitude()).normalized()
		var ang := rad_to_deg(absf(err.get_angle()))
		if ang > 180.0:
			ang = 360.0 - ang
		Bus.set_value("guid.att_error_deg", ang)
		Bus.set_value("guid.retro_att_ok", ang <= float(retro_cfg["retro_att_tolerance_deg"]))
	else:
		Bus.set_value("guid.att_error_deg", null)
		Bus.set_value("guid.retro_att_ok", false)
	var bank_mode := int(Bus.get_value("ctl.guid.bank_mode", 0))
	Bus.set_value("guid.bank_cmd_deg", [0.0, 60.0, 180.0][clampi(bank_mode, 0, 2)])
	_publish_computer()

func snapshot() -> Dictionary:
	return {"comp_running": comp_running, "start_previous": _start_prev,
		"comp_mode_previous": _comp_mode_previous, "comp_sample": _comp_sample.duplicate(), "comp_sample_get": _comp_sample_get,
		"indicated_attitude": [indicated_attitude.x, indicated_attitude.y, indicated_attitude.z, indicated_attitude.w]}


func restore(d: Dictionary) -> void:
	comp_running = bool(d.get("comp_running", false))
	# Preserve pending edges in new saves. Legacy saves synchronize held
	# input so restoring cannot manufacture a START press.
	_start_prev = bool(d.get("start_previous", Bus.get_value("ctl.comp.start", false)))
	_comp_mode_previous = int(d.get("comp_mode_previous", _computer_mode()))
	_comp_sample = d.get("comp_sample", {}).duplicate()
	_comp_sample_get = float(d.get("comp_sample_get", -1.0))

	# Older saves have no held sample: use restored truth as a one-time seed.
	# Subsequent unpowered ticks hold it; restoration does not advance a sample.
	var q: Array = d.get("indicated_attitude", [])
	indicated_attitude = Quaternion(q[0], q[1], q[2], q[3]).normalized() if q.size() == 4 else Bus.get_value("guid.att.lvlh", Quaternion.IDENTITY)
