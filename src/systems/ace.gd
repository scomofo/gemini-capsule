## Attitude Control Electronics (PHYSICS.md §5). Reads the hand controller
## and the selected mode, compares with the measured body rates, and commands
## thrusters by group. Only fires when its load is powered.
##
## Reads:  ctl.hand_controller.pitch|yaw|roll (-1..1)
##         ctl.ace.mode (0 DIRECT, 1 PULSE, 2 RATE CMD, 3 RE-ENT RATE CMD, 4 RE-ENT, 5 HORIZ SCAN, 6 PLATFORM)
##         guid.platform.target (Quaternion, body relative to LVLH-aligned body, PLATFORM mode)
##         ctl.ctlpwr.oams (0 OFF / 1 ATT / 2 MANUVR & ATT),
##         ctl.ctlpwr.rcs_a|b (0 OFF / 1 ACME / 2 DIRECT), the pedestal CONTROL
##         POWER switches (SEDR 300 Fig. 3-5 sheet 3), and the PROPELLANT
##         switches ctl.prop.oams, ctl.prop.rcs_a, ctl.prop.rcs_b (0/1);
##         PROPELLANT OAMS is armed by ctl.elec.cb.oams_cntl_prop
##         (oams_propellant.gd).
##         The ACE flies OAMS while OAMS control power is on (outside the
##         re-entry modes), otherwise the rings at ACME. A ring at DIRECT is
##         fired straight from the hand controller, bypassing the ACE and its
##         mode. The switch semantics are [estimated]: Section VIII is missing.
##         guid.rate.pitch|yaw|roll (deg/s), guid.roll_deg, guid.bank_cmd_deg,
##         guid.bank_cmd_valid (the guidance stand-in bank law; without it RE-ENT
##         only damps roll, as when the computer is off)
##         elec.load.ace.powered
## Writes: prop.thruster.<id>.cmd (bool), prop.thruster.<id>.duty (valve-open
##         fraction of the coming step, 0..1), ace.active (bool), ace.systems,
##         ace.mode_implemented, ace.autonomous (a mode that can fire without a
##         new crew input: PLATFORM or RE-ENT while powered; blocks coarse coasting)
extends Node

const ADAPTER_INTERFACE := preload("res://src/systems/adapter_interface.gd")
const RCS_ISOLATION := preload("res://src/systems/rcs_isolation.gd")
const OAMS_PROPELLANT := preload("res://src/systems/oams_propellant.gd")

## Physical ATT CONTROL detents in spec order (C_ATT_MODE). HORIZ SCAN is a
## flown detent with no control law here: the ACE publishes
## ace.mode_implemented = false and fires nothing.
enum Mode { DIRECT, PULSE, RATE_CMD, REENTRY_RATE_CMD, REENTRY, HORIZ_SCAN, PLATFORM }
## CONTROL POWER positions (ctl.ctlpwr.*).
enum OamsPower { OFF, ATT, MANUVR_ATT }
enum RcsPower { OFF, ACME, DIRECT }

## FAM SEDR 300 §8 p.8-24: full hand-controller rate command is 15 deg/s
## in roll and 10 deg/s in pitch/yaw, proportional to handle displacement.
@export var max_rate_deg_s: Vector3 = Vector3(15.0, 10.0, 10.0)  ## roll, pitch, yaw
@export var rate_deadband_deg_s: float = 0.2
## Re-entry/Rate Command uses the re-entry-mode damping bands: ±4 deg/s in
## pitch/yaw and ±2 deg/s in roll (SEDR 300 §8 pp.8-25–8-28; F917 §4.1.2).
@export var reentry_rate_deadband_deg_s: float = 4.0       ## pitch/yaw
@export var reentry_roll_deadband_deg_s: float = 2.0
## Once firing, keep firing until the error is inside this fraction of the deadband.
@export var hysteresis: float = 0.25
## Normalized stand-in for the physical hand-controller neutral travel.
## The FAM gives ~1 degree handle dead travel; final normalized travel mapping
## remains a controller-geometry calibration item.
@export var detent: float = 0.10
## RE-ENT mode: roll-rate command per degree of bank error, and its limit.
@export var bank_gain: float = 0.5
@export var bank_rate_limit_deg_s: float = 15.0
## Fallback sign relating body roll rate to bank when Dynamics has not
## published guid.bank_roll_sign (blunt end forward: -1).
@export var bank_roll_sign: float = -1.0
## PLATFORM mode: rate command per degree of attitude error, and its limit.
@export var platform_gain: float = 0.3
@export var platform_rate_limit_deg_s: float = 5.0

