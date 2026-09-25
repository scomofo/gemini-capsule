## The pedestal CONTROL POWER and PROPELLANT switches (SEDR 300 Fig. 3-5
## sheet 3): OAMS MANUVR & ATT / ATT / OFF and RCS A, B ACME / OFF / DIRECT
## decide what powers and flies the attitude jets. Semantics [estimated].
extends GutTest

const ACE := preload("res://src/systems/ace.gd")
const ELECTRICAL := preload("res://src/systems/electrical.gd")
const MANEUVER := preload("res://src/systems/maneuver_control.gd")

var _ace: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_ace = ACE.new()
	add_child_autofree(_ace)
	Bus.set_value("seq.rcs_activated", true)
	Bus.set_value("elec.bus.main.powered", true)


func _power(oams: int, rcs_a: int, rcs_b: int) -> void:
	Bus.set_value("ctl.ctlpwr.oams", oams)
	Bus.set_value("ctl.ctlpwr.rcs_a", rcs_a)
	Bus.set_value("ctl.ctlpwr.rcs_b", rcs_b)


func test_the_ace_is_powered_by_any_control_power_position_that_uses_it() -> void:
	var elec: Node = ELECTRICAL.new()
	add_child_autofree(elec)
	Bus.set_value("ctl.elec.main_batt_1", 1)
	for case in [[0, 0, 0, false], [1, 0, 0, true], [2, 0, 0, true], [0, 1, 0, true], [0, 0, 1, true], [0, 2, 2, false]]:
		_power(case[0], case[1], case[2])
		elec.tick(0.0)
		assert_eq(Bus.get_value("elec.load.ace.powered"), case[3], "OAMS %d, RCS A %d, RCS B %d" % [case[0], case[1], case[2]])


func test_oams_control_power_flies_oams_and_otherwise_the_acme_rings() -> void:
	_power(ACE.OamsPower.ATT, ACE.RcsPower.ACME, ACE.RcsPower.ACME)
	assert_eq(_ace.active_systems(ACE.Mode.RATE_CMD), ["OAMS"] if ACE.ADAPTER_INTERFACE.connected() else [])
	_power(ACE.OamsPower.OFF, ACE.RcsPower.ACME, ACE.RcsPower.OFF)
	assert_eq(_ace.active_systems(ACE.Mode.RATE_CMD), ["RCS_A"])
	_power(ACE.OamsPower.ATT, ACE.RcsPower.OFF, ACE.RcsPower.ACME)
	assert_eq(_ace.active_systems(ACE.Mode.REENTRY_RATE_CMD), ["RCS_B"], "re-entry modes fly the rings")
	Bus.set_value("ctl.prop.rcs_b", 0)
	assert_eq(_ace.active_systems(ACE.Mode.REENTRY_RATE_CMD), [], "a ring needs its PROPELLANT switch ON")


func test_a_direct_ring_fires_from_the_hand_controller_without_the_ace() -> void:
	_power(ACE.OamsPower.OFF, ACE.RcsPower.DIRECT, ACE.RcsPower.OFF)
	Bus.set_value("elec.load.ace.powered", false)
	Bus.set_value("ctl.hand_controller.pitch", 1.0)
	_ace.tick(0.02)
	var fired := []
	for id in _ace.table.thrusters:
		if float(Bus.get_value("prop.thruster.%s.duty" % id, 0.0)) > 0.0:
			fired.append(id)
	assert_eq(fired.size(), _ace.table.group_in_system("pitch+", "RCS_A").size(), "only ring A's pitch-up jets")
	for id in fired:
		assert_eq(_ace.table.thrusters[id]["system"], "RCS_A")
	Bus.set_value("ctl.hand_controller.pitch", 0.0)
	_ace.tick(0.02)
	for id in fired:
		assert_eq(float(Bus.get_value("prop.thruster.%s.duty" % id)), 0.0, "stops when released")


func test_translation_needs_maneuver_and_attitude_control_power() -> void:
	var maneuver: Node = MANEUVER.new()
	add_child_autofree(maneuver)
	Bus.set_value("ctl.maneuver.x", 1.0)
	Bus.set_value("ctl.ctlpwr.oams", ACE.OamsPower.ATT)
	assert_eq(maneuver.commanded_groups().size(), 0, "ATT alone gives no translation")
	Bus.set_value("ctl.ctlpwr.oams", ACE.OamsPower.MANUVR_ATT)
	assert_eq(maneuver.commanded_groups(), ["trans_x+"])
	Bus.set_value("ctl.prop.oams", 0)
	assert_eq(maneuver.commanded_groups().size(), 0, "OAMS PROPELLANT OFF")
