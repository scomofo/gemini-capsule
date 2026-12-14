## Owns the truth state of the vehicle (orbit + attitude + mass) and steps it
## on the SimClock. Never touches scene nodes; publishes to the bus and the
## presenter reads it (ARCHITECTURE.md §5).
##
## Reads:  prop.thruster.<id>.cmd, ctl.elec.cb.oams_tca_1..16,
##         seq.config (orbit / retro / reentry)
## Writes: dyn.alt_m, dyn.speed_mps, dyn.lat_deg, dyn.lon_deg, dyn.mass_kg,
##         dyn.cg_x_m, guid.rate.roll|pitch|yaw (deg/s), guid.att.lvlh,
##         guid.roll_deg, prop.<sys>.qty_kg, prop.<sys>.press_pa,
##         prop.thruster.<id>.on, prop.thruster.<id>.level
class_name Dynamics
extends Node

const ADAPTER_INTERFACE := preload("res://src/systems/adapter_interface.gd")
const RCS_ISOLATION := preload("res://src/systems/rcs_isolation.gd")

## Thrust ramp-up and tail-off time constants, seconds (PHYSICS.md §3.2).
## Valve/chamber transients [estimated] ramp-up 12 ms; the tail-off is
## [derived] so that a minimum-impulse command (10 ms valve time for the
## sourced 0.25 lbf-s at 25 lbf, thrusters.csv) delivers that impulse
## through this first-order model: 12 ms.
const TAU_ON: float = 0.012
const TAU_OFF: float = 0.012

var orbit: Orbit = Orbit.new()
var attitude: Attitude = Attitude.new()
var table: ThrusterTable
var mass_props: MassProperties
var aero: Aero
var config: String = "orbit"
var propellant: Dictionary = {"OAMS": 190.0, "RCS_A": 15.0, "RCS_B": 15.0, "RETRO": 108.0}
var mass: float = 3574.0
var cg: Vector3 = Vector3.ZERO
## Jets that never fire (fault injection, e.g. the Gemini IV TCA 9 failure).
var failed_thrusters: Array = []
var level: Dictionary = {}       # thruster id -> 0..1 thrust fraction
## True while a script (the ascent profile) sets the state each tick; the
## propagator does not integrate.
var driven: bool = false
var accel_g: float = 0.0
## Earth-fixed after splashdown. Anchor the body at contact or restore so
## the tiny 50 Hz rotations never accumulate in a single-precision Quaternion.
var _landed_reference: Quaternion
var _landed_angle: float = 0.0
var landed: bool = false:
	set(value):
		landed = value
		if landed:
			_landed_angle = 0.0
			_rotate_with_earth(0.0)
			last_aero = {}
			accel_g = 0.0
var last_aero: Dictionary = {}

var last_torque: Vector3 = Vector3.ZERO
var last_force_body: Vector3 = Vector3.ZERO


func _ready() -> void:
	if table == null:
		table = ThrusterTable.load_default()
	if mass_props == null:
		mass_props = MassProperties.load_default()
	if aero == null:
		aero = Aero.load_default()
	for id in table.thrusters:
		level[id] = 0.0
	update_mass()
	SimClock.add_ticker(tick, SimClock.Stage.DYNAMICS)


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
	if config != "reentry" and not last_aero.is_empty():
		last_aero = {}
		accel_g = 0.0
	update_mass()


func system_available(system: String) -> bool:
	if not mass_props.systems_in(config).has(system):
		return false
	if system == "OAMS":
		return ADAPTER_INTERFACE.connected()
	if system in ["RCS_A", "RCS_B"]:
		return RCS_ISOLATION.activated()
	return true


## Fig. 3-5 sheet 4 identifies one overhead breaker for every OAMS TCA.
## Gate at the actuator, so ACE and direct mission/timeline requests have
## the same electrical isolation. Missing legacy channels mean closed.
## This is an ideal open-circuit model, not a thermal trip/rating model.
func tca_breaker_closed(thruster: Dictionary) -> bool:
	if thruster["system"] != "OAMS":
		return true
	return bool(Bus.get_value("ctl.elec.cb.oams_tca_%d" % int(thruster["tca"]), true))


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


## Roll angle about the body X axis relative to LVLH, degrees.
func roll_deg() -> float:
	var e := Basis(attitude_lvlh()).get_euler(EULER_ORDER_XYZ)
	return rad_to_deg(e.x)


