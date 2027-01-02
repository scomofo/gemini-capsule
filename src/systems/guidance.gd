## Guidance references (ROADMAP M4C subset): the platform target attitude
## for PLATFORM mode and the RETRO ATT indication, set by the pedestal
## PLATFORM selector (SEDR 300 Fig. 3-5 sheet 3: OFF, CAGE, SEF, ORB RATE,
## BEF, CAGE, FREE).
##
## OFF leaves the platform unpowered. CAGE powers it with the gimbals caged to
## the spacecraft, so it gives no attitude reference. SEF gives the
## LVLH-aligned body (identity); horizon-scanner slaving is not modelled,
## since attitude truth is ideal. BEF gives the retro (blunt-end-forward)
## attitude from retro.json, as does the retro bias the IND RETRO ATT
## telelight applies (SEDR 300 pp. 4-13, 4-53) in any other referenced mode.
## ORB RATE anchors the platform to the local vertical when it is selected,
## then leaves roll and yaw inertially free and torques pitch down at the
## preset orbital rate (246.4 deg/hr, the Gemini IV postflight bias; see
## reference/gemini_platform_gimbal_kinematics.json). The residual between
## that preset and the true orbital rate shows as a slow pitch drift. FREE
## holds the reference fixed in inertial space from the moment it is selected.
## Retro fire puts the platform in free mode (SEDR 300 retrofire and MAN FIRE
## RETRO descriptions): when the first retro motor fires with the platform
## referenced, guidance holds FREE until the crew next moves the selector.
##
## Reads:  ctl.platform.mode, seq.retro_bias_selected, guid.att.lvlh,
##         dyn.r_eci_m, dyn.v_eci_mps, ctl.guid.bank_mode (row-less test/dev
##         override of the stand-in bank law; no cockpit control), ctl.ace.mode,
##         mission.event_get.retro_1 (retrofire selects FREE),
##         ctl.comp.mode (COMPUTER MODE detent), ctl.comp.start (START COMP),
##         elec.load.computer/platform/att_ind.powered
## Writes: guid.platform.target (Quaternion or null), guid.platform.valid,
##         guid.platform.auto_free (retrofire FREE latched),
##         guid.indicator.attitude (held Quaternion), guid.indicator.valid,
##         guid.retro_att_ok (bool),
##         guid.att_error_deg, guid.bank_cmd_deg and guid.bank_cmd_valid (the
##         stand-in RE-ENT bank command; see STAND-IN BANK LAW below),
##         guid.comp.mode (selected detent label), guid.comp.running (START
##         COMP latched while the computer is powered), guid.comp.mode_implemented
##         (whole modes remain incomplete). ASC now runs its orbit-adjust
##         subprogram; see COMPUTER_PROGRAMS.md for its source and limits.
extends Node

## Physical COMPUTER MODE detents in spec order (C_COMP_MODE).
const COMP_MODES := ["PRE-LN", "ASC", "CTCH-UP", "RNDZ", "RE-ENT"]
const COMP_RE_ENT := 4
## ATT CONTROL RE-ENT (ctl.ace.mode, ACE.Mode.REENTRY).
const ATT_RE_ENT := 4
## STAND-IN BANK LAW, not the historical onboard re-entry guidance (that is
## in the missing Section VIII; PHYSICS.md 3.4). SEDR 300 IV (re-entry
## sequence) has the computer compute and command roll once COMPUTER MODE is
## RE-ENT, the computer is running and ATT CONTROL is at RE-ENT. In that state
## this law commands full lift (bank 0). ctl.guid.bank_mode, a test/dev
## channel with no cockpit control, overrides it: 0 LIFT UP, 1 HALF (60),
## 2 LIFT DOWN (180). In any other state there is no command
## (guid.bank_cmd_valid false) and the ACE's RE-ENT mode only damps roll.
const STAND_IN_BANK_DEG := [0.0, 60.0, 180.0]
## PLATFORM selector values (ctl.platform.mode); both CAGE detents give 1.
enum Platform { OFF, CAGE, SEF, ORB_RATE, BEF, FREE }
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
# FREE: the reference held in inertial space (LVLH-body-to-ECI rotation of the
# target when FREE was selected), or null outside FREE.
var free_reference: Variant = null
# ORB RATE: the platform frame (LVLH-body-to-ECI rotation) when ORB RATE was
# selected and the GET of that anchor, or null outside ORB RATE.
var orb_rate_reference: Variant = null
var orb_rate_epoch_s := 0.0
# Retrofire FREE: latched when the first retro motor fires in a referenced
# mode, with the crew selection it overrides; cleared when that selection
# changes. retro_seen records that the latch opportunity has passed.
var auto_free := false
var auto_free_mode := -1
var retro_seen := false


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
	if not comp_powered or FaultInjection.engaged("computer_halt"):
		comp_running = false
	if _computer_status() != "READY":
		_clear_computer_sample()
	if _indicator_available():
		indicated_attitude = Bus.get_value("guid.att.lvlh")
	_track_auto_free()
	_track_free_mode()
	_track_orb_rate()
	publish_state()


