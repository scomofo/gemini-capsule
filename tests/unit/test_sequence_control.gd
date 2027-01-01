## SEDR 300 Vol I IV/V sequence-control semantics for S/C 4.
extends GutTest

const ELECTRICAL := preload("res://src/systems/electrical.gd")
const SEQUENCE := preload("res://src/systems/sequence_control.gd")

var elec: Node
var seq: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	elec = ELECTRICAL.new()
	add_child_autofree(elec)
	seq = SEQUENCE.new()
	add_child_autofree(seq)


func _advance(sec: float = 0.1) -> void:
	SimClock.advance(sec)


func _squibs_on() -> void:
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	Bus.set_value("ctl.elec.squib_batt_2", 2)
	Bus.set_value("ctl.elec.squib_batt_3", 1)


func _retro_power() -> void:
	_squibs_on()
	Bus.set_value("ctl.seq.retro_power_arm", 1)


func _retro_rockets_arm() -> void:
	for i in range(1, 5):
		Bus.set_value("ctl.seq.retro_squib_%d" % i, 1)


func _pulse(channel: String) -> void:
	Bus.set_value(channel, true)
	_advance(0.02)
	Bus.set_value(channel, false)
	_advance(0.02)


func test_tr5_cues_and_btry_pwr_confirmation_are_state_not_attitude() -> void:
	_retro_power()
	Bus.set_value("mission.retrofire_get_s", 1000.0)
	SimClock.get_seconds = 699.9
	_advance(0.2)
	assert_eq(Bus.get_value("seq.ind.ind_retro_att"), 1, "TR-5 amber")
	assert_eq(Bus.get_value("seq.ind.o2_hi_rate"), 1)
	assert_eq(Bus.get_value("seq.ind.rcs"), 1)
	assert_eq(Bus.get_value("seq.ind.btry_pwr"), 1, "mains still off")
	for i in range(1, 5):
		Bus.set_value("ctl.elec.main_batt_%d" % i, 1)
	_advance()
	assert_eq(Bus.get_value("seq.ind.btry_pwr"), 2, "all four MAIN BATTERIES ON -> green")
	Bus.set_value("guid.retro_att_ok", false)
	_pulse("ctl.seq.ind_retro_att")
	assert_true(Bus.get_value("seq.retro_bias_selected"))
	assert_eq(Bus.get_value("seq.ind.ind_retro_att"), 2, "green confirms retro-bias selection")
	assert_false(Bus.get_value("guid.retro_att_ok"), "IND RETRO ATT is not an attitude-achieved lamp")
	Bus.set_value("mission.event.sep_retro", true)
	_advance()
	assert_false(Bus.get_value("seq.retro_bias_selected"), "retro jettison removes the retro bias (SEDR 300 p. 4-21)")


func test_tr30_separation_telelight_requires_retro_power_and_latches_green() -> void:
	Bus.set_value("mission.retrofire_get_s", 1000.0)
	SimClock.get_seconds = 969.9
	_advance(0.2)
	assert_eq(Bus.get_value("seq.ind.sep_oams"), 0, "TR-30 contact needs the CB4-2 retro common-control feed")
	_pulse("ctl.seq.sep_oams")
	assert_false(Bus.get_value("seq.cmd.sep_oams", false), "cue press cannot fire with retro bus unpowered")
	_retro_power()
	_advance()
	_pulse("ctl.seq.sep_oams")
	assert_true(Bus.get_value("seq.cmd.sep_oams"))
	assert_eq(Bus.get_value("seq.ind.sep_oams"), 2)
	_pulse("ctl.seq.sep_elec")
	_pulse("ctl.seq.sep_adapt")
	assert_true(Bus.get_value("seq.cmd.sep_elec"))
	assert_true(Bus.get_value("seq.cmd.sep_adapt"))
	assert_eq(Bus.get_value("seq.ind.sep_adapt"), 2)


