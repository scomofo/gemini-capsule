## Owns the truth state of the vehicle (orbit + attitude + mass) and steps it
## on the SimClock. Never touches scene nodes; publishes to the bus and the
## presenter reads it (ARCHITECTURE.md §5).
##
## Reads:  prop.thruster.<id>.cmd, seq.config (orbit / retro / reentry)
## Writes: dyn.alt_m, dyn.speed_mps, dyn.lat_deg, dyn.lon_deg, dyn.mass_kg,
##         dyn.cg_x_m, guid.rate.roll|pitch|yaw (deg/s), guid.att.lvlh,
##         guid.roll_deg, prop.<sys>.qty_kg, prop.<sys>.press_pa,
##         prop.thruster.<id>.on, prop.thruster.<id>.level
class_name Dynamics
extends Node

## Thrust ramp-up and tail-off time constants, seconds (PHYSICS.md §3.2).
const TAU_ON: float = 0.012
const TAU_OFF: float = 0.020

var orbit: Orbit = Orbit.new()
var attitude: Attitude = Attitude.new()
var table: ThrusterTable
var mass_props: MassProperties
var config: String = "orbit"
var propellant: Dictionary = {"OAMS": 190.0, "RCS_A": 15.0, "RCS_B": 15.0}
var mass: float = 3574.0
var cg: Vector3 = Vector3.ZERO
var level: Dictionary = {}       # thruster id -> 0..1 thrust fraction

var last_torque: Vector3 = Vector3.ZERO
var last_force_body: Vector3 = Vector3.ZERO


func _ready() -> void:
	if table == null:
		table = ThrusterTable.load_default()
	if mass_props == null:
		mass_props = MassProperties.load_default()
	for id in table.thrusters:
		level[id] = 0.0
	update_mass()
	SimClock.add_ticker(tick)


func _exit_tree() -> void:
	SimClock.remove_ticker(tick)


## Compatibility accessors used by tests and the HUD.
var prop_oams: float:
	get: return propellant["OAMS"]
	set(v): propellant["OAMS"] = v
var prop_rcs_a: float:
	get: return propellant["RCS_A"]
	set(v): propellant["RCS_A"] = v
var prop_rcs_b: float:
	get: return propellant["RCS_B"]
	set(v): propellant["RCS_B"] = v


func set_configuration(name: String) -> void:
	assert(mass_props.has_configuration(name))
	config = name
	update_mass()


func system_available(system: String) -> bool:
	return mass_props.systems_in(config).has(system)


## Recompute mass, CG and inertia from configuration and propellant.
func update_mass() -> void:
	var m := mass_props.compute(config, propellant)
	mass = m["mass"]
	cg = m["cg"]
	attitude.inertia = m["inertia"]


## Basis whose columns are the Gemini body axes in ECI for an LVLH-aligned
## attitude: nose along-track, crew-down toward nadir.
func lvlh_body_basis() -> Basis:
	var l := Frames.lvlh_basis_in_eci(orbit.r.to_v3(), orbit.v.to_v3())
	return Basis(l.x, l.z.cross(l.x), l.z)


func align_lvlh() -> void:
	attitude.align_to(lvlh_body_basis())
	attitude.omega = Vector3.ZERO


## Body attitude relative to LVLH: rotation taking LVLH-body-aligned vectors
## to actual body vectors, expressed in the LVLH frame.
func attitude_lvlh() -> Quaternion:
	var ref := lvlh_body_basis()
	var q_ref := ref.orthonormalized().get_rotation_quaternion()
	return (q_ref.inverse() * attitude.q).normalized()


## Roll angle about the body X axis relative to LVLH, degrees (bank).
func roll_deg() -> float:
	var e := Basis(attitude_lvlh()).get_euler(EULER_ORDER_XYZ)
	return rad_to_deg(e.x)


func tick(dt: float) -> void:
	var cfg: String = Bus.get_value("seq.config", config)
	if cfg != config and mass_props.has_configuration(cfg):
		set_configuration(cfg)
	var f_body := Vector3.ZERO
	var t_body := Vector3.ZERO
	var burned := false
	for id in table.thrusters:
		var t: Dictionary = table.thrusters[id]
		var sys: String = t["system"]
		var cmd: bool = bool(Bus.get_value("prop.thruster.%s.cmd" % id, false)) \
			and system_available(sys) and propellant[sys] > 0.0
		# First-order ramp toward the commanded level.
		var target := 1.0 if cmd else 0.0
		var tau := TAU_ON if cmd else TAU_OFF
		var lv: float = level[id]
		lv += (target - lv) * (1.0 - exp(-dt / tau))
		if not cmd and lv < 0.005:
			lv = 0.0
		level[id] = lv
		if lv > 0.0:
			f_body += table.force(id) * lv
			t_body += table.torque(id, cg) * lv
			var kg := Units.mass_flow(t["thrust"], t["isp"]) * lv * dt
			propellant[sys] = maxf(propellant[sys] - kg, 0.0)
			burned = true
		Bus.set_value("prop.thruster.%s.on" % id, lv > 0.5)
		Bus.set_value("prop.thruster.%s.level" % id, lv)
	if burned:
		update_mass()
	last_torque = t_body
	last_force_body = f_body
	attitude.step(dt, t_body)
	var a_eci := Vec3d.from_v3(attitude.eci_from_body() * f_body / mass)
	orbit.step(dt, a_eci)
	_publish()


func _publish() -> void:
	Bus.set_value("dyn.alt_m", orbit.altitude())
	Bus.set_value("dyn.speed_mps", orbit.v.length())
	Bus.set_value("dyn.mass_kg", mass)
	Bus.set_value("dyn.cg_x_m", cg.x)
	var geo := Frames.ecef_to_geodetic(Frames.eci_to_ecef(orbit.r.to_v3(), SimClock.julian_date()))
	Bus.set_value("dyn.lat_deg", rad_to_deg(geo["lat"]))
	Bus.set_value("dyn.lon_deg", rad_to_deg(geo["lon"]))
	Bus.set_value("guid.rate.roll", rad_to_deg(attitude.omega.x))
	Bus.set_value("guid.rate.pitch", rad_to_deg(attitude.omega.y))
	Bus.set_value("guid.rate.yaw", rad_to_deg(attitude.omega.z))
	Bus.set_value("guid.att.lvlh", attitude_lvlh())
	Bus.set_value("guid.roll_deg", roll_deg())
	for sys in propellant:
		Bus.set_value("prop.%s.qty_kg" % sys.to_lower(), propellant[sys])
		Bus.set_value("prop.%s.press_pa" % sys.to_lower(), mass_props.tank_pressure(sys, propellant[sys]))
