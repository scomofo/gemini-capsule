## Source-backed Gemini IV sequence-panel semantics from SEDR 300 Vol. I,
## Section IV (pp. 4-41..4-59) and the SC-3/4 electrical description in
## Section V. Physical panel controls publish ctl.seq.*; this node applies
## power/arm interlocks and publishes accepted seq.cmd.* actions plus the
## amber/green telelight states.
##
## It deliberately does not invent the missing Section VIII ACE control laws.
## Guidance attitude truth (guid.retro_att_ok) is separate from IND RETRO ATT:
## the latter confirms that the crew selected the retro FDI bias, not that the
## spacecraft has reached the requested attitude.
extends Node

const FEEDS := preload("res://src/systems/sequence_feeds.gd")

const OFF := 0
const AMBER := 1
const GREEN := 2
const FT_TO_M := 0.3048
const INPUT_CHANNELS := [
	"ctl.seq.sep_spcft", "ctl.seq.ind_retro_att",
	"ctl.seq.rcs_activate", "ctl.seq.sep_oams", "ctl.seq.sep_elec",
	"ctl.seq.sep_adapt", "ctl.seq.arm_auto_retro", "ctl.seq.man_fire_retro",
	"ctl.seq.jett_retro", "ctl.seq.hi_alt_drogue", "ctl.seq.para",
	"ctl.seq.landing_att", "ctl.seq.para_jett", "ctl.seq.emerg_drogue",
]

## Physical one-shot isolation state is separate from the K11-5 green latch.
var rcs_isolation_open: bool = false
var abort_jett_delay_s: float = 45.0

## Accepted one-shot crew actions are kept here so checkpoint/restore cannot
## lose a command in the one fixed-step gap between SequenceControl (SYSTEMS)
## and MissionSequencer (MISSION) consuming it on the next step.
var latched := {
	"boost_shutdown": false, "abort_request": false, "abort_separation": false,
	"abort_salvo": false,
	"abort_retro_1": false, "abort_retro_2": false, "abort_retro_3": false, "abort_retro_4": false,
	"sep_spcft": false,
	"ind_retro_att": false,
	"rcs": false,
	"sep_oams": false,
	"sep_elec": false,
	"sep_adapt": false,
	"arm_auto_retro": false,
	"retro_fire": false,
	"jett_retro": false,
	"drogue": false,
	"para": false,
	"landing_att": false,
	"para_jett": false,
	"emerg_drogue": false,
}
var _prev: Dictionary = {}


func _ready() -> void:
	SimClock.add_ticker(tick, SimClock.Stage.SYSTEMS)
	publish_state()


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


func _edge(channel: String) -> bool:
	var now := bool(Bus.get_value(channel, false))
	var was := bool(_prev.get(channel, false))
	_prev[channel] = now
	return now and not was


func _bus_powered(name: String) -> bool:
	return bool(Bus.get_value("elec.bus.%s.powered" % name, false))


func _bia_powered(source_bus: String) -> bool:
	# SEDR 300 IV 4-47: BOOST-INSERT ARM connects three separate feeds;
	# Common Control is not an extra series interlock in the SEP squib path.
	return int(Bus.get_value("ctl.seq.boost_insert_arm", 0)) == 1 \
		and _bus_powered(source_bus)


func _bia_squib_power_available() -> bool:
	return FEEDS.either("boost_insert")


func _retro_sequence_powered() -> bool:
	return FEEDS.either("retro_seq")


func _landing_powered() -> bool:
	return FEEDS.either("landing_seq")


func _retro_rockets_armed() -> bool:
	if not FEEDS.retro_squib():
		return false
	for i in range(1, 5):
		if int(Bus.get_value("ctl.seq.retro_squib_%d" % i, 0)) != 1:
			return false
	return true


func _all_main_batteries_on() -> bool:
	for i in range(1, 5):
		# MAIN BATTERIES: 0 OFF / 1 ON / 2 TEST. Only ON counts for BTRY PWR.
		if int(Bus.get_value("ctl.elec.main_batt_%d" % i, 0)) != 1:
			return false
	return true


func _retrofire_get() -> float:
	return float(Bus.get_value("mission.retrofire_get_s", -1.0))


func _retro_cue_active(seconds_before: float) -> bool:
	var tr := _retrofire_get()
	return tr >= 0.0 and SimClock.get_seconds >= tr - seconds_before


