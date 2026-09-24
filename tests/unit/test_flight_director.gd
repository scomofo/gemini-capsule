## Flight director needles (FlightDirector, FDAI needle_prefix): each wing's
## REF / MODE switches choose what its FDAI needles show.
extends GutTest

const FlightDirector := preload("res://src/systems/flight_director.gd")
const FDAI := preload("res://scenes/instruments/fdai.tscn")

var _fd: Node


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_fd = FlightDirector.new()
	add_child_autofree(_fd)


func _set_attitude_error(roll_deg: float, pitch_deg: float, yaw_deg: float) -> void:
	# Current attitude identity; the platform target is the error rotation.
	Bus.set_value("guid.att.lvlh", Quaternion.IDENTITY)
	Bus.set_value("guid.platform.target", Quaternion.from_euler(Vector3(
		deg_to_rad(roll_deg), deg_to_rad(pitch_deg), deg_to_rad(yaw_deg))))


func test_modes_select_rates_errors_or_the_roll_rate_mix() -> void:
	var rates := Vector3(2.0, -5.0, 20.0)
	var error := Vector3(1.0, 4.0, -6.0)
	assert_eq(FlightDirector.needles_for(FlightDirector.Mode.RATE, rates, error), Vector3(0.2, -0.5, 1.0),
		"RATE: body rates at 10 deg/s full scale, clamped")
	assert_eq(FlightDirector.needles_for(FlightDirector.Mode.ATT, rates, error), Vector3(0.1, 0.4, -0.6),
		"ATT: attitude error at 10 deg full scale")
	assert_eq(FlightDirector.needles_for(FlightDirector.Mode.MIX, rates, error), Vector3(0.2, 0.4, -0.6),
		"MIX: roll rate with pitch and yaw error")


func test_platform_reference_drives_the_attitude_needles_and_others_do_not() -> void:
	Bus.set_value("elec.load.att_ind.powered", true)
	_set_attitude_error(0.0, 5.0, 0.0)
	Bus.set_value("ctl.fdi.cmd.mode", FlightDirector.Mode.ATT)
	Bus.set_value("ctl.fdi.cmd.ref", FlightDirector.Ref.PLAT)
	Bus.set_value("ctl.fdi.plt.mode", FlightDirector.Mode.ATT)
	Bus.set_value("ctl.fdi.plt.ref", FlightDirector.Ref.RDR)
	_fd.tick(0.02)
	assert_almost_eq(float(Bus.get_value("guid.fdi.cmd.pitch")), 0.5, 1e-4, "PLAT: 5 deg pitch error")
	assert_eq(float(Bus.get_value("guid.fdi.plt.pitch")), 0.0, "RDR: S/C 4 carries no radar signal")


func test_needles_are_centred_without_att_ind_power() -> void:
	Bus.set_value("elec.load.att_ind.powered", false)
	Bus.set_value("guid.rate.pitch", 8.0)
	_fd.tick(0.02)
	assert_false(Bus.get_value("guid.fdi.cmd.valid"))
	assert_eq(float(Bus.get_value("guid.fdi.cmd.pitch")), 0.0)
	Bus.set_value("elec.load.att_ind.powered", true)
	_fd.tick(0.02)
	assert_almost_eq(float(Bus.get_value("guid.fdi.cmd.pitch")), 0.8, 1e-6, "RATE is the default mode")


func test_the_fdai_needles_follow_their_channels() -> void:
	var fdai: Node3D = FDAI.instantiate()
	fdai.needle_prefix = "guid.fdi.cmd"
	add_child_autofree(fdai)
	Bus.set_value("guid.fdi.cmd.pitch", 0.5)
	Bus.set_value("guid.fdi.cmd.yaw", -1.0)
	Bus.set_value("guid.fdi.cmd.roll", 0.25)
	assert_almost_eq(fdai.needle_offset("pitch").y, 0.015, 1e-6, "pitch bar moves up")
	assert_almost_eq(fdai.needle_offset("yaw").x, -0.030, 1e-6, "yaw bar moves sideways")
	assert_almost_eq(fdai.needle_offset("roll").x, 0.0075, 1e-6, "roll index moves sideways")