func test_manual_retrofire_requires_all_four_retro_rocket_squibs() -> void:
	_retro_power()
	for i in range(1, 4):
		Bus.set_value("ctl.seq.retro_squib_%d" % i, 1)
	_pulse("ctl.seq.man_fire_retro")
	assert_false(Bus.get_value("seq.cmd.retro_fire", false), "three of four rocket squibs is not armed")
	Bus.set_value("ctl.seq.retro_squib_4", 1)
	_pulse("ctl.seq.man_fire_retro")
	assert_true(Bus.get_value("seq.cmd.retro_fire"))


func test_arm_auto_retro_latches_only_the_armed_state() -> void:
	_retro_power()
	_retro_rockets_arm()
	Bus.set_value("mission.retrofire_get_s", 1000.0)
	SimClock.get_seconds = 970.0
	_advance()
	_pulse("ctl.seq.arm_auto_retro")
	assert_eq(Bus.get_value("seq.ind.arm_auto_retro"), 2)
	assert_true(Bus.get_value("seq.auto_retro_armed"))
	assert_false(Bus.get_value("seq.cmd.retro_fire", false), "SequenceControl arms the timer path; MissionSequencer owns the TR contact")
	# Losing one rocket-squib arm removes the effective AUTO-ready state even
	# though the green crew-selection telelight remains latched.
	Bus.set_value("ctl.seq.retro_squib_4", 0)
	_advance()
	assert_false(Bus.get_value("seq.auto_retro_armed"))
	assert_eq(Bus.get_value("seq.ind.arm_auto_retro"), 2)


func test_jett_retro_is_crew_action_after_45_second_cue() -> void:
	_retro_power()
	Bus.set_value("mission.event_get.retro_1", 1000.0)
	Bus.set_value("ctl.seq.retro_jett_arm", 1)
	SimClock.get_seconds = 1044.8
	_advance(0.1)
	assert_eq(Bus.get_value("seq.ind.jett_retro"), 0)
	assert_almost_eq(Bus.get_value("seq.jett_retro_remaining_s"), 0.1, 1e-6)
	_pulse("ctl.seq.jett_retro")
	assert_false(Bus.get_value("seq.cmd.sep_retro", false), "cannot jettison before cue")
	SimClock.get_seconds = 1044.9
	_advance(0.2)
	assert_eq(Bus.get_value("seq.ind.jett_retro"), 1)
	assert_eq(Bus.get_value("seq.jett_retro_remaining_s"), 0.0)
	_pulse("ctl.seq.jett_retro")
	assert_true(Bus.get_value("seq.cmd.sep_retro"))
	assert_eq(Bus.get_value("seq.ind.jett_retro"), 0, "pressed jettison extinguishes cue")
	assert_null(Bus.get_value("seq.jett_retro_remaining_s"))


func test_landing_barostats_are_cues_and_never_auto_deploy() -> void:
	Bus.set_value("ctl.elec.main_batt_1", 1)
	_squibs_on()
	Bus.set_value("ctl.seq.landing_arm", 1)
	Bus.set_value("dyn.alt_m", 12000.0)
	_advance()
	assert_true(Bus.get_value("seq.ind.40k"))
	assert_false(Bus.get_value("seq.ind.10_6k"))
	assert_false(Bus.get_value("seq.cmd.drogue", false), "40K cue does not deploy drogue")
	Bus.set_value("dyn.alt_m", 3000.0)
	_advance()
	assert_true(Bus.get_value("seq.ind.10_6k"))
	assert_false(Bus.get_value("seq.cmd.para", false), "10.6K cue does not deploy main")
	_pulse("ctl.seq.hi_alt_drogue")
	assert_true(Bus.get_value("seq.cmd.drogue"))
	_pulse("ctl.seq.para")
	assert_true(Bus.get_value("seq.cmd.para"))
	_pulse("ctl.seq.landing_att")
	assert_true(Bus.get_value("seq.cmd.landing_att"))


func test_accepted_commands_survive_snapshot_restore() -> void:
	_retro_power()
	_retro_rockets_arm()
	_pulse("ctl.seq.man_fire_retro")
	var snap: Dictionary = seq.snapshot()
	var seq2: Node = SEQUENCE.new()
	add_child_autofree(seq2)
	seq2.restore(snap)
	seq2.publish_state()
	assert_true(Bus.get_value("seq.cmd.retro_fire"), "accepted command is explicit replay state")
