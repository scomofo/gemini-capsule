## Cabin presentation (ROADMAP M5A): instrument backlighting from the
## instrument bus, window glow from the plasma proxy, and thruster-firing
## flicker seen through the windows. Presentation only.
##
## Reads:  elec.load.instr.powered, elec.cabin_lights.on, aero.plasma,
##         prop.thruster.*.on
## Writes: present.backlight, present.plasma
extends Node3D

@export var cabin_path: NodePath
@export var plasma_colour: Color = Color(1.0, 0.45, 0.15)

var _cabin: Node3D
var _windows: Array = []
var _labels: Array = []
var _plasma_light: OmniLight3D
var _panel_lights: Array[SpotLight3D] = []
var _thrusters_on: int = 0


func _ready() -> void:
	_cabin = get_node_or_null(cabin_path)
	_plasma_light = OmniLight3D.new()
	_plasma_light.name = "PlasmaGlow"
	_plasma_light.light_color = plasma_colour
	_plasma_light.light_energy = 0.0
	_plasma_light.omni_range = 3.0
	_plasma_light.position = Vector3(0, 1.0, -0.4)
	add_child(_plasma_light)
	# Panel floods: two warm spots above the instrument panels, on with the
	# instrument-lighting load. Cheap (no shadows) and the reason the
	# panels read at all with the cabin lights off.
	for side in [-0.35, 0.35]:
		var l := SpotLight3D.new()
		l.name = "PanelFlood" if side < 0.0 else "PanelFloodR"
		l.light_color = Color(1.0, 0.9, 0.75)
		l.light_energy = 0.0
		l.spot_range = 1.5
		l.spot_angle = 55.0
		l.shadow_enabled = false
		l.position = Vector3(side, 0.55, -0.15)
		l.look_at_from_position(l.position, Vector3(side, 0.1, -0.6), Vector3.UP)
		add_child(l)
		_panel_lights.append(l)
	call_deferred("_collect")
	Bus.subscribe("aero.plasma", _on_plasma)
	Bus.subscribe("elec.load.instr.powered", _on_backlight)
	Bus.value_changed.connect(_on_bus)


func _collect() -> void:
	if _cabin == null:
		return
	_windows = get_tree().get_nodes_in_group("window")
	_labels.clear()
	for n in _cabin.find_children("*Label", "Label3D", true, false):
		_labels.append(n)
	_on_backlight(Bus.get_value("elec.load.instr.powered", false))


func _on_backlight(v: Variant) -> void:
	var on := bool(v)
	for l in _labels:
		if l.get_meta("lettering_role", "") == "panel_caption":
			# Printed fascia ink is lit by the scene/floods, not recoloured by
			# the instrument bus. Whitening it destroys contrast on pale metal.
			(l as Label3D).modulate = l.get_meta("base_ink")
		else:
			(l as Label3D).modulate = CabinMaterials.lettering_colour() if on else Color(0.35, 0.35, 0.35)
	for pl in _panel_lights:
		pl.light_energy = 0.9 if on else 0.0
	Bus.set_value("present.backlight", on)


func _on_plasma(v: Variant) -> void:
	var p := clampf(float(v), 0.0, 3.0)
	_plasma_light.light_energy = p * 1.5
	for w in _windows:
		var mat := (w as MeshInstance3D).material_override as StandardMaterial3D
		if mat:
			mat.albedo_color = Color(0.5, 0.7, 1.0, 0.25).lerp(Color(plasma_colour, 0.7), clampf(p, 0.0, 1.0))
			mat.emission_enabled = p > 0.05
			mat.emission = plasma_colour
			mat.emission_energy_multiplier = p * 2.0
	Bus.set_value("present.plasma", p)


func _on_bus(channel: String, value: Variant) -> void:
	if channel.begins_with("prop.thruster.") and channel.ends_with(".on"):
		_thrusters_on = 0
		for id in Bus.channels():
			if id.begins_with("prop.thruster.") and id.ends_with(".on") and bool(Bus.get_value(id, false)):
				_thrusters_on += 1
		Bus.set_value("present.thruster_flicker", _thrusters_on > 0)
