## Gemini inertial-platform gimbal kinematics.
##
## The three normal reported angles are gimbal 1 pitch (theta), gimbal 3 yaw
## (psi), and gimbal 4 outer roll (phi). The four-gimbal hardware also has
## gimbal 2 inner roll; the outer-roll servo keeps the required relationship
## through the yaw quadrants, so the normal attitude triplet is not Godot's
## default Euler convention.
##
## IBM's Gemini guidance derivation gives the body-rate equations
##
##   p = phi_dot + theta_dot * sin(psi)
##   q = psi_dot * sin(phi) + theta_dot * cos(phi) * cos(psi)
##   r = psi_dot * cos(phi) - theta_dot * sin(phi) * cos(psi)
##
## Those equations are exactly the body rates produced by the rotation
## product R = Ry(theta) * Rz(psi) * Rx(phi). This class keeps that sourced
## sequence explicit instead of passing the report triplet through a generic
## Euler-angle API.
class_name GeminiPlatformKinematics
extends RefCounted

## Gemini IV Mission Report orbital-phase platform data. The first BEF fine
## alignment ended at about 00:20:00 GET; the platform then remained in ORB
## RATE during the first-revolution station-keeping period. Postflight analysis
## gives the platform orbital-rate bias as 246.4 deg/hr. ORB RATE is inertially
## free in roll/yaw and torques the pitch gyro pitch-down at the preset rate.
const GEMINI_IV_FIRST_BEF_ALIGNMENT_END_GET_S: float = 1200.0
const GEMINI_IV_ORBIT_RATE_BIAS_DEG_HR: float = 246.4


## Columns are Gemini body axes expressed in the platform/reference frame.
## Positive angles follow the spacecraft convention: pitch up, yaw right,
## roll right. GeminiFrame is +X nose, +Y starboard, +Z crew-down, so these
## are right-handed +Y, +Z and +X rotations respectively.
static func body_basis_in_platform(pitch_rad: float, yaw_rad: float, outer_roll_rad: float) -> Basis:
	return Basis(Vector3(0.0, 1.0, 0.0), pitch_rad) \
		* Basis(Vector3(0.0, 0.0, 1.0), yaw_rad) \
		* Basis(Vector3(1.0, 0.0, 0.0), outer_roll_rad)


static func body_basis_in_platform_deg(pitch_deg: float, yaw_deg: float, outer_roll_deg: float) -> Basis:
	return body_basis_in_platform(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), deg_to_rad(outer_roll_deg))


## BEF is the same physical body orientation for the two source-equivalent
## cage triplets (0,180,0) and (180,0,180): nose retrograde while crew-down
## remains toward nadir. The first representation is the canonical one here.
static func bef_body_basis_in_platform() -> Basis:
	return body_basis_in_platform_deg(0.0, 180.0, 0.0)


## Propagate the Gemini IV aligned platform reference after the first BEF
## alignment. [anchor_reference_basis_in_eci] is the local-horizontal/orbit-
## plane platform reference at alignment completion (the simulator's LVLH
## basis at that epoch). ORB RATE rotates that reference pitch-down about its
## +Y axis at the fixed platform bias while roll and yaw remain inertially free.
static func gemini4_orbit_rate_reference_basis_in_eci(
		anchor_reference_basis_in_eci: Basis,
		get_s: float,
		orbit_rate_bias_deg_hr: float = GEMINI_IV_ORBIT_RATE_BIAS_DEG_HR) -> Basis:
	var elapsed_s := get_s - GEMINI_IV_FIRST_BEF_ALIGNMENT_END_GET_S
	assert(elapsed_s >= -1.0e-6, "Gemini IV first-alignment ORB RATE reference is only valid at/after 00:20:00 GET")
	var pitch_down_rad := deg_to_rad(-orbit_rate_bias_deg_hr * elapsed_s / 3600.0)
	return anchor_reference_basis_in_eci * Basis(Vector3(0.0, 1.0, 0.0), pitch_down_rad)


## Compose the Gemini gimbal attitude with a platform/reference frame whose
## columns are expressed in ECI. The result's columns are Gemini body axes in
## ECI.
static func body_basis_in_eci(reference_basis_in_eci: Basis, pitch_deg: float, yaw_deg: float, outer_roll_deg: float) -> Basis:
	return reference_basis_in_eci * body_basis_in_platform_deg(pitch_deg, yaw_deg, outer_roll_deg)


## Convenience path for Gemini IV Table 4-IV rows after the first BEF
## alignment. The caller supplies the platform/LVLH reference basis at
## 00:20:00 GET so orbital propagation remains separated from mission data.
static func gemini4_stationkeeping_body_basis_in_eci(
		anchor_reference_basis_in_eci: Basis,
		get_s: float,
		pitch_deg: float,
		yaw_deg: float,
		outer_roll_deg: float) -> Basis:
	var reference := gemini4_orbit_rate_reference_basis_in_eci(anchor_reference_basis_in_eci, get_s)
	return body_basis_in_eci(reference, pitch_deg, yaw_deg, outer_roll_deg)


## Source equation E-18: body angular rates [p,q,r] from the rates of the
## three reported gimbals. Angles are radians and rates radians/second.
static func body_rates_from_reported_gimbal_rates(
		pitch_rad: float,
		yaw_rad: float,
		outer_roll_rad: float,
		pitch_rate_rad_s: float,
		yaw_rate_rad_s: float,
		outer_roll_rate_rad_s: float) -> Vector3:
	@warning_ignore("unused_parameter")
	var _pitch := pitch_rad
	var sy := sin(yaw_rad)
	var cy := cos(yaw_rad)
	var sr := sin(outer_roll_rad)
	var cr := cos(outer_roll_rad)
	var p := outer_roll_rate_rad_s + pitch_rate_rad_s * sy
	var q := yaw_rate_rad_s * sr + pitch_rate_rad_s * cr * cy
	var r := yaw_rate_rad_s * cr - pitch_rate_rad_s * sr * cy
	return Vector3(p, q, r)


## Inverse of the source E-18 Jacobian for the reported three-angle set.
## The reported-angle parameterisation is singular when cos(yaw) = 0 even
## though Gemini's physical fourth gimbal prevents hardware gimbal lock.
static func reported_gimbal_rates_from_body_rates(
		yaw_rad: float,
		outer_roll_rad: float,
		body_rates_rad_s: Vector3) -> Vector3:
	var cy := cos(yaw_rad)
	assert(absf(cy) > 1.0e-6, "reported Gemini gimbal-rate inverse is singular at yaw = +/-90 deg")
	var sy := sin(yaw_rad)
	var sr := sin(outer_roll_rad)
	var cr := cos(outer_roll_rad)
	var pitch_rate := (body_rates_rad_s.y * cr - body_rates_rad_s.z * sr) / cy
	var yaw_rate := body_rates_rad_s.y * sr + body_rates_rad_s.z * cr
	var roll_rate := body_rates_rad_s.x - pitch_rate * sy
	return Vector3(pitch_rate, yaw_rate, roll_rate)