var table: ThrusterTable
var _pulse_armed := {"pitch": true, "yaw": true, "roll": true}
var _firing := {"pitch": 0, "yaw": 0, "roll": 0}   # current sign, for hysteresis
var _pulse_timer := {}   # id -> seconds of valve-open time remaining
var _last_rate := {"pitch": 0.0, "yaw": 0.0, "roll": 0.0}   # for the sub-step switch-off
var _axis_open := {"pitch": 0.0, "yaw": 0.0, "roll": 0.0}   # valve time this step per axis
## ACE's contribution before any scenario-specific command mixer modifies the
## legacy prop.thruster.* bus. This lets a validation harness preserve a
## historical translation firing while adding the live attitude correction.
var last_duty_by_id: Dictionary = {}
## Individual rate gyros could be switched by axis. Gemini IV was flown in
## RE-ENT RATE CMD with the roll-rate gyro OFF: McDivitt described this as
## essentially Direct in roll and Reentry Rate Command in pitch/yaw.
var _rate_gyro_enabled := {"pitch": true, "yaw": true, "roll": true}


func _ready() -> void:
	if table == null:
		table = ThrusterTable.load_default()
	SimClock.add_ticker(tick, SimClock.Stage.SYSTEMS)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


## Logical crew action until the final SC-4 gyro-switch placement is sourced.
## This state is checkpointed because it changes the control law.
func set_rate_gyro_enabled(axis: String, enabled: bool) -> void:
	assert(_rate_gyro_enabled.has(axis), "unknown rate-gyro axis " + axis)
	_rate_gyro_enabled[axis] = enabled
	_firing[axis] = 0


func rate_gyro_enabled(axis: String) -> bool:
	return bool(_rate_gyro_enabled.get(axis, true))


## Thruster systems the ACE may use in [param mode], from CONTROL POWER.
func active_systems(mode: int) -> Array:
	var reentry := mode == Mode.REENTRY_RATE_CMD or mode == Mode.REENTRY
	# An unpublished OAMS switch (headless systems without a cockpit) is ATT.
	if not reentry and int(Bus.get_value("ctl.ctlpwr.oams", OamsPower.ATT)) != OamsPower.OFF:
		var oams_ok := ADAPTER_INTERFACE.connected() and OAMS_PROPELLANT.on()
		return ["OAMS"] if oams_ok else []
	return rings_at(RcsPower.ACME)


## RCS rings whose CONTROL POWER switch is at [param position], with RCS
## activated and the ring's PROPELLANT switch ON.
## An unpublished ring switch (headless systems) is ACME.
static func rings_at(position: int) -> Array:
	var out := []
	if not RCS_ISOLATION.activated():
		return out
	for ring in ["a", "b"]:
		if int(Bus.get_value("ctl.ctlpwr.rcs_" + ring, RcsPower.ACME)) == position \
				and int(Bus.get_value("ctl.prop.rcs_" + ring, 1)) == 1:
			out.append("RCS_" + ring.to_upper())
	return out


var _last_err := {"pitch": 0.0, "yaw": 0.0, "roll": 0.0}


