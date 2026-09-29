## Source regressions for the SC-4 re-entry control configuration and TE-385
## retro motor. These tests distinguish source-backed design/family values
## from still-estimated control geometry, aero and Isp.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")
const RETRO_PATH := "res://assets/data/spacecraft/retro.json"
const TE385_PATH := "res://reference/te385_retro_motor.json"

var ace


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	ace = ACE.new()
	add_child_autofree(ace)
	Bus.set_value("elec.load.ace.powered", true)
	# RCS must be activated before either ring flies (RCS isolation), as on the pad-to-entry path.
	Bus.set_value("seq.rcs_activated", true)
	Bus.set_value("ctl.ace.mode", ACE.Mode.REENTRY_RATE_CMD)


func test_reentry_rate_command_uses_sourced_axis_deadbands() -> void:
	# SEDR 300 / F917: RE-ENT RATE CMD uses ±4 deg/s pitch/yaw and
	# ±2 deg/s roll. These are no longer tuned from the current aero model.
	assert_almost_eq(ace.reentry_rate_deadband_deg_s, 4.0, 1e-9)
	assert_almost_eq(ace.reentry_roll_deadband_deg_s, 2.0, 1e-9)
	# A +3.9 deg/s pitch rate is inside the source deadband: no correction.
	Bus.set_value("guid.rate.pitch", 3.9)
	ace.tick(0.02)
	assert_false(bool(Bus.get_value("prop.thruster.rcsa_1.cmd", false)))
	assert_false(bool(Bus.get_value("prop.thruster.rcsa_2.cmd", false)))


func test_roll_gyro_off_makes_sc4_reentry_roll_essentially_direct() -> void:
	# McDivitt: RE-ENT RATE CMD with roll-rate gyro OFF was essentially
	# Direct in roll and rate command in pitch/yaw. Neutral stick therefore
	# must not damp an already-established -6.5 deg/s roll.
	ace.set_rate_gyro_enabled("roll", false)
	Bus.set_value("guid.rate.roll", -6.5)
	Bus.set_value("ctl.hand_controller.roll", 0.0)
	ace.tick(0.02)
	assert_false(bool(Bus.get_value("prop.thruster.rcsa_4.cmd", false)))
	assert_false(bool(Bus.get_value("prop.thruster.rcsa_8.cmd", false)))
	# Full-left stick is a direct roll-thruster command rather than a fake
	# -6.5/15 proportional-rate command.
	Bus.set_value("ctl.hand_controller.roll", -1.0)
	ace.tick(0.02)
	assert_true(bool(Bus.get_value("prop.thruster.rcsa_4.cmd", false)) or bool(Bus.get_value("prop.thruster.rcsa_8.cmd", false)))


func test_roll_gyro_state_survives_checkpoint_snapshot() -> void:
	ace.set_rate_gyro_enabled("roll", false)
	var snap: Dictionary = ace.snapshot()
	assert_false(bool(snap["rate_gyro_enabled"]["roll"]))
	var restored = ACE.new()
	add_child_autofree(restored)
	restored.restore(snap)
	assert_false(restored.rate_gyro_enabled("roll"))
	assert_true(restored.rate_gyro_enabled("pitch"))
	assert_true(restored.rate_gyro_enabled("yaw"))


func test_te385_runtime_values_are_source_backed_but_isp_is_not() -> void:
	var f := FileAccess.open(RETRO_PATH, FileAccess.READ)
	var retro: Dictionary = JSON.parse_string(f.get_as_text())
	var sf := FileAccess.open(TE385_PATH, FileAccess.READ)
	var src: Dictionary = JSON.parse_string(sf.get_as_text())
	assert_eq(src["motor"], "Thiokol TE-385 / TE-M-385 Gemini retro rocket")
	assert_almost_eq(float(src["sources"][0]["values"]["nominal_thrust_lbf"]), 2500.0, 1e-9)
	assert_eq(src["sources"][1]["values"]["burn_duration_s_range"], [5.4, 5.7])
	for m in retro["motors"]:
		assert_almost_eq(float(m["thrust_n"]), Units.lbf_to_n(2500.0), 0.1)
		assert_between(float(m["burn_s"]), 5.4, 5.7)
		assert_eq(m["thrust_status"], "sourced_nominal")
		assert_eq(m["burn_status"], "sourced_representative")
	assert_true(str(retro["_isp_note"]).contains("[estimated]"))
