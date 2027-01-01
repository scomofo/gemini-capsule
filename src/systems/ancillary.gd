## Launch selectors, communications and instrumentation. SEDR 300 Vol I §§IV, IX–X.
## Models switch routing, antenna availability and PCM tape motion. Ground
## commands are coverage-based training proxies (see docs/ANCILLARY.md).
extends Node

const ADAPTER := preload("res://src/systems/adapter_interface.gd")
const FEEDS := preload("res://src/systems/sequence_feeds.gd")
const INPUTS := {
	"ctl.seq.jett_fairing": "JettFairing",
	"ctl.guid.sec_guidance": "SecGuidance",
	"ctl.comms.beacon.resc": "BeaconResc",
	"ctl.comms.beacon.c_adpt": "BeaconCAdpt",
	"ctl.comms.beacon.c_rnty": "BeaconCRnty",
	"ctl.comms.ant_sel": "AntSel",
	"ctl.comms.hf_ant": "HfAnt",
	"ctl.tm.calib": "TmCalib",
	"ctl.tm.mode": "TmMode",
	"ctl.tm.stby": "TmStby",
	"ctl.tm.tape_plybk": "TapePlybk",
}
const TAPE_SECONDS := 4 * 3600.0
const BLOCK_SECONDS := 10.0
const PLAYBACK := 22.0

var _main: Node
var _restoring := true
var _fairing := false
var _secondary := false
var _launch_commands := {}
var _orbit_hf := 0.0
var _recovery_hf := 0.0
var _calibration := 0.0
var _head := 0.0
var _blocks: Array = [] # Representative PCM frames [GET, altitude, speed, g, CALIB].
var _last_block := -1


func setup(main: Node) -> void:
	_main = main
	for channel in INPUTS:
		Bus.subscribe(channel, _changed.bind(channel))
	SimClock.add_ticker(tick, SimClock.Stage.DEPENDENT)
	_restoring = false
	tick(0.0)


func _exit_tree() -> void:
	for channel in INPUTS:
		Bus.unsubscribe(channel, _changed.bind(channel))
	SimClock.remove_ticker(tick)


func _changed(value: Variant, channel: String) -> void:
	if _restoring:
		return
	if channel in ["ctl.seq.jett_fairing", "ctl.guid.sec_guidance"]:
		# Sample against the next powered step, as on the sequence panel.
		# A held command cannot fire later when its feed recovers.
		if value:
			_launch_commands[channel] = value
		else:
			_launch_commands.erase(channel)
		return
	if channel == "ctl.tm.calib" and Bus.get_value("elec.dcdc.powered", false):
		_calibration = 1.0
	tick(0.0)
	_notify(INPUTS[channel])


func _notify(id: String) -> void:
	if _main and _main._flight and not Bus.get_value("present.comfort.authentic", false):
		_main._flight.notify(control_note(id))


func _launch_controls(dt: float) -> void:
	var attached := not bool(Bus.get_value("mission.event.sep_booster", false))
	if dt > 0.0 and not _launch_commands.is_empty():
		if _launch_commands.has("ctl.seq.jett_fairing") and FEEDS.either("boost_insert"):
			_fairing = true
		if _launch_commands.has("ctl.guid.sec_guidance") and attached and FEEDS.either("boost_cutoff"):
			_secondary = _launch_commands["ctl.guid.sec_guidance"] == 2
	Bus.set_value("seq.fairing_jettisoned", _fairing)
	Bus.set_value("guid.booster.source", ("IGS" if _secondary else "RGS") if attached else "Separated")
	if dt > 0.0 and not _launch_commands.is_empty():
		for channel in _launch_commands:
			_notify(INPUTS[channel])
		_launch_commands.clear()