func tick(_dt: float) -> void:
	_abort_controls()
	# IV 4-10/4-53 and Fig. 4-4: SEP SPCFT is a crew squib command.
	# The roughly 20 s thrust-decay wait is procedural, not an electrical
	# interlock. This path also permits manual separation after crew shutdown
	# for mode III; the handle-driven Z70 abort chain is separate.
	if _edge("ctl.seq.sep_spcft") and _bia_squib_power_available() \
			and ((str(Bus.get_value("mission.phase", "")) == "insertion" and bool(Bus.get_value("mission.event.seco", false))) \
			or (str(Bus.get_value("mission.phase", "")) == "launch_shutdown" and bool(Bus.get_value("mission.event.boost_shutdown", false)))):
		latched["sep_spcft"] = true

	# TR-5 minute cue group for S/C 3/4 (FAM IV pp. 4-53..4-54).
	if _edge("ctl.seq.ind_retro_att") and FEEDS.powered("att_ind_retro"):
		latched["ind_retro_att"] = true
	# Fig. 4-5 / IV 4-15..16: either RETRO squib bus fires BOTH rings;
	# neither Common Control nor TR-5 is in the firing path. This contact is
	# level-held: restoring its supply while held can fire the pyros. K11-5
	# confirmation needs Common Control while a firing-relay contact is closed.
	var rcs_held := bool(Bus.get_value("ctl.seq.rcs_activate", false))
	_prev["ctl.seq.rcs_activate"] = rcs_held
	if rcs_held and FEEDS.either("rcs_squib"):
		rcs_isolation_open = true
		if FEEDS.powered("acme_control"):
			latched["rcs"] = true

	# TR-30 second separation/retro-arm group (FAM IV pp. 4-55..4-56).
	if _edge("ctl.seq.sep_oams") and _retro_sequence_powered():
		latched["sep_oams"] = true
	if _edge("ctl.seq.sep_elec") and _retro_sequence_powered():
		latched["sep_elec"] = true
	if _edge("ctl.seq.sep_adapt") and _retro_sequence_powered():
		latched["sep_adapt"] = true
	if _edge("ctl.seq.arm_auto_retro") and FEEDS.powered("retro_auto") and _retro_rockets_armed():
		latched["arm_auto_retro"] = true
	if _edge("ctl.seq.man_fire_retro") and FEEDS.powered("retro_man") and _retro_rockets_armed():
		latched["retro_fire"] = true

	# AUTO retrofire timing belongs to the Time Reference/MissionSequencer:
	# this node only supplies the source-backed armed state. mission.json keeps
	# the TR condition visible to next_scheduled_get(), so coarse coast steps
	# cannot cross the timer contact.

	# JETT RETRO is a crew action after the 45 s cue, not an automatic event.
	if _edge("ctl.seq.jett_retro") and _retro_sequence_powered() \
			and int(Bus.get_value("ctl.seq.retro_jett_arm", 0)) == 1 \
			and _jett_retro_remaining() == 0.0:
		latched["jett_retro"] = true

	# Landing buses must be armed before the crew chute controls can fire.
	if _edge("ctl.seq.hi_alt_drogue") and _landing_powered():
		latched["drogue"] = true
	if _edge("ctl.seq.para") and _landing_powered():
		latched["para"] = true
	if _edge("ctl.seq.landing_att") and _landing_powered():
		latched["landing_att"] = true
	if _edge("ctl.seq.para_jett") and _landing_powered() and bool(Bus.get_value("dyn.landed", false)):
		latched["para_jett"] = true
	# The implemented emergency recovery branch starts in these two flight
	# phases. This capability boundary is not an historical altitude lock.
	if _edge("ctl.seq.emerg_drogue") and _landing_powered() \
			and str(Bus.get_value("mission.phase", "")) in ["reentry", "chute_descent"]:
		latched["emerg_drogue"] = true

	publish_state()


