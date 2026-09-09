## PHYSICS.md 3.4: the mission-report CG offset trims the blunt body and the
## lift follows from the trim; nothing prescribes L/D.
extends GutTest

var _aero: Aero
var _cg: Vector3


func before_each() -> void:
	_aero = Aero.load_default()
	var m := MassProperties.load_default()
	var ref: Dictionary = m.data["configurations"]["reentry"]["reference"]
	_cg = m.compute("reentry", ref["propellant_kg"])["cg"]


## Body-frame evaluation at 60 km, 7 km/s with the heat shield leading and
## the nose tilted by [param alpha_deg] toward body +Z (the crew's feet);
## a rotation about body +Y by -alpha does that (R_y(+a) takes +X toward -Z).
func _at(alpha_deg: float, cg: Vector3) -> Dictionary:
	var r := Vec3d.new(Orbit.RE + 60000.0, 0.0, 0.0)
	var v := Vec3d.new(0.0, 7000.0, 0.0)
	# Body +X (nose) trailing the velocity: x_b = -vhat, rotated by alpha about y_b.
	var x_b := Vector3(0, -1, 0)
	var z_b := Vector3(1, 0, 0)   # crew-down toward Earth here (arbitrary)
	var y_b := z_b.cross(x_b)
	var eci_from_body := Basis(x_b, y_b, z_b).rotated(y_b, -deg_to_rad(alpha_deg))
	return _aero.accelerations(r, v, 2143.0, eci_from_body.transposed(), cg)


func test_reported_offset_trims_near_ten_degrees() -> void:
	assert_almost_eq(_cg.z, Units.inch_to_m(1.58), 1e-4, "MR 5.1 offset toward the feet")
	var alpha := _aero.trim_alpha_deg(_cg)
	gut.p("analytic trim %.1f deg at the re-entry CG" % alpha)
	assert_almost_eq(alpha, 10.0, 1.0, "MR 5.1: about 10 deg during maximum heating")
	# The moment vanishes there and is restoring on either side.
	var at_trim := _at(alpha, _cg)
	var below := _at(alpha - 5.0, _cg)
	var above := _at(alpha + 5.0, _cg)
	assert_almost_eq((at_trim["torque_body"] as Vector3).y / (below["torque_body"] as Vector3).length(), 0.0, 0.05, "no moment at trim")
	assert_lt((below["torque_body"] as Vector3).y * (above["torque_body"] as Vector3).y, 0.0, "moment changes sign through trim")
	assert_almost_eq(at_trim["alpha_deg"], alpha, 0.1)


func test_lift_follows_from_trim_toward_the_heavy_side() -> void:
	var alpha := _aero.trim_alpha_deg(_cg)
	var t := _at(alpha, _cg)
	assert_true(t["lift"])
	var ld: float = t["lift_to_drag"]
	gut.p("L/D at trim %.3f (derived from the estimated cp and coefficients)" % ld)
	assert_between(ld, 0.08, 0.25, "of the order of the Gemini value with estimated coefficients")
	var l: Vector3 = t["lift_dir_body"]
	assert_gt(l.z, 0.9, "lift toward +Z, the CG-offset (feet) side")


func test_no_offset_no_trim_no_lift() -> void:
	var cg0 := Vector3(_cg.x, 0.0, 0.0)
	assert_almost_eq(_aero.trim_alpha_deg(cg0), 0.0, 1e-9)
	var t := _at(0.0, cg0)
	assert_false(t["lift"])
	assert_almost_eq((t["torque_body"] as Vector3).length(), 0.0, 1e-6)
	# Pushed off-axis it is restored (statically stable): the nose tilted
	# toward +Z was a -5 deg rotation about +Y, so the restoring moment is +Y.
	var t5 := _at(5.0, cg0)
	assert_gt((t5["torque_body"] as Vector3).y, 0.0, "nose-toward-feet displacement gives a nose-back moment")


func test_canopy_suppresses_body_lift_and_moment() -> void:
	var t := _at(_aero.trim_alpha_deg(_cg), _cg)
	var r := Vec3d.new(Orbit.RE + 3000.0, 0.0, 0.0)
	var v := Vec3d.new(0.0, 10.0, -9.0)
	var under := _aero.accelerations(r, v, 2000.0, Basis.IDENTITY, _cg, Vector3.ZERO, 386.0)
	assert_false(under["lift"])
	assert_almost_eq((under["torque_body"] as Vector3).length(), 0.0, 1e-9)
	assert_gt((under["a_eci"] as Vec3d).length(), 5.0, "canopy drag decelerates the module")
	assert_true(t["lift"])
