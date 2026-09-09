## Owns the truth state of the vehicle (orbit + attitude + mass) and steps it
## on the SimClock. Never touches scene nodes; publishes to the bus and the
## presenter reads it (ARCHITECTURE.md §5).
##
## Reads:  prop.thruster.<id>.cmd
## Writes: dyn.alt_m, dyn.speed_mps, dyn.lat_deg, dyn.lon_deg, dyn.mass_kg,
##         guid.rate.roll|pitch|yaw (deg/s), guid.att.lvlh (Quaternion body
##         attitude relative to LVLH), prop.oams.qty_kg, prop.rcs_a.qty_kg,
##         prop.rcs_b.qty_kg, prop.thruster.<id>.on
class_name Dynamics
extends Node

var orbit: Orbit = Orbit.new()
var attitude: Attitude = Attitude.new()
var table: ThrusterTable
var mass: float = 3574.0
var prop_oams: float = 190.0
var prop_rcs_a: float = 15.0
var prop_rcs_b: float = 15.0
var cg: Vector3 = Vector3.ZERO

## Set by the presenter each frame; also used by tests.
var last_torque: Vector3 = Vector3.ZERO
var last_force_body: Vector3 = Vector3.ZERO


func _ready() -> void:
	if table == null:
		table = ThrusterTable.load_default()
	SimClock.add_ticker(tick)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


## Basis whose columns are the Gemini body axes in ECI for an LVLH-aligned
## attitude: nose along-track, crew-down toward nadir.
func lvlh_body_basis() -> Basis:
	var l := Frames.lvlh_basis_in_eci(orbit.r.to_v3(), orbit.v.to_v3())
	# Frames' LVLH: x along-track, y = z × x, z nadir. Gemini body: X nose
	# (along-track), Z crew-down (nadir), Y = Z × X.
	return Basis(l.x, l.z.cross(l.x), l.z)


func align_lvlh() -> void:
	attitude.align_to(lvlh_body_basis())
	attitude.omega = Vector3.ZERO


## Body attitude relative to LVLH: rotation taking LVLH-body-aligned vectors
## to actual body vectors, expressed in the LVLH frame.
func attitude_lvlh() -> Quaternion:
	var ref := lvlh_body_basis()          # eci_from_lvlhbody
	var q_ref := ref.orthonormalized().get_rotation_quaternion()
	return (q_ref.inverse() * attitude.q).normalized()


func tick(dt: float) -> void:
	# Sum thruster forces/torques in the body frame and burn propellant.
	var f_body := Vector3.ZERO
	var t_body := Vector3.ZERO
	for id in table.thrusters:
		var on: bool = bool(Bus.get_value("prop.thruster.%s.cmd" % id, false))
		var t: Dictionary = table.thrusters[id]
		if on:
			var avail := _prop_for(t["system"]) > 0.0
			on = avail
			if avail:
				f_body += table.force(id)
				t_body += table.torque(id, cg)
				_burn(t["system"], Units.mass_flow(t["thrust"], t["isp"]) * dt)
		Bus.set_value("prop.thruster.%s.on" % id, on)
	last_torque = t_body
	last_force_body = f_body
	attitude.step(dt, t_body)
	var a_eci := Vec3d.from_v3(attitude.eci_from_body() * f_body / mass)
	orbit.step(dt, a_eci)
	_publish()


func _prop_for(system: String) -> float:
	match system:
		"OAMS": return prop_oams
		"RCS_A": return prop_rcs_a
		"RCS_B": return prop_rcs_b
	return 0.0


func _burn(system: String, kg: float) -> void:
	match system:
		"OAMS": prop_oams = maxf(prop_oams - kg, 0.0)
		"RCS_A": prop_rcs_a = maxf(prop_rcs_a - kg, 0.0)
		"RCS_B": prop_rcs_b = maxf(prop_rcs_b - kg, 0.0)
	mass -= kg


func _publish() -> void:
	Bus.set_value("dyn.alt_m", orbit.altitude())
	Bus.set_value("dyn.speed_mps", orbit.v.length())
	Bus.set_value("dyn.mass_kg", mass)
	var geo := Frames.ecef_to_geodetic(Frames.eci_to_ecef(orbit.r.to_v3(), SimClock.julian_date()))
	Bus.set_value("dyn.lat_deg", rad_to_deg(geo["lat"]))
	Bus.set_value("dyn.lon_deg", rad_to_deg(geo["lon"]))
	Bus.set_value("guid.rate.roll", rad_to_deg(attitude.omega.x))
	Bus.set_value("guid.rate.pitch", rad_to_deg(attitude.omega.y))
	Bus.set_value("guid.rate.yaw", rad_to_deg(attitude.omega.z))
	Bus.set_value("guid.att.lvlh", attitude_lvlh())
	Bus.set_value("prop.oams.qty_kg", prop_oams)
	Bus.set_value("prop.rcs_a.qty_kg", prop_rcs_a)
	Bus.set_value("prop.rcs_b.qty_kg", prop_rcs_b)