func tick(dt: float) -> void:
	if _restoring:
		return
	_launch_controls(dt)
	var power := bool(Bus.get_value("elec.bus.main.powered", false))
	var equipment := ADAPTER.upper_wires_intact()
	var retro := not bool(Bus.get_value("mission.event.sep_retro", false))
	var suspended := bool(Bus.get_value("mission.event.landing_att", false))
	var station: bool = bool(Bus.get_value("comms.in_coverage", false)) and not Bus.get_value("aero.blackout", false)
	var command := equipment and station
	var rnty: bool = Bus.get_value("ctl.comms.ant_sel", 0) == 1
	# The R&R section carries the stub. The descent antenna becomes
	# available at two-point suspension and stays out after PARA JETT.
	var route := "UHF stub" if rnty else ("Retro whip" if retro else "Whip lost")
	if suspended:
		route = "Descent"
	elif Bus.get_value("recovery.rr_separated", false):
		route = "Await LDG ATT"
	var path := route in ["Descent", "UHF stub", "Retro whip"]
	Bus.set_value("comms.uhf.antenna", route)
	var adpt: bool = power and equipment and (Bus.get_value("ctl.comms.beacon.c_adpt", 0) == 1 or (command and not rnty))
	var reentry: bool = power and (Bus.get_value("ctl.comms.beacon.c_rnty", 0) == 1 or (command and rnty))
	Bus.set_value("comms.beacon.c_adpt", adpt)
	Bus.set_value("comms.beacon.c_rnty", reentry)
	Bus.set_value("comms.beacon.tracking", (adpt or reentry) and station)
	var rescue := int(Bus.get_value("ctl.comms.beacon.resc", 0))
	Bus.set_value("comms.beacon.rescue", power and suspended and rescue != 1)
	Bus.set_value("comms.beacon.light", power and rescue == 2 and bool(Bus.get_value("mission.event.para_jett", false)))
	_move_hf(dt, retro)

	var pcm := bool(Bus.get_value("elec.dcdc.powered", false)) and power
	var tm := int(Bus.get_value("ctl.tm.mode", 0))
	var stby := int(Bus.get_value("ctl.tm.stby", 0))
	var standby_rt := stby == 2 and path
	var standby_dt := stby == 0 and path and equipment
	var live := pcm and path and (tm != 1 or command or standby_rt)
	var delayed := power and equipment and (tm == 0 or (tm == 1 and command) or standby_dt)
	Bus.set_value("tm.realtime", live)
	Bus.set_value("tm.delayed", delayed)
	Bus.set_value("tm.standby", "R/T" if power and standby_rt else ("D/T" if power and standby_dt else "Off"))
	Bus.set_value("tm.acquisition", power and equipment and tm != 0 and not (tm == 1 and command))
	Bus.set_value("tm.rt_received", live and station)
	_calibration = maxf(0, _calibration - dt) if pcm else 0.0
	Bus.set_value("tm.ma22", _calibration > 0.0)
	var playback := int(Bus.get_value("ctl.tm.tape_plybk", 0))
	var reverse := playback == 2 or (playback == 1 and command and delayed)
	_transport(dt, equipment and power, pcm, reverse, station and delayed)


func _move_hf(dt: float, retro: bool) -> void:
	var landed: bool = Bus.get_value("mission.phase", "") == "splashdown"
	var mode := int(Bus.get_value("ctl.comms.hf_ant", 0))
	if not retro:
		_orbit_hf = 0.0
	if Bus.get_value("elec.bus.common_control.powered", false):
		if landed and mode != 1:
			_recovery_hf = move_toward(_recovery_hf, 1.0 if mode == 2 else 0.0, dt / (25.0 if mode == 2 else 40.0))
		elif retro and mode == 2 and Bus.get_value("mission.event.sep_booster", false):
			# S/C 4 orbital whip stays extended until retro section jettison.
			_orbit_hf = minf(1, _orbit_hf + dt / 60.0)
	Bus.set_value("comms.hf.extension", _recovery_hf if landed else _orbit_hf)


func _transport(dt: float, available: bool, pcm: bool, reverse: bool, link: bool) -> void:
	var mode := "Off"
	var frame: Array = []
	if available and reverse:
		_head = maxf(0, _head - dt * PLAYBACK)
		mode = "Rewind ×22" if _head > 0 else "Rewound"
		if _head > 0 and not _blocks.is_empty():
			frame = _blocks[mini(_blocks.size() - 1, int(_head / BLOCK_SECONDS))]
	elif available and pcm:
		mode = "Record" if _head < TAPE_SECONDS else "Full"
		if mode == "Record" and dt > 0:
			var block := int(_head / BLOCK_SECONDS)
			# Playback leaves the tape intact. Record overwrites the current
			# block when resuming, crossing a block boundary or marking CALIB.
			if block != _last_block or _calibration > 0:
				_last_block = block
				var mark := 2 - int(Bus.get_value("ctl.tm.calib", 0)) if _calibration > 0 else 0
				var sample := [SimClock.get_seconds, Bus.get_value("dyn.alt_m", 0.0),
					Bus.get_value("dyn.speed_mps", 0.0), Bus.get_value("dyn.accel_g", 0.0), mark]
				if block >= _blocks.size():
					_blocks.append(sample)
				else:
					_blocks[block] = sample
			_head = minf(TAPE_SECONDS, _head + dt)
			if _head >= TAPE_SECONDS:
				mode = "Full"
	if mode != "Record":
		_last_block = -1
	Bus.set_value("tm.tape.mode", mode)
	Bus.set_value("tm.tape.position_s", _head)
	Bus.set_value("tm.tape.frame", frame)
	Bus.set_value("tm.dt_received", link and not frame.is_empty())


static func _state(channel: String) -> String:
	return "On" if Bus.get_value(channel, false) else "Off"