func _rate_command(axis: String, cmd_rate: float, rate: float, deadband: float) -> int:
	var err := cmd_rate - rate
	_last_err[axis] = err
	var was: int = _firing[axis]
	var fire := 0
	if absf(err) > deadband:
		fire = 1 if err > 0.0 else -1
	elif was != 0 and absf(err) > deadband * hysteresis and signi(int(err * 1e6)) == was:
		fire = was
	_firing[axis] = fire
	return fire


func _platform_available(mode: int) -> bool:
	return bool(Bus.get_value("elec.load.platform.powered", false)) and Bus.get_value("guid.att.lvlh") is Quaternion \
		and (mode != Mode.PLATFORM or Bus.get_value("guid.platform.target") is Quaternion)


func _direct_from_stick(stick: float) -> int:
	return signi(int(stick / detent)) if absf(stick) > detent else 0


func tick(dt: float) -> void:
	_discard_unavailable_pulses()
	var powered: bool = bool(Bus.get_value("elec.load.ace.powered", false))
	# On two-point suspension the attitude is set by the parachute harness;
	# the ACE has nothing to control (and the crew would have it off).
	if Bus.get_value("recovery.hang_deg", null) != null:
		powered = false
	Bus.set_value("ace.active", powered)
	var mode: int = int(Bus.get_value("ctl.ace.mode", Mode.RATE_CMD))
	var systems := active_systems(mode)
	Bus.set_value("ace.systems", ",".join(systems))
	Bus.set_value("ace.mode_implemented", mode != Mode.HORIZ_SCAN)
	if mode == Mode.HORIZ_SCAN or (mode in [Mode.PLATFORM, Mode.REENTRY] and not _platform_available(mode)):
		powered = false
		Bus.set_value("ace.active", false)
	Bus.set_value("ace.autonomous", powered and (mode == Mode.PLATFORM or mode == Mode.REENTRY))
	if not powered:
		_pulse_timer.clear()
		_firing = {"pitch": 0, "yaw": 0, "roll": 0}
	var cmds := {}  # group -> bool
	# PLATFORM: attitude error to the platform target, as a body-axis rotation.
	var platform_cmd := Vector3.ZERO
	if mode == Mode.PLATFORM:
		var cur = Bus.get_value("guid.att.lvlh", null)
		var tgt = Bus.get_value("guid.platform.target", Quaternion.IDENTITY)
		if cur is Quaternion and tgt is Quaternion:
			var err: Quaternion = ((cur as Quaternion).inverse() * (tgt as Quaternion)).normalized()
			if err.w < 0.0:
				err = -err
			var ang := rad_to_deg(err.get_angle())
			if ang > 1e-4:
				platform_cmd = err.get_axis() * clampf(ang * platform_gain, 0.0, platform_rate_limit_deg_s)
	if powered:
		var was_firing := _firing.duplicate()
		for axis in ["roll", "pitch", "yaw"]:
			var stick := float(Bus.get_value("ctl.hand_controller." + axis, 0.0))
			var rate := float(Bus.get_value("guid.rate." + axis, 0.0))
			var idx: int = {"roll": 0, "pitch": 1, "yaw": 2}[axis]
			var fire := 0
			match mode:
				Mode.DIRECT:
					fire = _direct_from_stick(stick)
				Mode.PULSE:
					if absf(stick) > detent:
						if _pulse_armed[axis]:
							fire = 1 if stick > 0.0 else -1
							_pulse_armed[axis] = false
					else:
						_pulse_armed[axis] = true
				Mode.RATE_CMD:
					var cmd_rate := 0.0 if absf(stick) < detent else stick * max_rate_deg_s[idx]
					fire = _rate_command(axis, cmd_rate, rate, rate_deadband_deg_s)
				Mode.REENTRY_RATE_CMD:
					# Gemini IV historical configuration: roll-rate gyro OFF makes
					# the roll channel essentially Direct while pitch/yaw retain the
					# wide-band re-entry rate-command damping law.
					if axis == "roll" and not rate_gyro_enabled("roll"):
						fire = _direct_from_stick(stick)
					else:
						var db := reentry_roll_deadband_deg_s if axis == "roll" else reentry_rate_deadband_deg_s
						var cmd_rate := 0.0 if absf(stick) < detent else stick * max_rate_deg_s[idx]
						fire = _rate_command(axis, cmd_rate, rate, db)
				Mode.PLATFORM:
					fire = _rate_command(axis, platform_cmd[idx], rate, rate_deadband_deg_s)
				Mode.REENTRY:
					# Automatic bank to the guidance command when the computer
					# gives one; otherwise roll is rate-damped like pitch and yaw.
					var cmd_rate := 0.0
					if axis == "roll" and bool(Bus.get_value("guid.bank_cmd_valid", false)):
						var bank_cmd := float(Bus.get_value("guid.bank_cmd_deg", 0.0))
						var bank := float(Bus.get_value("guid.bank_deg", 0.0))
						var err := fposmod(bank_cmd - bank + 180.0, 360.0) - 180.0
						var sgn := float(Bus.get_value("guid.bank_roll_sign", bank_roll_sign))
						cmd_rate = sgn * clampf(err * bank_gain, -bank_rate_limit_deg_s, bank_rate_limit_deg_s)
					var db := reentry_roll_deadband_deg_s if axis == "roll" else reentry_rate_deadband_deg_s
					fire = _rate_command(axis, cmd_rate, rate, db)
			var open := 0.0
			if fire != 0:
				cmds[axis + ("+" if fire > 0 else "-")] = true
				# PULSE: exactly one minimum-impulse bit (per-thruster valve
				# time, applied below); DIRECT: the whole step; rate loops:
				# the whole step unless the switch-off estimate below is shorter.
				open = 0.0 if mode == Mode.PULSE else dt
				if mode != Mode.PULSE and mode != Mode.DIRECT:
					# Analog switch-off inside the step: the rate loop opens the
					# valves only for as long as it takes the error to reach the
					# hysteresis threshold, using the rate change the previous
					# firing step produced as the estimate of this step's change.
					var db := rate_deadband_deg_s
					if mode == Mode.REENTRY_RATE_CMD or mode == Mode.REENTRY:
						db = reentry_rate_deadband_deg_s
					var delta := absf(rate - _last_rate[axis])
					var remaining := absf(_last_err[axis]) - db * hysteresis
					if was_firing[axis] == fire and delta > 1e-6 and remaining < delta:
						open = clampf(remaining / delta, 0.0, 1.0) * dt
			_axis_open[axis] = open
			_last_rate[axis] = rate
	# RCS DIRECT: the hand controller fires the ring's jets for the whole
	# step, whatever the ACE is doing. Needs main bus power; not on the chutes.
	var direct := rings_at(RcsPower.DIRECT)
	if not direct.is_empty() and bool(Bus.get_value("elec.bus.main.powered", false)) \
			and Bus.get_value("recovery.hang_deg", null) == null:
		for axis in ["roll", "pitch", "yaw"]:
			var stick := float(Bus.get_value("ctl.hand_controller." + axis, 0.0))
			if absf(stick) <= detent:
				continue
			var group: String = axis + ("+" if stick > 0.0 else "-")
			for sys in direct:
				for id in table.group_in_system(group, sys):
					_pulse_timer[id] = maxf(_pulse_timer.get(id, 0.0), dt)
	for group in cmds:
		var axis: String = group.substr(0, group.length() - 1)
		for sys in systems:
			for id in table.group_in_system(group, sys):
				var t: Dictionary = table.thrusters[id]
				var open: float = maxf(_axis_open[axis], float(t["min_impulse"]))
				_pulse_timer[id] = maxf(_pulse_timer.get(id, 0.0), open)
	last_duty_by_id.clear()
	for id in table.thrusters:
		var remaining: float = _pulse_timer.get(id, 0.0)
		var duty := clampf(remaining / dt, 0.0, 1.0) if dt > 0.0 else 0.0
		_pulse_timer[id] = maxf(remaining - dt, 0.0)
		last_duty_by_id[id] = duty
		Bus.set_value("prop.thruster.%s.cmd" % id, duty > 0.0)
		Bus.set_value("prop.thruster.%s.duty" % id, duty)