## Body-frame direction of the lift at trim: the lateral CG-offset direction
## (+Z, the crew's feet, for the Gemini IV offset), since the trimmed blunt
## body lifts toward its heavy side. A fixed reference, so the bank angle
## and the ACE bank loop stay stable while the body oscillates about trim;
## the instantaneous lift direction is a diagnostic in last_aero.
func lift_dir_body() -> Vector3:
	var lateral := Vector3(0.0, cg.y, cg.z)
	if lateral.length() > 1e-3:
		return lateral.normalized()
	return Vector3(0, 0, 1)


## Aerodynamic bank angle, degrees: the body lift vector measured about the
## relative velocity from "up" (away from Earth). 0 = lift up, ±180 = lift down.
func bank_deg() -> float:
	return _bank_of(lift_dir_body())


func _bank_of(lift_body_dir: Vector3) -> float:
	var vr := Aero.v_rel(orbit.r, orbit.v).to_v3()
	if vr.length() < 1.0:
		return 0.0
	var vhat := vr.normalized()
	var rhat := orbit.r.to_v3().normalized()
	var up := (rhat - vhat * rhat.dot(vhat)).normalized()
	var side := vhat.cross(up)
	var lift_body: Vector3 = attitude.eci_from_body() * lift_body_dir
	return rad_to_deg(atan2(lift_body.dot(side), lift_body.dot(up)))


## Sign of d(bank)/d(roll): +1 when a positive roll rate increases the bank
## angle, from the geometry of the current lift vector (the ACE bank loop
## needs it; it flips with the nose direction and the lift side).
func bank_roll_sign() -> float:
	var l := lift_dir_body()
	var rolled := l.rotated(Vector3(1, 0, 0), deg_to_rad(1.0))
	var db := fposmod(_bank_of(rolled) - _bank_of(l) + 180.0, 360.0) - 180.0
	return 1.0 if db >= 0.0 else -1.0


## Overwrite the truth state (scripted phases, checkpoint restore).
func set_state_eci(r_eci: Vec3d, v_eci: Vec3d, q_eci_from_body: Quaternion, omega_body: Vector3 = Vector3.ZERO) -> void:
	orbit.r = r_eci
	orbit.v = v_eci
	attitude.q = q_eci_from_body.normalized()
	attitude.omega = omega_body


func snapshot() -> Dictionary:
	var lv := {}
	for id in level:
		if level[id] > 0.0:
			lv[id] = level[id]
	return {
		"r_eci": [orbit.r.x, orbit.r.y, orbit.r.z],
		"v_eci": [orbit.v.x, orbit.v.y, orbit.v.z],
		"q": [attitude.q.x, attitude.q.y, attitude.q.z, attitude.q.w],
		"omega_body": [attitude.omega.x, attitude.omega.y, attitude.omega.z],
		"config": config,
		"propellant": propellant.duplicate(),
		"level": lv,
		"driven": driven,
		"landed": landed,
		"use_j2": orbit.use_j2,
		"failed": failed_thrusters.duplicate(),
	}


## SimRuntime defers load publication until Recovery and Retro have rebuilt
## their outputs from the restored event history. Standalone restores use
## the current bus, as a normal tick would, without advancing any state.
func restore(d: Dictionary, defer_loads: bool = false) -> void:
	var r: Array = d["r_eci"]
	var v: Array = d["v_eci"]
	var q: Array = d["q"]
	var w: Array = d["omega_body"]
	orbit.r = Vec3d.new(float(r[0]), float(r[1]), float(r[2]))
	orbit.v = Vec3d.new(float(v[0]), float(v[1]), float(v[2]))
	orbit.use_j2 = bool(d.get("use_j2", true))
	attitude.q = Quaternion(float(q[0]), float(q[1]), float(q[2]), float(q[3])).normalized()
	attitude.omega = Vector3(float(w[0]), float(w[1]), float(w[2]))
	for sys in d["propellant"]:
		propellant[sys] = float(d["propellant"][sys])
	for id in level:
		level[id] = float(d["level"].get(id, 0.0))
	driven = bool(d.get("driven", false))
	landed = bool(d.get("landed", false))
	failed_thrusters = Array(d.get("failed", []))
	set_configuration(d["config"])
	last_force_body = Vector3.ZERO
	last_torque = Vector3.ZERO
	last_aero = {}
	accel_g = 0.0
	if not defer_loads and config == "reentry" and not driven and not landed:
		_sample_aero()
	_publish(not defer_loads)


