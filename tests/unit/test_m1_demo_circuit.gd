extends GutTest

const ToggleSwitchScript := preload("res://src/controls/toggle_switch.gd")
const DemoElectricalScript := preload("res://src/systems/demo_electrical.gd")


func before_each() -> void:
	Bus.reset()


func after_each() -> void:
	Bus.reset()


func test_toggle_publishes_boolean_state() -> void:
	var toggle := ToggleSwitchScript.new()
	add_child_autofree(toggle)
	await get_tree().process_frame
	assert_eq(Bus.get_value("demo.switch.on"), false)

	toggle.interact()
	assert_eq(toggle.is_on, true)
	assert_eq(Bus.get_value("demo.switch.on"), true)

	toggle.interact()
	assert_eq(toggle.is_on, false)
	assert_eq(Bus.get_value("demo.switch.on"), false)


func test_electrical_slice_derives_voltage_and_lamp_power() -> void:
	var electrical := DemoElectricalScript.new()
	add_child_autofree(electrical)
	await get_tree().process_frame

	assert_eq(Bus.get_value("demo.bus.voltage_v"), 0.0)
	assert_eq(Bus.get_value("demo.lamp.powered"), false)

	Bus.set_value("demo.switch.on", true)
	assert_eq(Bus.get_value("demo.bus.voltage_v"), 24.0)
	assert_eq(Bus.get_value("demo.lamp.powered"), true)

	Bus.set_value("demo.switch.on", false)
	assert_eq(Bus.get_value("demo.bus.voltage_v"), 0.0)
	assert_eq(Bus.get_value("demo.lamp.powered"), false)


func test_demo_scene_contains_interactable_toggle_and_lamp() -> void:
	var packed := load("res://scenes/cabin/m1_demo_circuit.tscn") as PackedScene
	assert_not_null(packed)
	var demo := packed.instantiate()
	add_child_autofree(demo)
	await get_tree().process_frame

	var toggle := demo.get_node("Toggle")
	var lamp := demo.get_node("Lamp")
	assert_true(toggle.has_method("interact"))
	assert_eq(toggle.bus_channel, "demo.switch.on")
	assert_eq(lamp.power_channel, "demo.lamp.powered")
