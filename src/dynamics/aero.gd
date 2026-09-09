## Re-entry aerodynamics (PHYSICS.md §3.4): drag and bank-steered lift on the
## blunt body plus parachute drag, in the rotating atmosphere. Pure
## functions on double-precision state; Dynamics applies the result.
class_name Aero
extends RefCounted

var cfg: Dictionary = {}
var atmosphere: Atmosphere


static func load_default() -> Aero:
	var a := Aero.new()
	var f := FileAccess.open("res://assets/data/spacecraft/aero.json", FileAccess.READ)
	a.cfg = JSON.parse_string(f.get_as_text())
	a.atmosphere = Atmosphere.load_default()
	return a


## Air-relative velocity in ECI: v - omega x r.
static func v_rel(r_eci: Vec3d, v_eci: Vec3d) -> Vec3d:
	var w := Frames.EARTH_ROTATION_RATE
	return v_eci.sub(Vec3d.new(-w * r_eci.y, w * r_eci.x, 0.0))


## Returns {"a_eci": Vec3d acceleration, "q_dyn": Pa, "heating": proxy,
## "lift": bool}. [param bank_deg] rotates the lift vector about the
## relative velocity: 0 = lift up (away from Earth), 180 = lift down.
## [param chute_cd_s] adds parachute drag area and suppresses body lift.
func accelerations(r_eci: Vec3d, v_eci: Vec3d, mass: float, bank_deg: float, chute_cd_s: float = 0.0) -> Dictionary:
	var h := r_eci.length() - Orbit.RE
	var rho := atmosphere.density(h)
	var out := {"a_eci": Vec3d.new(), "q_dyn": 0.0, "heating": 0.0, "rho": rho, "lift": false}
	if rho <= 0.0:
		return out
	var vr := v_rel(r_eci, v_eci)
	var speed := vr.length()
	if speed < 1e-3:
		return out
	var q := 0.5 * rho * speed * speed
	var s := float(cfg["reference_area_m2"])
	var cd := float(cfg["cd_hypersonic"])
	var vhat := vr.mul(1.0 / speed)
	var drag_area := cd * s + chute_cd_s
	var f := vhat.mul(-q * drag_area)
	if chute_cd_s <= 0.0:
		var cl := cd * float(cfg["lift_to_drag"])
		var rhat := r_eci.normalized()
		var up := rhat.sub(vhat.mul(rhat.dot(vhat)))
		if up.length() > 1e-6:
			up = up.normalized()
			var side := vhat.cross(up)
			var b := deg_to_rad(bank_deg)
			var lhat := up.mul(cos(b)).add(side.mul(sin(b)))
			f = f.add(lhat.mul(q * cl * s))
			out["lift"] = true
	out["a_eci"] = f.mul(1.0 / mass)
	out["q_dyn"] = q
	out["heating"] = sqrt(rho) * speed * speed * speed
	return out


## Aerodynamic restoring torque (body frame, N·m) toward the trim attitude
## with the heat shield into the airflow (body +X against v_rel), plus rate
## damping on pitch and yaw. [estimated] coefficients from aero.json.
func trim_torque(q_dyn: float, v_rel_eci: Vec3d, body_from_eci: Basis, omega_body: Vector3) -> Vector3:
	if q_dyn <= 0.0 or not cfg.has("static_stability"):
		return Vector3.ZERO
	var ss: Dictionary = cfg["static_stability"]
	var s := float(cfg["reference_area_m2"])
	var d := float(ss["reference_length_m"])
	var target_body: Vector3 = body_from_eci * (-v_rel_eci.normalized().to_v3())
	var axis := Vector3(1, 0, 0).cross(target_body)
	var restoring := axis * (q_dyn * s * d * float(ss["cm_per_rad"]))
	var damping := Vector3(0.0, omega_body.y, omega_body.z) * (-q_dyn * s * d * float(ss["cmq_per_rad_s"]))
	return restoring + damping
