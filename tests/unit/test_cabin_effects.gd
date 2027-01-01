## Read-only cabin effects, paused GET and checkpoint handling.
extends GutTest

const PRESENT := preload("res://src/presentation/cabin_presentation.gd")
const RECOVERY := preload("res://src/presentation/recovery_visuals.gd")
const GAUGE := preload("res://scenes/instruments/gauge_round.tscn")


class SkyState extends Node3D:
	var solar_visibility := 1.0
	var earth_centre_cabin := Vector3.DOWN * 6600.0


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	SimClock.manual = true


func test_window_incidence_shadow_heating_and_effect_level() -> void:
	var flight: Node3D = add_child_autofree(Node3D.new())
	var world := SkyState.new()
	world.name = "World"
	flight.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	world.add_child(sun)
	sun.basis = Basis.looking_at(Vector3.DOWN, Vector3.FORWARD)
	var cabin := Node3D.new()
	flight.add_child(cabin)
	var pane := MeshInstance3D.new()
	pane.material_override = CabinMaterials.get_material("glass").duplicate()
	cabin.add_child(pane)
	pane.add_to_group("window")
	var meter := GAUGE.instantiate()
	cabin.add_child(meter)
	var stage := Node.new()
	flight.add_child(stage)
	var recovery := RECOVERY.new()
	recovery.name = "RecoveryVisuals"
	stage.add_child(recovery)
	var pres := PRESENT.new()
	pres.cabin_path = cabin.get_path()
	stage.add_child(pres)
	await get_tree().process_frame
	pres._process(0.0)
	var glass: ShaderMaterial = pane.material_override
	var light: SpotLight3D = pres._plasma_lights[0]
	assert_gt(light.light_energy, 0.0)
	assert_gt(light.light_color.r, light.light_color.b)
	assert_eq(glass.get_shader_parameter("condensation"), 0.0)
	assert_gt(meter._response_s, 0.0)
	# Looking toward sunlit Earth through the opposite hatch direction.
	pane.rotation.x = PI
	pres._process(0.0)
	assert_gt(light.light_energy, 0.0)
	assert_gt(light.light_color.b, light.light_color.r)
	# In shadow the spill goes away and the colder outer rim mists.
	world.solar_visibility = 0.0
	world.earth_centre_cabin = Vector3.UP * 6600.0
	pres._process(0.0)
	assert_false(light.visible)
	assert_gt(glass.get_shader_parameter("condensation"), 0.0)
	Bus.set_value("aero.plasma", 2.0)
	assert_gt(light.light_energy, 0.0)
	assert_eq(glass.get_shader_parameter("condensation"), 0.0)
	pres.visual_level = -3.0
	assert_false(light.visible)
	assert_eq(glass.get_shader_parameter("visual_level"), 0.0)
	assert_eq(glass.get_shader_parameter("plasma_amount"), 2.0)
	assert_eq(Bus.get_value("aero.plasma"), 2.0)
	assert_eq(recovery.visual_level, 0.0)
	assert_eq(meter._response_s, 0.0)
	pres.visual_level = 4.0
	assert_eq(recovery.visual_level, 1.0)
	assert_eq(glass.get_shader_parameter("visual_level"), 1.0)
	assert_true(light.visible)


func test_gauge_response_uses_mission_time_and_stops_at_power_loss() -> void:
	var meter := GAUGE.instantiate()
	meter.channel = "test.signal"
	meter.power_channel = "test.voltage"
	add_child_autofree(meter)
	meter.set_needle_response(0.12)
	var needle: Node3D = meter.get_node("Needle")
	Bus.set_value("test.signal", 100.0)
	assert_eq(meter.value, 100.0)
	assert_almost_eq(rad_to_deg(needle.rotation.z), 135.0, 0.001)
	SimClock.get_seconds += 0.12
	meter._process(0.0)
	var expected := 135.0 - 270.0 * (1.0 - exp(-1.0))
	assert_almost_eq(rad_to_deg(needle.rotation.z), expected, 0.001)
	meter._process(4.0)
	assert_almost_eq(rad_to_deg(needle.rotation.z), expected, 0.001)
	Bus.set_value("test.voltage", 0.0)
	assert_almost_eq(rad_to_deg(needle.rotation.z), 135.0, 0.001)
	Bus.set_value("test.voltage", 28.0)
	# A same-GET checkpoint restore refreshes the pointer immediately.
	meter.set_needle_response(0.12)
	assert_almost_eq(rad_to_deg(needle.rotation.z), -135.0, 0.001)
	assert_eq(Bus.get_value("test.signal"), 100.0)


func test_main_chute_settles_without_moving_the_attachment_or_cabin() -> void:
	var recovery: RECOVERY = add_child_autofree(RECOVERY.new())
	Bus.set_value("mission.event_get.main", 10.0)
	Bus.set_value("recovery.main_stage", "open")
	Bus.set_value("mission.event_get.landing_att", 30.0)
	Bus.set_value("recovery.hang_deg", 35.0)
	SimClock.get_seconds = 33.0
	recovery.update_from_bus()
	var swung := recovery._canopy.transform
	var bridle := recovery._aft.transform
	assert_gt(absf(recovery._settling_angle()), deg_to_rad(0.5))
	SimClock.get_seconds = 100.0
	recovery.update_from_bus()
	assert_lt(absf(recovery._settling_angle()), deg_to_rad(0.02))
	assert_ne(recovery._canopy.transform, swung)
	assert_eq(recovery._aft.transform, bridle)
	SimClock.get_seconds = 33.0
	recovery.update_from_bus()
	assert_eq(recovery._canopy.transform, swung)
	assert_eq(Bus.get_value("recovery.hang_deg"), 35.0)
	recovery.visual_level = 0.0
	assert_eq(recovery._settling_angle(), 0.0)
