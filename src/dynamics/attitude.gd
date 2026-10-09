## Rigid-body attitude dynamics (PHYSICS.md §2). q is the rotation taking
## body-frame vectors to ECI; omega is the body rate vector in rad/s.
class_name Attitude
extends RefCounted

var q: Quaternion = Quaternion.IDENTITY   ## eci_from_body
var omega: Vector3 = Vector3.ZERO         ## body rates, rad/s (about X roll, Y pitch, Z yaw)
var inertia: Vector3 = Vector3(2000.0, 8000.0, 8000.0)  ## principal, kg·m² [estimated]


## Advance by dt with body torque [param torque_body] (N·m). Semi-implicit
## Euler on the rates, exact rotation for the kinematics.
func step(dt: float, torque_body: Vector3 = Vector3.ZERO) -> void:
	var total_torque := torque_body
	var fault_p := float(Bus.get_value("ctl.fault.uncommanded_torque_pitch", 0.0))
	var fault_y := float(Bus.get_value("ctl.fault.uncommanded_torque_yaw", 0.0))
	var fault_r := float(Bus.get_value("ctl.fault.uncommanded_torque_roll", 0.0))
	total_torque += Vector3(fault_r, fault_p, fault_y)

	var i_w := Vector3(inertia.x * omega.x, inertia.y * omega.y, inertia.z * omega.z)
	var gyro := omega.cross(i_w)
	var alpha := Vector3(
		(total_torque.x - gyro.x) / inertia.x,
		(total_torque.y - gyro.y) / inertia.y,
		(total_torque.z - gyro.z) / inertia.z)
	omega += alpha * dt
	var w := omega.length()
	if w > 1e-12:
		q = (q * Quaternion(omega / w, w * dt)).normalized()


func body_from_eci() -> Basis:
	return Basis(q).inverse()


func eci_from_body() -> Basis:
	return Basis(q)


## Align the body with a reference basis whose columns are body axes in ECI.
func align_to(basis_eci_from_body: Basis) -> void:
	q = basis_eci_from_body.orthonormalized().get_rotation_quaternion()