static func control_note(id: String) -> String:
	match id:
		"JettFairing":
			if Bus.get_value("seq.fairing_jettisoned", false):
				return "Fairing and scanner cover released"
			return "Fairing attached · Press after SECO" if FEEDS.either("boost_insert") else "Fairing attached · Check BOOST-INSERT power"
		"SecGuidance":
			var source: String = Bus.get_value("guid.booster.source", "")
			if source != "Separated" and not FEEDS.either("boost_cutoff"):
				return "Guidance %s · Check BOOST CUTOFF power" % source
			return "Booster guidance · %s" % source
		"BeaconCAdpt", "BeaconCRnty":
			var state := _state("comms.beacon.c_adpt" if id == "BeaconCAdpt" else "comms.beacon.c_rnty")
			return "%s %s · Ground track %s" % ["C-ADPT" if id == "BeaconCAdpt" else "C RNTY", state, _state("comms.beacon.tracking")]
		"BeaconResc":
			return "Rescue %s · Light %s" % [_state("comms.beacon.rescue"), _state("comms.beacon.light")]
		"AntSel":
			return "Link · %s" % Bus.get_value("comms.uhf.antenna", "")
		"HfAnt":
			var whip := "Recovery" if Bus.get_value("mission.phase", "") == "splashdown" else "Orbital"
			return "%s HF whip · %.0f%% out" % [whip, Bus.get_value("comms.hf.extension", 0.0) * 100]
		"TmCalib":
			if not Bus.get_value("elec.dcdc.powered", false):
				return "Calibration offline · Check DC-DC CONV"
			return "PCM calibration · MA22 " + _state("tm.ma22")
		"TmStby":
			return "Standby TM · " + str(Bus.get_value("tm.standby", "Off"))
		"TmMode":
			return "R/T %s · D/T %s · ACQ %s" % [_state("tm.realtime"), _state("tm.delayed"), _state("tm.acquisition")]
		"TapePlybk":
			var seconds := int(Bus.get_value("tm.tape.position_s", 0.0))
			return "PCM · %s · %d:%02d:%02d / 4 h" % [Bus.get_value("tm.tape.mode"), seconds / 3600, seconds / 60 % 60, seconds % 60]
	return ""


func report() -> String:
	var frame: Array = Bus.get_value("tm.tape.frame", [])
	var text := "C-ADPT %s · %s\n%s\n%s · %s\n%s · %s\n%s · %s\nGround receipt · R/T %s · D/T %s" % [
		_state("comms.beacon.c_adpt"), control_note("BeaconCRnty"), control_note("BeaconResc"),
		control_note("AntSel"), control_note("HfAnt"), control_note("TmMode"), control_note("TmStby"),
		control_note("TapePlybk"), "MA22 " + _state("tm.ma22"),
		_state("tm.rt_received"), _state("tm.dt_received")]
	if not frame.is_empty():
		text += "\nD/T frame · GET %.0f s · %.1f km · %.0f m/s · %.2f g" % [frame[0], frame[1] / 1000, frame[2], frame[3]]
		if frame[4] > 0:
			text += " · CALIB %d" % frame[4]
	return text + "\n%s · %s" % [control_note("SecGuidance"), "Fairing released" if _fairing else "Fairing attached"]


func snapshot() -> Dictionary:
	return {"orbit_hf": _orbit_hf, "recovery_hf": _recovery_hf, "calibration": _calibration,
		"head": _head, "last_block": _last_block, "blocks": _blocks.duplicate(true),
		"fairing": _fairing, "secondary": _secondary}


func begin_restore() -> void:
	_restoring = true


func cancel_restore() -> void:
	_restoring = false


static func _bounded(value: Variant, limit: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return clampf(float(value), 0, limit)
	return 0.0


func restored() -> void:
	var saved = _main._runtime.restored_guidance.get("ancillary", {})
	if not saved is Dictionary:
		saved = {}
	_launch_commands.clear()
	_fairing = saved.get("fairing") is bool and saved.fairing
	_secondary = saved.get("secondary") is bool and saved.secondary
	_orbit_hf = _bounded(saved.get("orbit_hf"), 1)
	_recovery_hf = _bounded(saved.get("recovery_hf"), 1)
	_calibration = _bounded(saved.get("calibration"), 1)
	_blocks = []
	_last_block = -1
	if saved.get("blocks") is Array and saved.blocks.size() <= ceili(TAPE_SECONDS / BLOCK_SECONDS):
		for sample in saved.blocks:
			if not sample is Array or sample.size() != 5 or not sample.all(_finite):
				break
			_blocks.append(sample.duplicate())
	_head = _bounded(saved.get("head"), _blocks.size() * BLOCK_SECONDS)
	if _finite(saved.get("last_block")) and saved.last_block >= 0 and saved.last_block < _blocks.size():
		_last_block = int(saved.last_block)
	_restoring = false
	tick(0.0)


static func _finite(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))
