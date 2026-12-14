## Cabin presentation (ROADMAP M5A): instrument backlighting from the
## instrument bus, window glow from the plasma proxy, and a thruster firing
## signal for consumers with an established sightline. Presentation only.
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
var _plasma_lights: Array[SpotLight3D] = []
var _probe: ReflectionProbe
var _panel_lights: Array[SpotLight3D] = []
var _thrusters_on: int = 0
var _sun: DirectionalLight3D
var _probe_state := -1
var _hot := false


func _ready() -> void:
	_cabin = get_node_or_null(cabin_path)
	# Small, localised floods below and the bus-driven centre lamp in Main
	# supply task lighting. Leave the rest of the cabin to ambient bounce.
	_sun = get_node_or_null("../../World/Sun") as DirectionalLight3D
	reset_reflections()
	# Panel floods: two warm spots above the instrument panels, on with the
	# instrument-lighting load. Cheap (no shadows) and the reason the
	# panels read at all with the cabin lights off.
	for side in [-0.35, 0.35]:
		var l := SpotLight3D.new()
		l.name = "PanelFlood" if side < 0.0 else "PanelFloodR"
		l.light_color = Color(1.0, 0.9, 0.75)
		l.light_energy = 0.0
		l.spot_range = 1.5
		l.spot_angle = 46.0
		l.shadow_enabled = false
		l.position = Vector3(side, 0.55, -0.15)
		l.look_at_from_position(l.position, Vector3(side, 0.1, -0.6), Vector3.UP)
		add_child(l)
		_panel_lights.append(l)
	call_deferred("_collect")
	call_deferred("_batch_fittings")
	Bus.subscribe("aero.plasma", _on_plasma)
	Bus.subscribe("elec.load.instr.powered", _on_backlight)
	Bus.value_changed.connect(_on_bus)


## A checkpoint can jump between unrelated lighting conditions while a
## cubemap is partway through its six faces. Discard the previous flight's
## reflections immediately. Ordinary lighting changes can refresh in place.
func reset_reflections() -> void:
	if _probe != null:
		remove_child(_probe)
		_probe.queue_free()
	_probe_state = -1
	# Interior probe so bezels and instrument glass pick up the cabin
	# rather than the sky. Metals in this cabin are reflection-driven.
	_probe = ReflectionProbe.new()
	_probe.name = "CabinProbe"
	_probe.size = Vector3(2.2, 2.0, 2.6)
	_probe.position = Vector3(0.0, 0.25, -0.15)
	_probe.box_projection = true
	_probe.interior = true
	_probe.enable_shadows = false
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(_probe)


func _collect() -> void:
	if _cabin == null:
		return
	_windows.clear()
	for node in get_tree().get_nodes_in_group(&"window"):
		if node is MeshInstance3D and _cabin.is_ancestor_of(node):
			_windows.append(node)
	# One inward cone per aperture. The faces of the hatches lie in XZ
	# and cabin-down is local -Y. Cone width and intensity are estimates.
	while _plasma_lights.size() < _windows.size():
		var light := SpotLight3D.new()
		light.name = "PlasmaGlow%d" % _plasma_lights.size()
		light.light_color = plasma_colour
		light.light_energy = 0.0
		light.spot_range = 1.8
		light.spot_angle = 72.0
		light.shadow_enabled = false
		add_child(light)
		_plasma_lights.append(light)
	_on_plasma(Bus.get_value("aero.plasma", 0.0))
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
			(l as Label3D).modulate = CabinMaterials.lettering_colour() if on else Color(0.55, 0.54, 0.50)
	for pl in _panel_lights:
		pl.light_energy = 0.38 if on else 0.0
	Bus.set_value("present.backlight", on)


func _on_plasma(v: Variant) -> void:
	var p := clampf(float(v), 0.0, 3.0)
	_hot = p > 0.0
	for i in _plasma_lights.size():
		var lit := _hot and i < _windows.size()
		_plasma_lights[i].visible = lit
		_plasma_lights[i].light_energy = 0.06 * p * p if lit else 0.0
	for w in _windows:
		var mat: Material = (w as MeshInstance3D).material_override
		if mat is ShaderMaterial:
			var sm := mat as ShaderMaterial
			sm.set_shader_parameter("plasma_amount", p)
			sm.set_shader_parameter("plasma_colour", Vector3(plasma_colour.r, plasma_colour.g, plasma_colour.b))
		elif mat is StandardMaterial3D:
			var stm := mat as StandardMaterial3D
			stm.albedo_color = Color(0.5, 0.7, 1.0, 0.25).lerp(Color(plasma_colour, 0.7), p / 3.0)
			stm.emission_enabled = p > 0.05
			stm.emission = plasma_colour
			stm.emission_energy_multiplier = p * 2.0
	Bus.set_value("present.plasma", p)


func _process(_delta: float) -> void:
	if _hot:
		# Mission time also freezes on pause and seeks with the flight.
		var phase := fposmod(SimClock.get_seconds * 0.75, TAU)
		for i in _windows.size():
			var w: MeshInstance3D = _windows[i]
			_plasma_lights[i].global_transform = w.global_transform * Transform3D(
				Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, -0.025, 0))
			var mat := w.material_override as ShaderMaterial
			if mat:
				mat.set_shader_parameter(&"flow_phase", phase)
	# Invalidate the interior cubemap once per lighting transition, never for
	# every physics tick or every change to the continuously moving Sun.
	var state := int(Bus.get_value("ctl.elec.cabin_lights", 1))
	if not Bus.get_value("elec.cabin_lights.on", false):
		state = 1
	if Bus.get_value("present.backlight", false):
		state |= 4
	if _sun != null and _sun.light_energy > 0.0:
		state |= 8
	if not _plasma_lights.is_empty() and _plasma_lights[0].light_energy > 0.1:
		state |= 16
	if state != _probe_state:
		_probe_state = state
		_probe.update_mode = ReflectionProbe.UPDATE_ONCE


func _on_bus(channel: String, value: Variant) -> void:
	if channel.begins_with("prop.thruster.") and channel.ends_with(".on"):
		_thrusters_on = 0
		for id in Bus.channels():
			if id.begins_with("prop.thruster.") and id.ends_with(".on") and bool(Bus.get_value(id, false)):
				_thrusters_on += 1
		Bus.set_value("present.thruster_flicker", _thrusters_on > 0)


## Controls keep their grab points, levers, collision and electrical state.
## Only identical, fixed child meshes on the same panel share a draw.
func _batch_fittings() -> void:
	if not is_instance_valid(_cabin):
		return
	var groups := {}
	for control in _cabin.find_children("*", "ControlBase", true, false):
		for fitting in ["Flange", "Bushing", "Field"]:
			var part := control.get_node_or_null(fitting) as MeshInstance3D
			if part == null or part.mesh == null or not part.visible or part.get_child_count() > 0:
				continue
			var key := [control.get_parent(), part.mesh, part.material_override]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(part)
	for key in groups:
		var parts: Array = groups[key]
		if parts.size() < 3:
			continue
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = key[1]
		instances.instance_count = parts.size()
		for i in parts.size():
			var part: MeshInstance3D = parts[i]
			instances.set_instance_transform(i, _panel_local(part))
			part.hide()
		var batch := MultiMeshInstance3D.new()
		batch.name = str(parts[0].name) + "Instances"
		batch.multimesh = instances
		batch.material_override = key[2]
		key[0].add_child(batch, true)


static func _panel_local(part: MeshInstance3D) -> Transform3D:
	return (part.get_parent() as Node3D).transform * part.transform