## Restore phase 2, after all persisted system latches have been published.
## An early check inside restore() would see the cleared Bus and erase valid
## RCS valve levels before SequenceControl republishes its activation latch.
func reconcile_availability(launch_accel_g: float = 0.0) -> void:
	last_force_body = Vector3.ZERO
	last_torque = Vector3.ZERO
	for id in level:
		var t: Dictionary = table.thrusters[id]
		var sys: String = t["system"]
		var available := system_available(sys)
		if not available:
			level[id] = 0.0
		if float(level[id]) > 0.0 and tca_breaker_closed(t):
			last_force_body += table.force(id) * float(level[id])
			last_torque += table.torque(id, cg) * float(level[id])
		# Match tick() indication without advancing the saved valve transient.
		var cmd: bool = bool(Bus.get_value("prop.thruster.%s.cmd" % id, false)) \
			and tca_breaker_closed(t) and available and propellant[sys] > 0.0 and not failed_thrusters.has(id)
		Bus.set_value("prop.thruster.%s.level" % id, float(level[id]))
		Bus.set_value("prop.thruster.%s.on" % id, cmd or float(level[id]) > 0.5)
	var ext = Bus.get_value("retro.force_body", null)
	if ext is Vector3 and system_available("RETRO"):
		last_force_body += ext
	if driven:
		accel_g = launch_accel_g
	elif config == "reentry" and not landed:
		_sample_aero()
	_publish()


## True once a state has been set (mission start or restore); the
## propagator never integrates an unset state.
func has_state() -> bool:
	return orbit.r.length() > 1.0


func tick(dt: float) -> void:
	if not has_state():
		return
	var cfg: String = Bus.get_value("seq.config", config)
	if cfg != config and mass_props.has_configuration(cfg):
		set_configuration(cfg)
	var f_body := Vector3.ZERO
	var t_body := Vector3.ZERO
	var burned := false
	for id in table.thrusters:
		var t: Dictionary = table.thrusters[id]
		var sys: String = t["system"]
		var breaker_closed := tca_breaker_closed(t)
		var available := system_available(sys)
		var cmd: bool = bool(Bus.get_value("prop.thruster.%s.cmd" % id, false)) \
			and breaker_closed and available and propellant[sys] > 0.0 and not failed_thrusters.has(id)
		# Valve-open fraction of this step (ACE sub-step timing); a bare cmd
		# with no duty published (tests, direct bus writes) is a full step.
		var duty: float = clampf(float(Bus.get_value("prop.thruster.%s.duty" % id, 1.0)), 0.0, 1.0) if cmd else 0.0
		# First-order ramp toward the commanded level.
		var target := duty
		var tau := TAU_ON if target > level[id] else TAU_OFF
		var lv: float = level[id]
		if breaker_closed and available:
			lv += (target - lv) * (1.0 - exp(-dt / tau))
		else:
			# An open breaker/interface or unopened RCS isolation cannot leave
			# a saved/ramping valve energized.
			# Normal commanded shutdown retains its existing chamber tail-off;
			# electrical isolation is immediate in this ideal circuit model.
			lv = 0.0
		if target <= 0.0 and lv < 0.005:
			lv = 0.0
		level[id] = lv
		if lv > 0.0:
			f_body += table.force(id) * lv
			t_body += table.torque(id, cg) * lv
			var kg := Units.mass_flow(t["thrust"], t["isp"]) * lv * dt
			propellant[sys] = maxf(propellant[sys] - kg, 0.0)
			burned = true
		Bus.set_value("prop.thruster.%s.on" % id, cmd or lv > 0.5)
		Bus.set_value("prop.thruster.%s.level" % id, lv)
	# External body forces (retro rockets) published by other systems.
	var ext = Bus.get_value("retro.force_body", null)
	if ext is Vector3 and system_available("RETRO"):
		f_body += ext
		# Solid propellant leaves the vehicle as the motors burn.
		var mdot := float(Bus.get_value("retro.mass_flow_kg_s", 0.0))
		if mdot > 0.0 and propellant.has("RETRO"):
			propellant["RETRO"] = maxf(propellant["RETRO"] - mdot * dt, 0.0)
			burned = true
	if burned:
		update_mass()
	last_torque = t_body
	last_force_body = f_body
	if landed:
		# On the water the module is Earth-fixed: the ECI position turns with
		# the planet and the velocity is the co-rotation, so latitude and
		# longitude hold and the LVLH frame (needed for guid.att.lvlh) stays
		# well defined instead of degenerating on a zero velocity.
		_rotate_with_earth(dt)
	if not driven and not landed:
		var a_eci := Vec3d.from_v3(attitude.eci_from_body() * f_body / mass)
		# Aerodynamics on the re-entry module, plus parachutes.
		if config == "reentry":
			_sample_aero()
			a_eci = a_eci.add(last_aero["a_eci"])
			t_body += last_aero["torque_body"]
		var hang = Bus.get_value("recovery.hang_deg", null)
		if hang != null:
			_hang_attitude(float(hang))
		else:
			attitude.step(dt, t_body)
		orbit.step(dt, a_eci)
		if orbit.altitude() <= 0.0:
			orbit.r = orbit.r.normalized().mul(Orbit.RE)
			landed = true
	_publish()


