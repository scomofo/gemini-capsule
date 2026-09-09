## Simple visual lamp subscribed to the demo electrical power channel.
extends MeshInstance3D
class_name DemoLamp

@export var power_channel := "demo.lamp.powered"
@export var off_color := Color(0.16, 0.09, 0.02, 1.0)
@export var on_color := Color(1.0, 0.58, 0.08, 1.0)


func _ready() -> void:
	Bus.subscribe(power_channel, _on_power_changed)
	_on_power_changed(Bus.get_value(power_channel, false))


func _exit_tree() -> void:
	Bus.unsubscribe(power_channel, _on_power_changed)


func _on_power_changed(value: Variant) -> void:
	var powered := bool(value)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = on_color if powered else off_color
	if powered:
		mat.emission_enabled = true
		mat.emission = on_color
		mat.emission_energy_multiplier = 3.0
	material_override = mat
