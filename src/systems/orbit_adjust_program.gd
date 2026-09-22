## Functional reconstruction of the ASC orbit-velocity-adjust task described
## in GeminiAscentAppendixE, pp. E-15/E-16. Exact two-body energy replaces the
## early math-flow's local sensitivity expansion (A246/A247); this is NOT the
## flown MF-3 instruction program. See docs/COMPUTER_PROGRAMS.md.
extends RefCounted

const SAMPLE_PERIOD_S := 0.5
const POST_SECO_DELAY_S := 20.0
const RESULT_FIELDS := ["perigee_alt_m", "apogee_alt_m", "dv_perigee_mps", "dv_apogee_mps"]
const STATUSES := ["VALID", "NAV_UNAVAILABLE", "INVALID_TARGET", "UNBOUND_ORBIT", "EARTH_INTERSECTION", "TARGET_OUT_OF_REACH"]


static func result(status: String) -> Dictionary:
	return {"status": status, "perigee_alt_m": 0.0, "apogee_alt_m": 0.0,
		"dv_perigee_mps": 0.0, "dv_apogee_mps": 0.0}


static func _finite_vector(value: Variant) -> bool:
	if not value is Array or value.size() != 3:
		return false
	for component in value:
		if not (component is float or component is int) or not is_finite(float(component)):
			return false
	return true


## Outputs are independent tangential burns at the CURRENT orbit's apsides,
## not body-axis velocity components and not commands to fire OAMS. Recompute
## after a maneuver before using the second result. Positive adds speed.
static func solve(position_m: Variant, velocity_mps: Variant, target_perigee_m: float, target_apogee_m: float) -> Dictionary:
	if not _finite_vector(position_m) or not _finite_vector(velocity_mps):
		return result("NAV_UNAVAILABLE")
	if not is_finite(target_perigee_m) or not is_finite(target_apogee_m) \
			or target_perigee_m <= 0.0 or target_apogee_m < target_perigee_m:
		return result("INVALID_TARGET")
	var r := Vec3d.new(position_m[0], position_m[1], position_m[2])
	var v := Vec3d.new(velocity_mps[0], velocity_mps[1], velocity_mps[2])
	var radius := r.length()
	var speed_squared := v.dot(v)
	if not is_finite(radius) or not is_finite(speed_squared) or radius <= Orbit.RE:
		return result("NAV_UNAVAILABLE")
	var energy := speed_squared / 2.0 - Orbit.MU / radius
	if energy >= 0.0:
		return result("UNBOUND_ORBIT")
	var h := r.cross(v)
	var h_squared := h.dot(h)
	if not is_finite(h_squared) or h_squared <= 0.0:
		return result("EARTH_INTERSECTION")
	# The eccentricity vector is stable near a circular orbit; 1 + 2Eh²/μ²
	# would lose small eccentricities through cancellation.
	var eccentricity := v.cross(h).mul(1.0 / Orbit.MU).sub(r.mul(1.0 / radius)).length()
	var semimajor := -Orbit.MU / (2.0 * energy)
	var perigee := h_squared / (Orbit.MU * (1.0 + eccentricity))
	var apogee := maxf(semimajor * (1.0 + eccentricity), perigee)
	if not is_finite(apogee) or perigee <= Orbit.RE:
		return result("EARTH_INTERSECTION")
	var target_perigee := Orbit.RE + target_perigee_m
	var target_apogee := Orbit.RE + target_apogee_m
	# A tangential burn cannot put the opposite apsis on the wrong side of
	# the burn point. Do not display a plausible-looking correction there.
	if target_apogee < perigee - 1e-6 or target_perigee > apogee + 1e-6:
		return result("TARGET_OUT_OF_REACH")
	var angular_momentum := sqrt(h_squared)
	var out := result("VALID")
	out.perigee_alt_m = perigee - Orbit.RE
	out.apogee_alt_m = apogee - Orbit.RE
	out.dv_perigee_mps = sqrt(2.0 * Orbit.MU * target_apogee / (perigee * (perigee + target_apogee))) - angular_momentum / perigee
	out.dv_apogee_mps = sqrt(2.0 * Orbit.MU * target_perigee / (apogee * (apogee + target_perigee))) - angular_momentum / apogee
	for key in RESULT_FIELDS:
		if not is_finite(float(out[key])):
			return result("NAV_UNAVAILABLE")
	return out