func _sample_aero() -> void:
	var chute_cd_s := float(Bus.get_value("recovery.cd_s", 0.0))
	last_aero = aero.accelerations(orbit.r, orbit.v, mass, attitude.body_from_eci(), cg, attitude.omega, chute_cd_s)
	accel_g = (last_aero["a_eci"] as Vec3d).length() / Units.G0


## ECI velocity of a point fixed to the rotating Earth (omega x r).
static func _corotation_velocity(r: Vec3d) -> Vec3d:
	var w := Frames.EARTH_ROTATION_RATE
	return Vec3d.new(-w * r.y, w * r.x, 0.0)


## The position and body turn together about the inertial +Z axis.
func _rotate_with_earth(dt: float) -> void:
	if _landed_angle == 0.0:
		# Capture the initial alignment before the first nonzero step.
		_landed_reference = attitude.q
		attitude.omega = attitude.body_from_eci() * (Vector3.BACK * Frames.EARTH_ROTATION_RATE)
	var ang := Frames.EARTH_ROTATION_RATE * dt
	var c := cos(ang)
	var s := sin(ang)
	orbit.r = Vec3d.new(c * orbit.r.x - s * orbit.r.y, s * orbit.r.x + c * orbit.r.y, orbit.r.z)
	orbit.v = _corotation_velocity(orbit.r)
	_landed_angle += ang
	attitude.q = (Quaternion(Vector3.BACK, _landed_angle) * _landed_reference).normalized()


## True when a coarse coast step is safe: propagator active, no thrust of
## any kind, no aerodynamics (out of the atmosphere or not in the re-entry
## configuration), and every thruster idle.
func coast_ok() -> bool:
	if driven or landed:
		return false
	if bool(Bus.get_value("ctl.fault.thruster_runaway_active", false)):
		return false # Integrate uncommanded torque on the same fine steps as thrust.
	if float(Bus.get_value("retro.thrust_n", 0.0)) > 0.0:
		return false
	if bool(Bus.get_value("ace.autonomous", false)):
		return false
	if bool(Bus.get_value("guid.comp.requires_fine_step", false)):
		return false # Preserve the active computer's half-second sampling cadence.
	if config == "reentry" and orbit.altitude() < float(aero.cfg["atmosphere_top_m"]):
		return false
	for id in level:
		if level[id] > 0.0 or bool(Bus.get_value("prop.thruster.%s.cmd" % id, false)):
			return false
	return true


## Under the main chute on two-point suspension the module hangs nose-up
## at a fixed angle; attitude follows the descent direction kinematically.
func _hang_attitude(hang_deg: float) -> void:
	var vr := Aero.v_rel(orbit.r, orbit.v).to_v3()
	var up := orbit.r.to_v3().normalized()
	var horiz := vr - up * vr.dot(up)
	if horiz.length() < 0.1:
		horiz = attitude.eci_from_body().x
		horiz = horiz - up * horiz.dot(up)
	horiz = horiz.normalized()
	var x_axis := (horiz * cos(deg_to_rad(hang_deg)) + up * sin(deg_to_rad(hang_deg))).normalized()
	var z_axis := (-up - x_axis * (-up).dot(x_axis)).normalized()
	attitude.align_to(Basis(x_axis, z_axis.cross(x_axis), z_axis))
	attitude.omega = Vector3.ZERO


