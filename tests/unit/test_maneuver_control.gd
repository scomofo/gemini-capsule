## Maneuver (translation) T-handle, headless: the crew command fires the
## right OAMS translation TCAs on top of the ACE's output and pushes the
## spacecraft the right way; the T-handle maps hand translation to on/off
## axis commands with hysteresis, springs back, yields the desktop keys
## while held, and obeys the time-acceleration lock.
extends GutTest

const ACE := preload("res://src/systems/ace.gd")
const MANEUVER := preload("res://src/systems/maneuver_control.gd")
const HANDLE := preload("res://scenes/controls/maneuver_controller.tscn")
const HCI := preload("res://src/interaction/hand_controller_input.gd")

var dyn: Dynamics
var ace
var maneuver


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.rate = 1.0
	dyn = Dynamics.new()
	add_child_autofree(dyn)
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(dyn)
	ace = ACE.new()
	add_child_autofree(ace)
	Bus.set_value("elec.load.ace.powered", true)
	# ACE registers its ticker first; the maneuver system must run after it.
	maneuver = MANEUVER.new()
	add_child_autofree(maneuver)


func after_each() -> void:
	SimClock.rate = 1.0


func _duty(id: String) -> float:
	return float(Bus.get_value("prop.thruster.%s.duty" % id, 0.0))


func test_each_direction_fires_its_translation_tcas() -> void:
	var cases := [
		["x", 1.0, ["oams_9", "oams_10"], "x+"],
		["x", -1.0, ["oams_11", "oams_12"], "x-"],
		["y", 1.0, ["oams_13"], "y+"],
		["y", -1.0, ["oams_14"], "y-"],
		["z", 1.0, ["oams_16"], "z+"],
		["z", -1.0, ["oams_15"], "z-"],
	]
	for c in cases:
		for axis in ["x", "y", "z"]:
			Bus.set_value("ctl.maneuver." + axis, 0.0)
		Bus.set_value("ctl.maneuver." + c[0], c[1])
		SimClock.advance(SimClock.FIXED_DT)
		for n in range(9, 17):
			var id := "oams_%d" % n
			var want: bool = (c[2] as Array).has(id)
			assert_eq(_duty(id), 1.0 if want else 0.0, "%s%s: %s" % [c[0], "+" if c[1] > 0 else "-", id])
		assert_eq(Bus.get_value("maneuver.firing"), c[3])


func test_translation_pushes_the_spacecraft_the_commanded_way() -> void:
	for c in [["x", 1.0, Vector3(1, 0, 0)], ["y", -1.0, Vector3(0, -1, 0)], ["z", -1.0, Vector3(0, 0, -1)]]:
		for axis in ["x", "y", "z"]:
			Bus.set_value("ctl.maneuver." + axis, 0.0)
		Bus.set_value("ctl.maneuver." + c[0], c[1])
		SimClock.advance(0.5)
		var f: Vector3 = dyn.last_force_body
		assert_gt(f.dot(c[2]), 0.8 * f.length(), "force on the body points %s (got %s)" % [c[2], f])
	for axis in ["x", "y", "z"]:
		Bus.set_value("ctl.maneuver." + axis, 0.0)
	SimClock.advance(0.5)
	assert_eq(Bus.get_value("maneuver.firing"), "")


func test_below_detent_nothing_fires() -> void:
	Bus.set_value("ctl.maneuver.x", 0.4)
	SimClock.advance(SimClock.FIXED_DT)
	assert_eq(_duty("oams_9"), 0.0)
	assert_eq(Bus.get_value("maneuver.firing"), "")


func test_time_acceleration_lock_fires_nothing() -> void:
	Bus.set_value("ctl.maneuver.x", 1.0)
	SimClock.rate = 1000.0
	maneuver.tick(SimClock.FIXED_DT)
	assert_eq(Bus.get_value("maneuver.firing"), "", "crew input is locked above 10x")


func test_ace_attitude_jets_are_kept() -> void:
	# The ACE's command on a non-translation jet survives a translation command.
	SimClock.remove_ticker(ace.tick)
	Bus.set_value("prop.thruster.oams_1.cmd", true)
	Bus.set_value("prop.thruster.oams_1.duty", 0.3)
	Bus.set_value("ctl.maneuver.x", 1.0)
	maneuver.tick(SimClock.FIXED_DT)
	assert_eq(_duty("oams_1"), 0.3)
	assert_eq(_duty("oams_9"), 1.0)


# --- the T-handle ---

func _handle() -> Node3D:
	var h: Node3D = HANDLE.instantiate()
	h.channel = "ctl.maneuver.x"
	h.transform = CabinDatum.new().maneuver_controller_mount
	add_child_autofree(h)
	h.set_process(false)
	return h


func _grip(h: Node3D, offset: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.IDENTITY, h.global_transform * (Vector3(0, h.GRIP_Y, 0) + offset))


