## Crew-visible results of interlocked pushbuttons. Sample after the systems
## tick. A command can latch before the mission phase changes on the next tick.
extends RefCounted

const ANCILLARY := preload("res://src/systems/ancillary.gd")
const CONFIRMATIONS := {
	"ctl.seq.jett_fairing": "seq.fairing_jettisoned",
	"ctl.seq.sep_spcft": "seq.cmd.sep_spcft",
	"ctl.seq.ind_retro_att": "seq.retro_bias_selected",
	"ctl.seq.o2_hi_rate": "ecs.o2.high_rate_open",
	"ctl.seq.rcs_activate": "seq.rcs_activated",
	"ctl.seq.sep_oams": "seq.cmd.sep_oams",
	"ctl.seq.sep_elec": "seq.cmd.sep_elec",
	"ctl.seq.sep_adapt": "seq.cmd.sep_adapt",
	"ctl.seq.arm_auto_retro": "seq.auto_retro_armed",
	"ctl.seq.man_fire_retro": "seq.cmd.retro_fire",
	"ctl.seq.jett_retro": "seq.cmd.sep_retro",
	"ctl.seq.hi_alt_drogue": "seq.cmd.drogue",
	"ctl.seq.para": "seq.cmd.para",
	"ctl.seq.landing_att": "seq.cmd.landing_att",
	"ctl.seq.para_jett": "seq.cmd.para_jett",
	"ctl.seq.emerg_drogue": "seq.cmd.emerg_drogue",
	"ctl.comp.start": "guid.comp.running",
	"ctl.timer.start": "time.event_timer_running",
	"ctl.timer.reset": "elec.feed.event_timer.powered",
	"ctl.timer.stop": "elec.feed.event_timer.powered",
}


static func accepted(channel: String) -> bool:
	if not CONFIRMATIONS.has(channel):
		return true
	return bool(Bus.get_value(CONFIRMATIONS[channel], false))


## Show live equipment feedback if the subsystem is fitted in this scene.
static func control_note(id: String) -> String:
	if Bus.has_channel("comms.uhf.antenna"):
		var note := ANCILLARY.control_note(id)
		if not note.is_empty():
			return note
	match id:
		"AttControl":
			if Bus.get_value("ctl.ace.mode", -1) == 5:
				return "Horizon scanning is not simulated."
		"CompMode":
			if Bus.get_value("ctl.comp.mode", -1) in [2, 3]:
				return "This mode was unavailable on Gemini IV."
		"AcPower":
			if Bus.get_value("ctl.elec.ac_power", -1) == 2:
				return "ACME loads are not simulated."
		"PlatformReset": return "Select CAGE, then reset to recover platform loss."
		"SecGuidance": return "Secondary guidance is not simulated."
		"JettFairing": return "Fairing jettison is not simulated."
		"OamsReg": return "Regulator action is not simulated."
		"BeaconResc", "BeaconCAdpt", "BeaconCRnty": return "Beacon transmission is not simulated."
		"AntSel", "HfAnt": return "Antenna operation is not simulated."
		"TmCalib", "TmStby", "TmMode": return "Telemetry switching is not simulated."
		"TapePlybk": return "Tape playback is not simulated."
	return ""
