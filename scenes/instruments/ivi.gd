## IVI face (SEDR 300 Vol. I Fig. 3-5 sheet 3): three three-digit counters,
## FWD/AFT, L/R and DN/UP, 38.8 mm apart, each with its direction lamps: FWD
## above and AFT below the left counter, L and R above the middle one, UP
## above and DN below the right one. A lamp lights for the direction still
## to thrust. Reads guid.ivi.{fwd,right,down}_fps and guid.ivi.powered.
## The rockers are separate controls.
extends Node3D

## Set by CockpitLayout; the face reads all three guid.ivi counters.
@export var channel: String = "guid.ivi.fwd_fps"

const PITCH := 0.0388
const LAMP_ON := Color(1.0, 0.75, 0.25)
const LAMP_OFF := Color(0.12, 0.1, 0.08)
## counter -> [axis, lamp for +, lamp offset for +, lamp for -, lamp offset for -]
const LAYOUT := [
	["fwd", "FWD", Vector2(0.0, 0.0147), "AFT", Vector2(0.0, -0.0163)],
	["right", "R", Vector2(0.008, 0.0147), "L", Vector2(-0.008, 0.0147)],
	["down", "DN", Vector2(0.0, -0.0163), "UP", Vector2(0.0, 0.0147)],
]

var _digits := {}
var _lamps := {}
var _powered := false
var _values := {"fwd": 0.0, "right": 0.0, "down": 0.0}


func _ready() -> void:
	var case_mesh := BoxMesh.new()
	case_mesh.size = Vector3(PITCH * 3.0, 0.050, 0.006)
	_add(case_mesh, Vector3(0, 0, 0.003), Color(0.04, 0.04, 0.045))
	for i in 3:
		var spec: Array = LAYOUT[i]
		var x := (i - 1) * PITCH
		var window := BoxMesh.new()
		window.size = Vector3(0.022, 0.009, 0.002)
		_add(window, Vector3(x, 0, 0.0065), Color(0.01, 0.01, 0.01))
		var digits := Label3D.new()
		digits.name = "Counter" + String(spec[0]).capitalize()
		digits.pixel_size = 0.00012
		digits.font_size = 64
		digits.outline_size = 0
		digits.position = Vector3(x, 0, 0.0078)
		add_child(digits)
		_digits[spec[0]] = digits
		for j in [1, 3]:
			var lamp_mesh := CylinderMesh.new()
			lamp_mesh.top_radius = 0.0035
			lamp_mesh.bottom_radius = 0.0035
			lamp_mesh.height = 0.004
			var at: Vector2 = spec[j + 1]
			var lamp := _add(lamp_mesh, Vector3(x + at.x, at.y, 0.008), LAMP_OFF, Basis(Vector3.RIGHT, PI / 2.0))
			lamp.name = "Lamp" + String(spec[j])
			_lamps[spec[j]] = lamp
	Bus.subscribe("guid.ivi.powered", _on_power)
	for axis in _values:
		Bus.subscribe("guid.ivi.%s_fps" % axis, _on_value.bind(axis))
	_refresh()


func _on_power(v: Variant) -> void:
	_powered = bool(v)
	_refresh()


func _on_value(v: Variant, axis: String) -> void:
	_values[axis] = float(v) if v != null else 0.0
	_refresh()


func _refresh() -> void:
	for spec in LAYOUT:
		var axis: String = spec[0]
		var v: float = _values[axis]
		var digits: Label3D = _digits.get(axis)
		if digits == null:
			return
		digits.text = "%03d" % int(roundf(absf(v))) if _powered else ""
		_set_lamp(spec[1], _powered and roundf(v) >= 1.0)
		_set_lamp(spec[3], _powered and roundf(v) <= -1.0)


func _set_lamp(name: String, on: bool) -> void:
	var lamp: MeshInstance3D = _lamps[name]
	(lamp.material_override as StandardMaterial3D).albedo_color = LAMP_ON if on else LAMP_OFF
	(lamp.material_override as StandardMaterial3D).emission_enabled = on
	(lamp.material_override as StandardMaterial3D).emission = LAMP_ON


func lamp_on(name: String) -> bool:
	return (_lamps[name].material_override as StandardMaterial3D).emission_enabled


func counter_text(axis: String) -> String:
	return _digits[axis].text


func _add(mesh: Mesh, at: Vector3, colour: Color, basis := Basis.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(basis, at)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mi.material_override = mat
	add_child(mi)
	return mi