## The crew's PLATFORM selection.
func _selected_mode() -> int:
	return int(Bus.get_value("ctl.platform.mode", Platform.OFF))


## The mode the platform is in: the selection, or FREE after retrofire.
func _platform_mode() -> int:
	return Platform.FREE if auto_free else _selected_mode()


## Retrofire selects FREE once, at the first motor; moving the selector
## hands the platform back to the crew.
func _track_auto_free() -> void:
	if auto_free and _selected_mode() != auto_free_mode:
		auto_free = false
	if retro_seen or Bus.get_value("mission.event_get.retro_1", null) == null:
		return
	retro_seen = true
	if _selected_mode() in [Platform.SEF, Platform.ORB_RATE, Platform.BEF] and _platform_available():
		auto_free = true
		auto_free_mode = _selected_mode()


## Capture the inertial reference on entering FREE; drop it on leaving.
## Coming from ORB RATE the platform stops where its pitch torquing left it.
func _track_free_mode() -> void:
	if _platform_mode() != Platform.FREE or not _platform_available():
		free_reference = null
		return
	if free_reference == null:
		if orb_rate_reference is Quaternion:
			free_reference = (_orb_rate_platform() * _held_target()).normalized()
			return
		var frame = _lvlh_body_frame()
		if frame is Quaternion:
			free_reference = ((frame as Quaternion) * _held_target()).normalized()


## Anchor the ORB RATE platform to the local vertical on selection; drop it
## on leaving.
func _track_orb_rate() -> void:
	if _platform_mode() != Platform.ORB_RATE or not _platform_available():
		orb_rate_reference = null
		return
	if orb_rate_reference == null:
		var frame = _lvlh_body_frame()
		if frame is Quaternion:
			orb_rate_reference = frame
			orb_rate_epoch_s = SimClock.get_seconds


## The ORB RATE platform frame in ECI now: the anchor pitched down about its
## +Y at the preset orbital rate since selection.
func _orb_rate_platform() -> Quaternion:
	var elapsed := maxf(SimClock.get_seconds - orb_rate_epoch_s, 0.0)
	var pitch := deg_to_rad(-GeminiPlatformKinematics.GEMINI_IV_ORBIT_RATE_BIAS_DEG_HR * elapsed / 3600.0)
	return ((orb_rate_reference as Quaternion) * Quaternion(Vector3(0, 1, 0), pitch)).normalized()


## The LVLH-body frame in ECI as a rotation, or null without a state vector.
static func _lvlh_body_frame() -> Variant:
	var r = Bus.get_value("dyn.r_eci_m", null)
	var v = Bus.get_value("dyn.v_eci_mps", null)
	if not (r is Array and v is Array and r.size() == 3 and v.size() == 3):
		return null
	var l := Frames.lvlh_basis_in_eci(Vector3(r[0], r[1], r[2]), Vector3(v[0], v[1], v[2]))
	return Basis(l.x, l.z.cross(l.x), l.z).orthonormalized().get_rotation_quaternion()


## The target a non-FREE mode would hold: retro in BEF or under retro bias,
## otherwise the LVLH-aligned body.
func _held_target() -> Quaternion:
	if _selected_mode() == Platform.BEF or bool(Bus.get_value("seq.retro_bias_selected", false)):
		return retro_attitude()
	return Quaternion.IDENTITY