func _publish_loads() -> void:
	Bus.set_value("dyn.accel_g", accel_g)
	# Thrust (thrusters and retro rockets) per unit mass along the body axes,
	# the part of the motion the IVI counts.
	Bus.set_value("dyn.thrust_accel_body", last_force_body / mass if mass > 0.0 else Vector3.ZERO)
	# Bus.reset_values_only preserves subscribers, including the window glass.
	# An absent sample must explicitly extinguish plasma and clear blackout.
	var heating := float(last_aero.get("heating", 0.0))
	Bus.set_value("aero.q_dyn_pa", last_aero.get("q_dyn", 0.0))
	Bus.set_value("aero.heating_proxy", heating)
	Bus.set_value("aero.rho", last_aero.get("rho", 0.0))
	Bus.set_value("aero.alpha_deg", last_aero.get("alpha_deg", 0.0))
	Bus.set_value("aero.lift_to_drag", last_aero.get("lift_to_drag", 0.0))
	Bus.set_value("aero.blackout", heating > float(aero.cfg["blackout_heating_proxy"]))
	Bus.set_value("aero.plasma", clampf(heating / float(aero.cfg["plasma_heating_proxy"]), 0.0, 3.0))


func _publish(include_loads: bool = true) -> void:
	# Ideal navigation tap for the computer. Keep ECI values double precision;
	# Vector3 would quantize positions at Earth radius. IMU errors are not modeled.
	Bus.set_value("dyn.r_eci_m", [orbit.r.x, orbit.r.y, orbit.r.z])
	Bus.set_value("dyn.v_eci_mps", [orbit.v.x, orbit.v.y, orbit.v.z])
	Bus.set_value("dyn.alt_m", orbit.altitude())
	Bus.set_value("dyn.speed_mps", orbit.v.length())
	# Rate of fall along the local vertical (descent positive), what the
	# DESCENT FT/SEC rate-of-climb gauge reads.
	Bus.set_value("dyn.descent_mps", -orbit.r.normalized().dot(orbit.v))
	Bus.set_value("dyn.mass_kg", mass)
	Bus.set_value("dyn.cg_x_m", cg.x)
	if include_loads:
		_publish_loads()
	Bus.set_value("dyn.landed", landed)
	Bus.set_value("sys.coast_ok", coast_ok())
	var r_ecef := Frames.eci_to_ecef(orbit.r.to_v3(), SimClock.julian_date())
	Bus.set_value("dyn.pos_ecef", r_ecef)
	var geo := Frames.ecef_to_geodetic(r_ecef)
	Bus.set_value("dyn.lat_deg", rad_to_deg(geo["lat"]))
	Bus.set_value("dyn.lon_deg", rad_to_deg(geo["lon"]))
	Bus.set_value("guid.rate.roll", rad_to_deg(attitude.omega.x))
	Bus.set_value("guid.rate.pitch", rad_to_deg(attitude.omega.y))
	Bus.set_value("guid.rate.yaw", rad_to_deg(attitude.omega.z))
	Bus.set_value("guid.att.lvlh", attitude_lvlh())
	Bus.set_value("guid.roll_deg", roll_deg())
	Bus.set_value("guid.bank_deg", bank_deg())
	# Sign relating a positive body roll rate to the bank angle: +1 with the
	# nose along the airflow, -1 blunt end forward (nose against it).
	var vr := Aero.v_rel(orbit.r, orbit.v).to_v3()
	if vr.length() > 1.0:
		Bus.set_value("guid.bank_roll_sign", bank_roll_sign())
	for sys in propellant:
		Bus.set_value("prop.%s.available" % sys.to_lower(), system_available(sys))
		Bus.set_value("prop.%s.qty_kg" % sys.to_lower(), propellant[sys])
		Bus.set_value("prop.%s.press_pa" % sys.to_lower(), mass_props.tank_pressure(sys, propellant[sys]))
		Bus.set_value("prop.%s.qty_pct" % sys.to_lower(), 100.0 * propellant[sys] / mass_props.tank_capacity(sys))
