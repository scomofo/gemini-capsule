## Minimal M1 electrical slice: switch state -> bus voltage -> lamp power.
## This is intentionally tiny; the full breaker/bus model belongs to M3.
extends Node
class_name DemoElectrical

@export var switch_channel := "demo.switch.on"
@export var bus_voltage_channel := "demo.bus.voltage_v"
@export var lamp_power_channel := "demo.lamp.powered"
@export var nominal_voltage_v := 24.0


func _ready() -> void:
	Bus.subscribe(switch_channel, _on_switch_changed)
	_on_switch_changed(Bus.get_value(switch_channel, false))


func _exit_tree() -> void:
	Bus.unsubscribe(switch_channel, _on_switch_changed)


func _on_switch_changed(value: Variant) -> void:
	var enabled := bool(value)
	Bus.set_value(bus_voltage_channel, nominal_voltage_v if enabled else 0.0)
	Bus.set_value(lamp_power_channel, enabled)