func _abort_controls() -> void:
	var phase := str(Bus.get_value("mission.phase", ""))
	var handle := int(Bus.get_value("ctl.seq.abort_handle", 0))
	# Ideal maintained shutdown contact through the ABORT detent. No restart.
	if phase == "launch" and handle >= 1 and FEEDS.either("boost_cutoff"):
		latched["boost_shutdown"] = true
	if phase not in ["launch", "launch_shutdown", "insertion", "abort_retrofire"] or not FEEDS.abort_contact():
		return
	if not latched["abort_request"]:
		var alt := float(Bus.get_value("dyn.alt_m", INF))
		# IV 4-41: mode I-II permits manual jettison after 7 s at 15-25 kft.
		abort_jett_delay_s = 7.0 if alt >= 15000.0 * FT_TO_M and alt <= 25000.0 * FT_TO_M else 45.0
	latched["abort_request"] = true
	# IV 4-37..40, Fig 4-10: K3-59 -> both RCS rings -> K11-25;
	# K3-36 plus the retro sequence feed operate the Z70 separation chain.
	if FEEDS.either("rcs_squib"):
		rcs_isolation_open = true
		if FEEDS.powered("acme_control"):
			latched["rcs"] = true
		if FEEDS.either("retro_seq"):
			latched["abort_separation"] = true
	# Salvo bypasses delay relays, NOT CB4-1 or individual motor ARM switches.
	if latched["abort_separation"] and FEEDS.powered("retro_auto"):
		latched["abort_salvo"] = true
		for i in range(1, 5):
			if FEEDS.retro_squib() and int(Bus.get_value("ctl.seq.retro_squib_%d" % i, 0)) == 1:
				latched["abort_retro_%d" % i] = true


func _jett_retro_remaining() -> Variant:
	var abort_at = Bus.get_value("mission.event_get.abort_salvo", null)
	var retro_at = Bus.get_value("mission.event_get.retro_1", null)
	var fired = retro_at if retro_at != null else abort_at
	var delay := abort_jett_delay_s if abort_at != null else 45.0
	return maxf(0.0, delay - (SimClock.get_seconds - float(fired))) if fired != null else null


func _telelight(name: String, cue: bool) -> int:
	if latched.get(name, false):
		return GREEN
	return AMBER if cue else OFF


