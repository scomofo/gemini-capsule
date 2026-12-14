## Exercise the visual assembly against Recovery's accepted event times.
extends GutTest

const VISUALS := preload("res://src/presentation/recovery_visuals.gd")
const RECOVERY := preload("res://src/systems/recovery.gd")

var _view: VISUALS
var _recovery: RECOVERY


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_recovery = add_child_autofree(RECOVERY.new())
	_view = add_child_autofree(VISUALS.new())
	Bus.set_value("mission.event_get.main", 100.0)
	Bus.set_value("mission.event_get.landing_att", 115.0)
	Bus.set_value("mission.event_get.para_jett", 200.0)


func _at(t: float) -> void:
	SimClock.get_seconds = t
	_recovery.tick(0.0)
	_view.update_from_bus()


func test_canopy_follows_reefing_release_and_paused_rewind() -> void:
	_at(99.0)
	assert_false(_view.visible)
	_at(102.0)
	assert_true(_view.visible)
	var canopy := _view.get_node("MainCanopy") as MeshInstance3D
	assert_eq((canopy.mesh as ArrayMesh).blend_shape_mode, Mesh.BLEND_SHAPE_MODE_NORMALIZED,
			"the opened canopy profile is an absolute target, not an offset from the reefed skirt")
	assert_between(canopy.scale.x, 0.0, 1.0)
	_at(109.0)
	assert_almost_eq(canopy.scale.x, 1.0, 1e-6)
	assert_almost_eq(canopy.get_blend_shape_value(0), 0.0, 1e-6)
	_at(112.0)
	var partial := canopy.transform
	assert_almost_eq(canopy.get_blend_shape_value(0), 0.5, 1e-6)
	_at(114.0)
	assert_almost_eq(canopy.get_blend_shape_value(0), 1.0, 1e-6)
	assert_false(_view.get_node("AftBridle").visible)
	_at(116.0)
	assert_true(_view.get_node("AftBridle").visible)
	_at(200.0)
	assert_false(_view.visible)
	SimClock.paused = true
	_at(112.0)
	assert_true(_view.visible)
	assert_false(_view.get_node("AftBridle").visible)
	assert_eq(canopy.transform, partial)
	assert_almost_eq(canopy.get_blend_shape_value(0), 0.5, 1e-6)
	Bus.reset_values_only()
	_view.update_from_bus()
	assert_false(_view.visible, "a subsequent orbit load clears the exterior")


func test_two_point_geometry_is_outside_and_in_both_hatch_sightlines() -> void:
	_at(116.0)
	var canopy := _view.get_node("MainCanopy") as MeshInstance3D
	var riser := _view.get_node("IntegralRiser") as MeshInstance3D
	var forward := _view.get_node("ForwardBridle") as MeshInstance3D
	var aft := _view.get_node("AftBridle") as MeshInstance3D
	assert_almost_eq(forward.basis.y.length(), 85.0 * 0.0254, 1e-5)
	assert_almost_eq(aft.basis.y.length(), 106.0 * 0.0254, 1e-5)
	assert_almost_eq(riser.basis.y.length(), 3.25 * 0.3048, 1e-5)
	var joint := riser.position - riser.basis.y * 0.5
	for strap in [forward, aft]:
		assert_true((strap.position + strap.basis.y * 0.5).is_equal_approx(joint))
	assert_true((riser.position + riser.basis.y * 0.5).is_equal_approx(canopy.position))
	assert_gt(canopy.position.y, 2.0)
	var cabin: Node3D = add_child_autofree(load("res://scenes/cabin/cabin_blockout.tscn").instantiate())
	for side in ["L", "R"]:
		var eye: Vector3 = cabin.datum.eye_point_cmd
		if side == "R":
			eye.x = -eye.x
		var pane := cabin.get_node("Hatch" + side + "/Plate/Window") as Node3D
		var direction := (pane.global_position - eye).normalized()
		var axis := canopy.basis.y
		var skirt_h := sqrt(VISUALS.LINE_LENGTH ** 2 - VISUALS.OPEN_RADIUS ** 2)
		var skirt := canopy.position + axis * skirt_h
		var t := (skirt - eye).dot(axis) / direction.dot(axis)
		assert_gt(t, 0.0)
		assert_lt((eye + t * direction).distance_to(skirt), VISUALS.OPEN_RADIUS)
