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


## Aerodynamic forces and moment for the re-entry module (PHYSICS.md 3.4).
## [param body_from_eci] and [param cg] give the attitude and the structural
## CG; [param omega_body] feeds the rate damping; [param chute_cd_s] adds
## parachute drag area and suppresses the body forces/moment (the module
## hangs from the harness). Returns {"a_eci": Vec3d, "torque_body": Vector3,
## "q_dyn", "heating", "rho", "lift": bool, "alpha_deg", "lift_to_drag",
## "lift_dir_body": unit Vector3 (or ZERO)}.
##
## Body model: the axial force C_A along the body axis and a normal force
## C_N_alpha * sin(alpha) opposing the lateral flow both act at the
## pressure-centre station on the axis; the moment about the off-axis CG
## trims the blunt body (heat shield leading) at the angle of attack where
## the normal force balances the axial force's moment, and the lift at that
## trim follows from the force resultant. Nothing prescribes L/D.
func accelerations(r_eci: Vec3d, v_eci: Vec3d, mass: float, body_from_eci: Basis, cg: Vector3,
		omega_body: Vector3 = Vector3.ZERO, chute_cd_s: float = 0.0) -> Dictionary:
	var h := r_eci.length() - Orbit.RE
	var rho := atmosphere.density(h)
	var out := {"a_eci": Vec3d.new(), "torque_body": Vector3.ZERO, "q_dyn": 0.0, "heating": 0.0, "rho": rho,
		"lift": false, "alpha_deg": 0.0, "lift_to_drag": 0.0, "lift_dir_body": Vector3.ZERO}
	if rho <= 0.0:
		return out
	var vr := v_rel(r_eci, v_eci)
	var speed := vr.length()
	if speed < 1e-3:
		return out
	var q := 0.5 * rho * speed * speed
	var s := float(cfg["reference_area_m2"])
	var vhat := vr.mul(1.0 / speed)
	out["q_dyn"] = q
	out["heating"] = sqrt(rho) * speed * speed * speed
	if chute_cd_s > 0.0:
		# Under a canopy: drag area only, along the relative wind.
		var drag_area := float(cfg["cd_hypersonic"]) * s + chute_cd_s
		out["a_eci"] = vhat.mul(-q * drag_area / mass)
		return out
	var trim: Dictionary = cfg["trim"]
	var s_b: Vector3 = (body_from_eci * vhat.to_v3()).normalized()   # direction of motion, body frame
	var axial := Vector3(1, 0, 0) * (-q * s * float(trim["c_axial"]) * s_b.x)
	var lateral := s_b - Vector3(s_b.x, 0.0, 0.0)
	var normal := lateral * (-q * s * float(trim["c_normal_per_rad"]))
	var f_body := axial + normal
	var cp := Vector3(float(trim["cp_station_m"]), 0.0, 0.0)
	var d := float(trim["reference_length_m"])
	var damping := Vector3(0.0, omega_body.y, omega_body.z) * (-q * s * d * float(trim["cmq_per_rad_s"]))
	out["torque_body"] = (cp - cg).cross(f_body) + damping
	var eci_from_body := body_from_eci.transposed()
	out["a_eci"] = Vec3d.from_v3(eci_from_body * f_body / mass)
	# Diagnostics: angle of attack from the heat-shield-forward axis, and the
	# lift (component of the body force normal to the relative wind).
	out["alpha_deg"] = rad_to_deg(acos(clampf(-s_b.x, -1.0, 1.0)))
	var along := f_body.dot(s_b)
	var lift_vec := f_body - s_b * along
	if lift_vec.length() > 1e-9 and absf(along) > 1e-9:
		out["lift"] = true
		out["lift_to_drag"] = lift_vec.length() / absf(along)
		out["lift_dir_body"] = lift_vec.normalized()
	return out


## Static angle of attack (degrees) at which the pitch moment about [param cg]
## vanishes for a heat-shield-forward attitude in the plane of the CG offset,
## from the same coefficients the dynamics use (analytic check for tests).
func trim_alpha_deg(cg: Vector3) -> float:
	var trim: Dictionary = cfg["trim"]
	var dx := float(trim["cp_station_m"]) - cg.x
	var k := float(trim["c_axial"]) * absf(cg.z) / (float(trim["c_normal_per_rad"]) * dx)
	return rad_to_deg(asin(clampf(k, -1.0, 1.0)))