## Scenario validation can read the ACE contribution before a later SYSTEMS
## ticker combines it with an independent historical translation command.
func command_duty(id: String) -> float:
	return float(last_duty_by_id.get(id, 0.0))


## Restore phase 2: republish the ACE outputs from the restored state
## without evaluating the control law (a zero-dt tick would arm pulse
## timers the reference run never had and break deterministic replay).
func publish_state() -> void:
	_discard_unavailable_pulses()
	var powered: bool = bool(Bus.get_value("elec.load.ace.powered", false))
	if Bus.get_value("recovery.hang_deg", null) != null:
		powered = false
	var mode: int = int(Bus.get_value("ctl.ace.mode", Mode.RATE_CMD))
	if mode == Mode.HORIZ_SCAN or (mode in [Mode.PLATFORM, Mode.REENTRY] and not _platform_available(mode)):
		powered = false
	Bus.set_value("ace.active", powered)
	Bus.set_value("ace.systems", ",".join(active_systems(mode)))
	Bus.set_value("ace.mode_implemented", mode != Mode.HORIZ_SCAN)
	Bus.set_value("ace.autonomous", powered and (mode == Mode.PLATFORM or mode == Mode.REENTRY))
	if not powered:
		_pulse_timer.clear()
	last_duty_by_id.clear()
	for id in table.thrusters:
		var active: bool = float(_pulse_timer.get(id, 0.0)) > 0.0
		var duty: float = 1.0 if active else 0.0
		last_duty_by_id[id] = duty
		Bus.set_value("prop.thruster.%s.cmd" % id, active)
		Bus.set_value("prop.thruster.%s.duty" % id, duty)


