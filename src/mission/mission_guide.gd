## Join the interactive Gemini IV flight using the same steps as the standalone
## procedures. The runner's independent start fixtures remain unchanged.
extends RefCounted

const FULL := "G4-FULL-FLIGHT-001"
const POWER := "G4-PRELAUNCH-POWER-001"
const LAUNCH := "G4-LAUNCH-INSERTION-001"
const PREP := "G4-RETRO-PREP-001"
const RETRO := "G4-RETRO-FIRE-001"
const ENTRY := "G4-ENTRY-CHUTE-001"
const PROCEDURES := "res://assets/data/missions/gemini_4/procedures/"

const PHASE_NAMES := {
	"prelaunch": "Prelaunch", "launch": "Launch", "insertion": "Orbital insertion",
	"orbit_coast": "Orbital coast", "retro_prep": "Retro preparation", "retrofire": "Retrofire",
	"coast_to_entry": "Coast to re-entry", "reentry": "Re-entry",
	"chute_descent": "Drogue descent", "main_descent": "Main parachute descent", "splashdown": "Splashdown",
}


static func _index(steps: Array, target: String) -> int:
	for i in steps.size():
		if steps[i].get("target") == target:
			return i
	return steps.size()


static func _compose(sections: Array) -> Array:
	var result := []
	for section in sections:
		var steps: Array = ProcedureRunner.load_json(PROCEDURES + section.procedure + ".json").steps
		var start := 0
		var end := steps.size()
		if section.has("from"):
			start = _index(steps, section.from)
		if section.has("after"):
			start = _index(steps, section.after) + 1
		if section.has("through"):
			end = _index(steps, section.through) + 1
		assert(start < end and end <= steps.size(), "Missing flight section boundary in " + section.procedure)
		for i in range(start, end):
			steps[i]["section"] = section.title
			result.append(steps[i])
	return result


## Returns the first outstanding observation. Use authoritative flight phase
## and one-shot history, never the selected menu item or a simulated button.
static func prepare(proc: Dictionary) -> int:
	var id: String = proc.get("id", "")
	if id == POWER and Bus.get_value("mission.phase") == "prelaunch" and Bus.get_value("elec.bus.main.powered", false):
		# Returning to the pad checklist after power-up need not start with
		# an unpowered bus. The guide still verifies each switch and feed.
		proc.preconditions = []
		return 0
	if id not in [FULL, LAUNCH, PREP, RETRO, ENTRY]:
		return 0
	if id == FULL:
		proc.steps = _compose(proc.sections)
	var steps: Array = proc.steps
	var phase := str(Bus.get_value("mission.phase", ""))
	if id in [FULL, LAUNCH]:
		# The sequencer only publishes one-shots once they fire. Before
		# separation the live command latch is the observable negative check.
		for st in steps:
			if st.get("target") == "mission.event.sep_booster" and st.get("is_true") == false:
				st.target = "seq.cmd.sep_spcft"
		if phase in ["launch", "insertion"]:
			proc.preconditions = []
			if phase == "insertion":
				for i in range(_index(steps, "mission.event.seco"), steps.size()):
					if steps[i].get("action") == "advance_time":
						steps[i]["from_event"] = "seco"
						return i
			var beco := _index(steps, "mission.event.beco")
			if Bus.get_value("mission.event.beco", false):
				for i in range(beco, steps.size()):
					if steps[i].get("equals") == "insertion":
						return i
			return beco
		if phase == "prelaunch" or id == LAUNCH:
			return 0
		if phase == "orbit_coast":
			# A direct practice orbit has a synthetic separation at GET zero.
			# Offer a confirmed pad start there. A flown launch continues.
			if float(Bus.get_value("mission.event_get.sep_booster", 0.0)) > 0.0:
				proc.preconditions = []
				return _index(steps, "mission.event.sep_booster") + 1
			return 0
	if phase not in ["retro_prep", "retrofire", "coast_to_entry", "reentry",
			"chute_descent", "main_descent", "emergency_main_descent", "abort_retrofire", "splashdown"]:
		return 0
	proc.preconditions = []
	if phase == "retro_prep":
		if Bus.get_value("mission.event.sep_equip", false):
			return _index(steps, "ManFireRetro")
		for pair in [["mission.event.sep_elec", "SepAdapt"], ["mission.event.sep_oams_line", "SepElec"],
				["seq.retro_bias_selected", "SepOamsLine"]]:
			if Bus.get_value(pair[0], false):
				return _index(steps, pair[1])
		if Bus.get_value("seq.rcs_activated", false):
			if Bus.get_value("ctl.platform.mode") == 4 and Bus.get_value("ctl.ace.mode") == 6:
				return _index(steps, "guid.retro_att_ok")
			return _index(steps, "RcsActivate") + 1
		return _index(steps, "RcsActivate")
	if id == PREP:
		return steps.size()
	if phase == "abort_retrofire":
		return _index(steps, "seq.ind.jett_retro")
	if phase == "retrofire":
		var burn := _index(steps, "retro.complete")
		return burn if burn < steps.size() else _index(steps, "seq.ind.jett_retro")
	if phase == "reentry" and id == RETRO:
		return steps.size()
	if phase in ["coast_to_entry", "reentry"]:
		# The entry fixture has jettisoned the retro section, but still
		# needs safing, landing arm and computer setup before descent.
		for i in range(_index(steps, "JettRetro"), steps.size()):
			if steps[i].get("target") == "RetroPowerArm":
				return i
	if id == RETRO:
		return steps.size()
	if phase == "chute_descent":
		return _index(steps, "HiAltDrogue") + 1
	if phase in ["main_descent", "emergency_main_descent"]:
		return _index(steps, "LandingAtt") + 1 if Bus.get_value("mission.event.landing_att", false) else _index(steps, "recovery.main_full_open")
	if Bus.get_value("mission.event.para_jett", false):
		return _index(steps, "ParaJett") + 1
	return _index(steps, "ParaJett")