func publish_state() -> void:
	FEEDS.publish()
	var tr5 := FEEDS.powered("tr5") and _retro_cue_active(300.0)
	var tr30 := FEEDS.powered("retro_man") and _retro_cue_active(30.0)
	# Old checkpoint fixtures may already carry the historical separation event
	# without the new SequenceControl state. Treat that truth as jettison done so
	# a restored re-entry checkpoint cannot resurrect the JETT RETRO amber cue.
	var retro_jett_done := bool(latched["jett_retro"]) or bool(Bus.get_value("mission.event.sep_retro", false))

	Bus.set_value("seq.bia.squib_1_powered", _bia_powered("oams_squib_1"))
	Bus.set_value("seq.bia.squib_2_powered", _bia_powered("oams_squib_2"))
	Bus.set_value("seq.bia.common_control_powered", _bia_powered("common_control"))
	# IV 4-11/4-12: this is a green-only indication. The event idealizes the
	# two-of-three separation sensors; no clearance distance is simulated.
	# Sensor relays need BIA squib power even after separation. The telelight
	# renderer separately applies the Main Bus normal/test lamp supply.
	var separated := bool(Bus.get_value("mission.event.sep_booster", false))
	Bus.set_value("seq.ind.sep_spcft", GREEN if separated and _bia_squib_power_available() else OFF)
	# Retro jettison removes the retro bias (SEDR 300 p. 4-21).
	Bus.set_value("seq.retro_bias_selected", bool(latched["ind_retro_att"]) and not retro_jett_done)
	Bus.set_value("seq.rcs_activated", rcs_isolation_open)
	Bus.set_value("seq.auto_retro_armed", bool(latched["arm_auto_retro"]) and FEEDS.powered("retro_auto") and _retro_rockets_armed())

	# JETT RETRO removes the retro-bias/separation indications (FAM IV 4-56).
	Bus.set_value("seq.ind.ind_retro_att", OFF if retro_jett_done else _telelight("ind_retro_att", tr5))
	# SC-4 Fig. 4-5 / VI 6-28: green follows the electrical confirmation
	# latch, not just valve position. Unpowered mechanical RECOCK can leave
	# this indication latched while the normal oxygen route is restored.
	var o2_latched := bool(Bus.get_value("ecs.o2.disconnect_latched", false))
	Bus.set_value("seq.ind.o2_hi_rate", GREEN if o2_latched else (AMBER if tr5 else OFF))
	Bus.set_value("seq.ind.rcs", _telelight("rcs", tr5))
	var btry := GREEN if _all_main_batteries_on() and FEEDS.powered("seq_lights_control") else (AMBER if tr5 else OFF)
	Bus.set_value("seq.ind.btry_pwr", btry)
	Bus.set_value("seq.ind.sep_oams", OFF if retro_jett_done else _telelight("sep_oams", tr30))
	Bus.set_value("seq.ind.sep_elec", OFF if retro_jett_done else _telelight("sep_elec", tr30))
	Bus.set_value("seq.ind.sep_adapt", OFF if retro_jett_done else _telelight("sep_adapt", tr30))
	Bus.set_value("seq.ind.arm_auto_retro", OFF if retro_jett_done else _telelight("arm_auto_retro", tr30))
	var remaining = _jett_retro_remaining() if not retro_jett_done else null
	Bus.set_value("seq.jett_retro_remaining_s", remaining)
	Bus.set_value("seq.ind.jett_retro", AMBER if remaining == 0.0 else OFF)

	for id in ["boost_shutdown", "abort_request", "abort_separation", "abort_salvo", "abort_retro_1", "abort_retro_2", "abort_retro_3", "abort_retro_4"]:
		Bus.set_value("seq.cmd." + id, bool(latched[id]))
	# Accepted commands are explicit latched state, not transient Bus leftovers.
	Bus.set_value("seq.cmd.sep_spcft", bool(latched["sep_spcft"]))
	Bus.set_value("seq.cmd.sep_oams", bool(latched["sep_oams"]))
	Bus.set_value("seq.cmd.sep_elec", bool(latched["sep_elec"]))
	Bus.set_value("seq.cmd.sep_adapt", bool(latched["sep_adapt"]))
	Bus.set_value("seq.cmd.retro_fire", bool(latched["retro_fire"]))
	Bus.set_value("seq.cmd.sep_retro", bool(latched["jett_retro"]))
	Bus.set_value("seq.cmd.drogue", bool(latched["drogue"]))
	Bus.set_value("seq.cmd.para", bool(latched["para"]))
	Bus.set_value("seq.cmd.landing_att", bool(latched["landing_att"]))
	Bus.set_value("seq.cmd.para_jett", bool(latched["para_jett"]))
	Bus.set_value("seq.cmd.emerg_drogue", bool(latched["emerg_drogue"]))

	# Barostat indicators are cues only; they do not deploy a parachute.
	var alt := float(Bus.get_value("dyn.alt_m", INF))
	Bus.set_value("seq.ind.40k", FEEDS.powered("para_control") and FEEDS.powered("seq_lights") and alt <= 40000.0 * FT_TO_M and alt > 0.0)
	Bus.set_value("seq.ind.10_6k", FEEDS.powered("para_control") and FEEDS.powered("seq_lights") and alt <= 10600.0 * FT_TO_M and alt > 0.0)


func snapshot() -> Dictionary:
	var inputs := {}
	for channel in INPUT_CHANNELS:
		inputs[channel] = bool(_prev.get(channel, false))
	return {"latched": latched.duplicate(true), "previous_inputs": inputs,
		"rcs_isolation_open": rcs_isolation_open, "abort_jett_delay_s": abort_jett_delay_s}


func restore(d: Dictionary) -> void:
	var restored_abort_jett_delay_s := float(d.get("abort_jett_delay_s", 45.0))
	assert(restored_abort_jett_delay_s in [7.0, 45.0],
		"sequence_control.abort_jett_delay_s must be 7 or 45")
	for k in latched:
		latched[k] = bool(d.get("latched", {}).get(k, false))
	# Earlier v7 snapshots had one selection/green latch: true implies an
	# accepted activation; false remains unactivated. New saves retain both.
	rcs_isolation_open = bool(d.get("rcs_isolation_open", latched["rcs"]))
	# Retain rejected/held edges and fresh, not-yet-consumed edges separately.
	# For legacy checkpoints, synchronize held commands instead of inventing
	# a new press when power/arming is subsequently restored.
	# RCS uses its live held contact above, independently of this edge history.
	var inputs: Dictionary = d.get("previous_inputs", {})
	for channel in INPUT_CHANNELS:
		_prev[channel] = bool(inputs.get(channel, Bus.get_value(channel, false)))
	abort_jett_delay_s = restored_abort_jett_delay_s
