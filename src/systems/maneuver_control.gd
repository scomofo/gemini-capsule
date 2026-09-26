## Crew translation command from the maneuver (T-handle) controller
## (COCKPIT_SPEC L_MANEUVER_CTL) to the OAMS translation thrusters, TCAs
## 9-16. Each axis is on/off: a command past DETENT fires every thruster
## in that direction's translation group at full valve-open duty for as
## long as it is held. There is no proportional control.
##
## Ticks in SYSTEMS after the ACE, which has already written every
## thruster's command for this step. A translation thruster the crew
## commands is opened; any other thruster keeps the ACE's command. This is
## the same max(translation, attitude) rule as the station-keeping harness.
## Dynamics still gates each jet at the actuator: OAMS present only while the
## adapter is connected, and each TCA behind its own overhead breaker.
##
## The translation jets need CONTROL POWER OAMS at MANUVR & ATT and the OAMS
## PROPELLANT switch ON, armed by the overhead OAMS CNTL PROP breaker
## (SEDR 300 Fig. 3-5 sheets 3-4; [estimated], oams_propellant.gd). An
## unpublished switch does not gate. Above 10x time acceleration crew input
## is locked and nothing fires.
## Stateless: nothing to checkpoint. The command channels are ctl.* inputs.
##
## Reads:  ctl.ctlpwr.oams, ctl.prop.oams, ctl.elec.cb.oams_cntl_prop, ctl.maneuver.x|y|z (-1..1; body frame: +x forward (nose),
##         +y right (starboard), +z down (crew-down))
## Writes: prop.thruster.<id>.cmd|duty for the commanded translation TCAs,
##         maneuver.firing ("x+;z-" style list, "" when none)
extends Node

## A command at or past this magnitude closes that axis's switch.
const DETENT := 0.5
const OAMS_PROPELLANT := preload("res://src/systems/oams_propellant.gd")

var table: ThrusterTable


func _ready() -> void:
	if table == null:
		table = ThrusterTable.load_default()
	SimClock.add_ticker(tick, SimClock.Stage.SYSTEMS)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


## The translation groups commanded now, e.g. ["trans_x+", "trans_z-"].
func commanded_groups() -> Array[String]:
	var out: Array[String] = []
	if SimClock.controls_locked():
		return out
	if int(Bus.get_value("ctl.ctlpwr.oams", 2)) != 2 or not OAMS_PROPELLANT.on():
		return out
	for axis in ["x", "y", "z"]:
		var v := float(Bus.get_value("ctl.maneuver." + axis, 0.0))
		if absf(v) >= DETENT:
			out.append("trans_%s%s" % [axis, "+" if v > 0.0 else "-"])
	return out


func tick(_dt: float) -> void:
	var groups := commanded_groups()
	var labels := PackedStringArray()
	for g in groups:
		labels.append(g.trim_prefix("trans_"))
		for id in table.thrusters:
			if (table.thrusters[id]["groups"] as Array).has(g):
				Bus.set_value("prop.thruster.%s.cmd" % id, true)
				Bus.set_value("prop.thruster.%s.duty" % id, 1.0)
	Bus.set_value("maneuver.firing", ";".join(labels))