func _discard_unavailable_pulses() -> void:
	for id in _pulse_timer.keys():
		var system: String = table.thrusters[id]["system"]
		if (system == "OAMS" and not ADAPTER_INTERFACE.connected()) \
				or (system in ["RCS_A", "RCS_B"] and not RCS_ISOLATION.activated()):
			_pulse_timer.erase(id)


func snapshot() -> Dictionary:
	var timers := {}
	for id in _pulse_timer:
		if _pulse_timer[id] > 0.0:
			timers[id] = _pulse_timer[id]
	return {"pulse_armed": _pulse_armed.duplicate(), "firing": _firing.duplicate(), "pulse_timer": timers,
		"last_rate": _last_rate.duplicate(), "rate_gyro_enabled": _rate_gyro_enabled.duplicate()}


func restore(d: Dictionary) -> void:
	# Legacy v7 saves have no previous-step rate. Use the restored current
	# rates as a deterministic no-trend fallback, never discarded future data.
	# SimRuntime restores/publishes Dynamics before restoring this owner.
	var saved_rates: Dictionary = d.get("last_rate", {})
	for axis in _last_rate:
		_last_rate[axis] = float(saved_rates.get(axis, Bus.get_value("guid.rate." + axis, 0.0)))
	for k in d["pulse_armed"]:
		_pulse_armed[k] = bool(d["pulse_armed"][k])
	for k in d["firing"]:
		_firing[k] = int(d["firing"][k])
	_pulse_timer.clear()
	for k in d["pulse_timer"]:
		_pulse_timer[k] = float(d["pulse_timer"][k])
	_rate_gyro_enabled = {"pitch": true, "yaw": true, "roll": true}
	for k in d.get("rate_gyro_enabled", {}):
		_rate_gyro_enabled[k] = bool(d["rate_gyro_enabled"][k])