func _cmd() -> Vector3:
	return Vector3(float(Bus.get_value("ctl.maneuver.x", 0.0)), float(Bus.get_value("ctl.maneuver.y", 0.0)),
		float(Bus.get_value("ctl.maneuver.z", 0.0)))


func test_handle_motion_maps_to_body_axes_with_hysteresis() -> void:
	var h := _handle()
	var g := Grabber.new()
	g.side = "left"
	add_child_autofree(g)
	g.global_transform = _grip(h)
	g.update(true)
	assert_eq(g.held, h)
	assert_true(Bus.get_value("player.maneuver_grabbed"))
	assert_eq(_cmd(), Vector3.ZERO)
	g.global_transform = _grip(h, Vector3(0, 0, -0.015))   # push forward (cabin -Z)
	g.update(true)
	assert_eq(_cmd(), Vector3(1, 0, 0), "forward is +x")
	g.global_transform = _grip(h, Vector3(0, 0, -0.010))   # inside the band: stays on
	g.update(true)
	assert_eq(_cmd().x, 1.0, "hysteresis holds the axis between 8 and 12 mm")
	g.global_transform = _grip(h, Vector3(0, 0, -0.005))
	g.update(true)
	assert_eq(_cmd().x, 0.0, "back inside 8 mm switches off")
	g.global_transform = _grip(h, Vector3(0.015, 0.015, 0))   # right and up
	g.update(true)
	assert_eq(_cmd(), Vector3(0, 1, -1), "right is +y, up (toward the hatches) is -z")
	g.update(false)
	assert_eq(_cmd(), Vector3.ZERO, "letting go stops every jet")
	assert_false(Bus.get_value("player.maneuver_grabbed"))


func test_only_the_left_hand_takes_the_handle() -> void:
	var h := _handle()
	var right := Grabber.new()
	right.side = "right"
	add_child_autofree(right)
	right.global_transform = _grip(h)
	assert_null(right.nearest(), "the right hand does not find the T-handle")
	right.update(true)
	assert_null(right.held, "and cannot grab it")
	assert_false(bool(Bus.get_value("player.maneuver_grabbed", false)))
	assert_false(h.grab_begin(right), "grab_begin refuses the right hand directly too")
	Bus.set_value("ctl.maneuver.x", 0.0)
	right.global_transform = _grip(h, Vector3(0, 0, -0.03))
	right.update(true)
	assert_eq(_cmd(), Vector3.ZERO, "a right hand pushing through it fires nothing")
	var left := Grabber.new()
	left.side = "left"
	add_child_autofree(left)
	left.global_transform = _grip(h)
	left.update(true)
	assert_eq(left.held, h, "the left hand takes it")


func test_handle_shows_keyboard_command_and_keys_yield_while_held() -> void:
	var h := _handle()
	Bus.set_value("ctl.maneuver.x", 1.0)
	h._process(0.0)
	assert_almost_eq(h.get_node("Handle").position, Vector3(0, 0, -h.travel), Vector3.ONE * 1e-6,
		"a forward command shows the handle pushed forward")
	var hci: Node = HCI.new()
	add_child_autofree(hci)
	hci.set_process(false)
	var g := Grabber.new()
	g.side = "left"
	add_child_autofree(g)
	g.global_transform = _grip(h, Vector3(0, -0.02, 0))
	g.update(true)
	g.global_transform = _grip(h, Vector3(0, -0.04, 0))   # push down
	g.update(true)
	assert_eq(_cmd(), Vector3(0, 0, 1))
	hci._process(0.0)
	assert_eq(_cmd(), Vector3(0, 0, 1), "desktop keys do not overwrite the held handle")
	g.update(false)
	hci._process(0.0)
	assert_eq(_cmd(), Vector3.ZERO, "keys resume after release")


func test_handle_refuses_grab_under_time_acceleration() -> void:
	var h := _handle()
	var g := Grabber.new()
	g.side = "left"
	add_child_autofree(g)
	SimClock.rate = 1000.0
	g.global_transform = _grip(h)
	g.update(true)
	assert_null(g.held)


func test_handle_is_within_the_command_pilots_reach() -> void:
	var d := CabinDatum.new()
	var grip: Vector3 = d.maneuver_controller_mount * Vector3(0, 0.10, 0)
	assert_lt(grip.distance_to(d.shoulder_cmd()), d.reach)


func test_handle_ownership_survives_a_bus_reset_while_held() -> void:
	var h := _handle()
	var hci: Node = HCI.new()
	add_child_autofree(hci)
	hci.set_process(false)
	var g := Grabber.new()
	g.side = "left"
	add_child_autofree(g)
	g.global_transform = _grip(h)
	g.update(true)
	g.global_transform = _grip(h, Vector3(0.02, 0, 0))
	Bus.reset_values_only()
	g.update(true)
	assert_true(Bus.get_value("player.maneuver_grabbed"))
	hci._process(0.0)
	assert_eq(_cmd(), Vector3(0, 1, 0), "the held handle keeps its command after the reset")
