## Mass, centre of gravity and inertia from the vehicle configuration and the
## propellant remaining in each tank (PHYSICS.md §3.3). Propellant is treated
## as a point mass at the tank position; inertia is the dry tensor plus the
## parallel-axis terms of the propellant about the combined CG.
class_name MassProperties
extends RefCounted

const DEFAULT_PATH := "res://assets/data/spacecraft/mass_properties.json"

var data: Dictionary = {}


static func load_default() -> MassProperties:
	var m := MassProperties.new()
	var f := FileAccess.open(DEFAULT_PATH, FileAccess.READ)
	assert(f != null)
	m.data = JSON.parse_string(f.get_as_text())
	return m


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func has_configuration(name: String) -> bool:
	return data["configurations"].has(name)


## Thruster systems carried in [param config].
func systems_in(config: String) -> Array:
	return data["configurations"][config]["systems"]


func tank_capacity(system: String) -> float:
	return float(data["tanks"][system]["capacity_kg"])


func tank_pressure(system: String, qty_kg: float) -> float:
	return float(data["tanks"][system]["regulated_pa"]) if qty_kg > 0.0 else 0.0


## [param propellant] is {system: kg}. Returns {mass, cg, inertia}.
func compute(config: String, propellant: Dictionary) -> Dictionary:
	var c: Dictionary = data["configurations"][config]
	var dry := float(c["dry_kg"])
	var cg_dry := _v3(c["cg"])
	var mass := dry
	var moment := cg_dry * dry
	for sys in propellant:
		if not c["systems"].has(sys):
			continue
		var kg := float(propellant[sys])
		mass += kg
		moment += _v3(data["tanks"][sys]["pos"]) * kg
	var cg := moment / mass
	var i := _v3(c["inertia"])
	# Dry tensor is about the dry CG; shift it to the combined CG, then add
	# each propellant point mass (diagonal terms only).
	var d := cg_dry - cg
	i += dry * Vector3(d.y * d.y + d.z * d.z, d.x * d.x + d.z * d.z, d.x * d.x + d.y * d.y)
	for sys in propellant:
		if not c["systems"].has(sys):
			continue
		var kg := float(propellant[sys])
		var r := _v3(data["tanks"][sys]["pos"]) - cg
		i += kg * Vector3(r.y * r.y + r.z * r.z, r.x * r.x + r.z * r.z, r.x * r.x + r.y * r.y)
	return {"mass": mass, "cg": cg, "inertia": i}