func platform_target() -> Quaternion:
	var frame = _lvlh_body_frame()
	if frame is Quaternion:
		if free_reference is Quaternion:
			return ((frame as Quaternion).inverse() * (free_reference as Quaternion)).normalized()
		if orb_rate_reference is Quaternion:
			return ((frame as Quaternion).inverse() * _orb_rate_platform() * _held_target()).normalized()
	return _held_target()


func _computer_mode() -> int:
	return clampi(int(Bus.get_value("ctl.comp.mode", 0)), 0, COMP_MODES.size() - 1)


func _clear_computer_sample() -> void:
	_comp_sample.clear()
	_comp_sample_get = -1.0


func _computer_status() -> String:
	if FaultInjection.engaged("computer_halt"):
		return "HALTED"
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


## The stand-in bank law's gate: computer powered and running in RE-ENT, and
## ATT CONTROL at RE-ENT.
func bank_command_valid() -> bool:
	return comp_running and bool(Bus.get_value("elec.load.computer.powered", false)) \
		and _computer_mode() == COMP_RE_ENT and int(Bus.get_value("ctl.ace.mode", -1)) == ATT_RE_ENT


func _platform_available() -> bool:
	return not FaultInjection.engaged("platform_loss") and bool(Bus.get_value("elec.load.platform.powered", false)) and _platform_mode() != Platform.CAGE \
		and Bus.get_value("guid.att.lvlh") is Quaternion


func _indicator_available() -> bool:
	return _platform_available() and bool(Bus.get_value("elec.load.att_ind.powered", false))


## Publish restored state without sampling START or emitting a transient
## running indication or taking a new FDAI sample. Pending input belongs to
## the next real tick.
func publish_state() -> void:
	var target := platform_target()
	var available := _platform_available()
	Bus.set_value("guid.platform.valid", available)
	Bus.set_value("guid.platform.auto_free", auto_free)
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
	var bank_valid := bank_command_valid()
	var bank_mode := int(Bus.get_value("ctl.guid.bank_mode", 0))
	Bus.set_value("guid.bank_cmd_valid", bank_valid)
	Bus.set_value("guid.bank_cmd_deg", STAND_IN_BANK_DEG[clampi(bank_mode, 0, 2)] if bank_valid else 0.0)
	_publish_computer()

func snapshot() -> Dictionary:
	var d := {"comp_running": comp_running, "start_previous": _start_prev,
		"comp_mode_previous": _comp_mode_previous, "comp_sample": _comp_sample.duplicate(), "comp_sample_get": _comp_sample_get,
		"indicated_attitude": [indicated_attitude.x, indicated_attitude.y, indicated_attitude.z, indicated_attitude.w]}
	if free_reference is Quaternion:
		d["free_reference"] = [free_reference.x, free_reference.y, free_reference.z, free_reference.w]
	if orb_rate_reference is Quaternion:
		d["orb_rate_reference"] = [orb_rate_reference.x, orb_rate_reference.y, orb_rate_reference.z, orb_rate_reference.w]
		d["orb_rate_epoch_s"] = orb_rate_epoch_s
	d["auto_free"] = auto_free
	d["auto_free_mode"] = auto_free_mode
	d["retro_seen"] = retro_seen
	return d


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
	var f = d.get("free_reference", null)
	free_reference = Quaternion(f[0], f[1], f[2], f[3]).normalized() if f is Array and f.size() == 4 else null
	var o = d.get("orb_rate_reference", null)
	orb_rate_reference = Quaternion(o[0], o[1], o[2], o[3]).normalized() if o is Array and o.size() == 4 else null
	orb_rate_epoch_s = float(d.get("orb_rate_epoch_s", SimClock.get_seconds))
	auto_free = bool(d.get("auto_free", false))
	auto_free_mode = int(d.get("auto_free_mode", -1))
	# Older saves: a retrofire already on the record has had its chance.
	retro_seen = bool(d.get("retro_seen", Bus.get_value("mission.event_get.retro_1", null) != null))
