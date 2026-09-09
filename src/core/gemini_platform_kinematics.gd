## Gemini inertial-platform gimbal kinematics.
##
## The three normal reported angles are gimbal 1 pitch (theta), gimbal 3 yaw
## (psi), and gimbal 4 outer roll (phi).  The four-gimbal hardware also has
## gimbal 2 inner roll; the outer-roll servo keeps the required relationship
## through the yaw quadrants, so the normal attitude triplet is not Godot's
## default Euler convention.
##
## IBM's Gemini ascent-guidance derivation gives the body-rate equations
##
##   p = phi_dot + theta_dot * sin(psi)
##   q = psi_dot * sin(phi) + theta_dot * cos(phi) * cos(psi)
##   r = psi_dot * cos(phi) - theta_dot * sin(phi) * cos(psi)
##
## Those equations are exactly the body rates produced by the rotation
## product R = Ry(theta) * Rz(psi) * Rx(phi).  This class keeps that sourced
## sequence explicit instead of passing the report triplet through a generic
## Euler-angle API.
class_name GeminiPlatformKinematics
extends RefCounted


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


## Compose the Gemini gimbal attitude with a platform/reference frame whose
## columns are expressed in ECI (for example an aligned LVLH/BEF frame).
## The result's columns are the Gemini body axes expressed in ECI.
static func body_basis_in_eci(reference_basis_in_eci: Basis, pitch_deg: float, yaw_deg: float, outer_roll_deg: float) -> Basis:
	return reference_basis_in_eci * body_basis_in_platform_deg(pitch_deg, yaw_deg, outer_roll_deg)


## Source equation E-18: body angular rates [p,q,r] from the rates of the
## three reported gimbals. Angles are radians and rates radians/second.
static func body_rates_from_reported_gimbal_rates(
		pitch_rad: float,
		yaw_rad: float,
		outer_roll_rad: float,
		pitch_rate_rad_s: float,
		yaw_rate_rad_s: float,
		outer_roll_rate_rad_s: float) -> Vector3:
	# pitch_rad does not appear explicitly in this Euler-rate Jacobian; it is
	# retained in the signature because it is part of the reported attitude
	# state and makes call sites unambiguous.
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
