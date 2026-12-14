## A single pair of controls occupies the same datum mounts in the passive
## cabin preview and in flight. Mesh detail must not alter interaction.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const MAIN := preload("res://scenes/main.tscn")


func before_each() -> void:
	Bus.reset()
	SimClock.reset()


func test_preview_shows_one_centre_stick_and_one_left_hand_bar() -> void:
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	var grip := cabin.get_node("CommandPilotSeat/AttitudeHandle/Grip") as MeshInstance3D
	var bar := cabin.get_node("ManeuverHandle/Bar") as MeshInstance3D
	assert_false(cabin.has_node("PilotSeat/AttitudeHandle"))
	assert_true(grip.mesh is ArrayMesh)
	assert_false(bar.mesh is BoxMesh)
	assert_true(grip.global_position.is_equal_approx(cabin.datum.hand_controller_mount * Vector3(0, 0, 0.13)))
	assert_true(bar.global_position.is_equal_approx(cabin.datum.maneuver_controller_mount * Vector3(0, 0.10, 0)))
	await get_tree().process_frame


func test_live_controls_replace_the_preview_and_retain_touch_extents() -> void:
	var main: Node = add_child_autofree(MAIN.instantiate())
	var cabin := main.get_node("CabinBlockout")
	assert_false(cabin.has_node("CommandPilotSeat/AttitudeHandle"))
	assert_false(cabin.has_node("PilotSeat/AttitudeHandle"))
	assert_false(cabin.has_node("ManeuverHandle/Bar"))
	assert_true(cabin.has_node("ManeuverHandle/Sheet"))
	for pair in [["AttHandController", "Stick/Grip"], ["ManeuverController", "Handle/Bar"]]:
		var control := cabin.get_node(pair[0]) as Node3D
		var grip := control.get_node(pair[1]) as MeshInstance3D
		var touch := control.get_node("Touch") as Area3D
		assert_true(grip.global_position.is_equal_approx(control.grab_point()))
		assert_true(touch.global_position.is_equal_approx(control.grab_point()))
		assert_eq(touch.get_child(0).shape.size, Vector3(0.03, 0.05, 0.05))
		assert_eq(control.grab_radius, 0.07)
	await get_tree().process_frame
