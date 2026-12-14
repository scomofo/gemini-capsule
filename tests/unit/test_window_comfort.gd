## The moving exterior can fade while the cockpit and tracking stay intact.
extends GutTest

const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")
const COMFORT := preload("res://src/presentation/comfort.gd")

var _camera: Camera3D
var _comfort: COMFORT
var _left: ShaderMaterial
var _right: ShaderMaterial


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	var cabin: Node3D = add_child_autofree(CABIN.instantiate())
	_left = cabin.get_node("HatchL/Plate/Window").material_override
	_right = cabin.get_node("HatchR/Plate/Window").material_override
	_camera = add_child_autofree(Camera3D.new())
	_camera.position = Vector3(0.3, 0.6, 0.4)
	_camera.rotation = Vector3(0.2, -0.4, 0.1)
	_comfort = COMFORT.new()
	_comfort.cabin = cabin
	_camera.add_child(_comfort)
	_comfort.set_process(false)
	# Let the installed cabin finish its deferred mesh cleanup.
	await get_tree().process_frame


func _assert_amount(expected: float) -> void:
	assert_almost_eq(_left.get_shader_parameter("comfort_amount"), expected, 1e-6)
	assert_almost_eq(_right.get_shader_parameter("comfort_amount"), expected, 1e-6)
	assert_almost_eq(Bus.get_value("present.comfort.vignette"), expected, 1e-6)


func test_only_this_cabins_windows_fade_and_retain_their_plasma_state() -> void:
	var other: MeshInstance3D = add_child_autofree(MeshInstance3D.new())
	var other_glass := _left.duplicate() as ShaderMaterial
	other.material_override = other_glass
	other.add_to_group("window")
	_left.set_shader_parameter("plasma_amount", 1.5)
	_right.set_shader_parameter("plasma_amount", 0.25)
	assert_false(_comfort.has_node("Vignette"), "no head-locked overlay across instruments")
	for sample in [[0.0, 0.0], [5.0, 0.0], [12.5, 0.5], [20.0, 1.0]]:
		Bus.set_value("guid.rate.pitch", sample[0])
		_comfort.update_from_bus()
		_assert_amount(sample[1])
	assert_almost_eq(other_glass.get_shader_parameter("comfort_amount"), 0.0, 1e-6)
	assert_almost_eq(_left.get_shader_parameter("plasma_amount"), 1.5, 1e-6)
	assert_almost_eq(_right.get_shader_parameter("plasma_amount"), 0.25, 1e-6)
	Bus.set_value("guid.rate.pitch", 0.0)
	Bus.set_value("aero.q_dyn_pa", 15000.0)
	_comfort.update_from_bus()
	_assert_amount(0.5)


func test_easing_depends_on_elapsed_time_and_switches_clear_both_windows_immediately() -> void:
	Bus.set_value("guid.rate.yaw", 20.0)
	_comfort.update_from_bus(0.1)
	var after_tenth := _comfort.vignette
	assert_gt(after_tenth, 0.0)
	assert_lt(after_tenth, 1.0)
	_assert_amount(after_tenth)
	_comfort.authentic = true
	_comfort.update_from_bus(0.01)
	_assert_amount(0.0)
	_comfort.authentic = false
	for i in 10:
		_comfort.update_from_bus(0.01)
	_assert_amount(after_tenth)
	Bus.set_value("guid.rate.yaw", 0.0)
	_comfort.update_from_bus(0.01)
	assert_gt(_comfort.vignette, 0.0)
	assert_lt(_comfort.vignette, after_tenth)
	_comfort.vignette_enabled = false
	_comfort.update_from_bus(0.01)
	_assert_amount(0.0)


func test_ring_stays_normal_to_nadir_without_changing_the_tracked_pose() -> void:
	var ring := _comfort.get_node("HorizonRing") as MeshInstance3D
	var size := ring.mesh.get_aabb().size
	assert_lt(size.y, minf(size.x, size.z), "TorusMesh lies in its local XZ plane")
	assert_false(ring.visible)
	_comfort.horizon_aid = true
	for q: Quaternion in [Quaternion.IDENTITY, Quaternion(Vector3.RIGHT, PI / 2.0),
			Quaternion.from_euler(Vector3(-0.3, 0.7, 1.2))]:
		Bus.set_value("guid.att.lvlh", q)
		_camera.rotate_z(0.3)
		var pose := _camera.global_transform
		_comfort.update_from_bus()
		var nadir := Frames.body_to_godot(q.inverse() * Vector3.BACK)
		assert_true(ring.visible)
		assert_gt(absf(ring.global_basis.y.normalized().dot(nadir)), 0.999)
		assert_eq(ring.global_position, pose.origin)
		assert_eq(_camera.global_transform, pose)
	_comfort.authentic = true
	_comfort.update_from_bus()
	assert_false(ring.visible)
