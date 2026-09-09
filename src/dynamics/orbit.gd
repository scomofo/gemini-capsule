## Orbital mechanics: gravity with J2, RK4 propagation in double precision,
## classical element conversions, and an analytic Kepler propagator used as
## the reference in tests (PHYSICS.md §2, §3.1, §6).
class_name Orbit
extends RefCounted

const MU: float = 3.986004418e14      ## m³/s²
const J2: float = 1.08262668e-3
const RE: float = 6378137.0           ## m, equatorial

var r: Vec3d = Vec3d.new()            ## ECI position, m
var v: Vec3d = Vec3d.new()            ## ECI velocity, m/s
var use_j2: bool = true


## Gravitational acceleration at [param pos], point mass plus J2 zonal term.
static func gravity(pos: Vec3d, with_j2: bool = true) -> Vec3d:
	var rn := pos.length()
	var r2 := rn * rn
	var a := pos.mul(-MU / (r2 * rn))
	if with_j2:
		var k := 1.5 * J2 * MU * RE * RE / (r2 * r2 * rn)
		var z2r2 := 5.0 * pos.z * pos.z / r2
		a = a.add(Vec3d.new(k * pos.x * (z2r2 - 1.0), k * pos.y * (z2r2 - 1.0), k * pos.z * (z2r2 - 3.0)))
	return a


## Advance the state by [param dt] seconds with one RK4 step. [param a_ext]
## is an additional ECI acceleration held constant over the step (thrust).
func step(dt: float, a_ext: Vec3d = Vec3d.new()) -> void:
	var k1v := gravity(r, use_j2).add(a_ext)
	var k1r := v
	var r2 := r.add(k1r.mul(dt / 2.0))
	var v2 := v.add(k1v.mul(dt / 2.0))
	var k2v := gravity(r2, use_j2).add(a_ext)
	var k2r := v2
	var r3 := r.add(k2r.mul(dt / 2.0))
	var v3 := v.add(k2v.mul(dt / 2.0))
	var k3v := gravity(r3, use_j2).add(a_ext)
	var k3r := v3
	var r4 := r.add(k3r.mul(dt))
	var v4 := v.add(k3v.mul(dt))
	var k4v := gravity(r4, use_j2).add(a_ext)
	var k4r := v4
	r = r.add(k1r.add(k2r.mul(2.0)).add(k3r.mul(2.0)).add(k4r).mul(dt / 6.0))
	v = v.add(k1v.add(k2v.mul(2.0)).add(k3v.mul(2.0)).add(k4v).mul(dt / 6.0))


## Propagate for [param total] seconds using sub-steps no larger than
## [param max_dt].
func propagate(total: float, max_dt: float, a_ext: Vec3d = Vec3d.new()) -> void:
	var n := int(ceil(total / max_dt))
	var dt := total / n
	for _i in range(n):
		step(dt, a_ext)


func altitude() -> float:
	return r.length() - RE


func period() -> float:
	var a: float = elements()["a"]
	return TAU * sqrt(a * a * a / MU)


## Classical elements: a (m), e, i, raan, argp, nu (rad).
func elements() -> Dictionary:
	return state_to_elements(r, v)


static func state_to_elements(pos: Vec3d, vel: Vec3d) -> Dictionary:
	var rn := pos.length()
	var vn := vel.length()
	var h := pos.cross(vel)
	var hn := h.length()
	var n_vec := Vec3d.new(0, 0, 1).cross(h)
	var nn := n_vec.length()
	var e_vec := vel.cross(h).mul(1.0 / MU).sub(pos.mul(1.0 / rn))
	var e := e_vec.length()
	var energy := vn * vn / 2.0 - MU / rn
	var a := -MU / (2.0 * energy)
	var i := acos(clampf(h.z / hn, -1.0, 1.0))
	var raan := 0.0
	if nn > 1e-10:
		raan = acos(clampf(n_vec.x / nn, -1.0, 1.0))
		if n_vec.y < 0.0:
			raan = TAU - raan
	var argp := 0.0
	if nn > 1e-10 and e > 1e-10:
		argp = acos(clampf(n_vec.dot(e_vec) / (nn * e), -1.0, 1.0))
		if e_vec.z < 0.0:
			argp = TAU - argp
	var nu := 0.0
	if e > 1e-10:
		nu = acos(clampf(e_vec.dot(pos) / (e * rn), -1.0, 1.0))
		if pos.dot(vel) < 0.0:
			nu = TAU - nu
	else:
		# Circular: measure from the ascending node.
		nu = acos(clampf(n_vec.dot(pos) / (nn * rn), -1.0, 1.0)) if nn > 1e-10 else atan2(pos.y, pos.x)
		if pos.z < 0.0:
			nu = TAU - nu
	return {"a": a, "e": e, "i": i, "raan": raan, "argp": argp, "nu": nu}


## Position and velocity from classical elements. Returns {"r", "v"}.
static func elements_to_state(a: float, e: float, i: float, raan: float, argp: float, nu: float) -> Dictionary:
	var p := a * (1.0 - e * e)
	var rn := p / (1.0 + e * cos(nu))
	var r_pf := Vec3d.new(rn * cos(nu), rn * sin(nu), 0.0)
	var f := sqrt(MU / p)
	var v_pf := Vec3d.new(-f * sin(nu), f * (e + cos(nu)), 0.0)
	var rot := Basis(Vector3(0, 0, 1), raan) * Basis(Vector3(1, 0, 0), i) * Basis(Vector3(0, 0, 1), argp)
	return {"r": _rotate_d(r_pf, raan, i, argp), "v": _rotate_d(v_pf, raan, i, argp), "_rot": rot}


## Perifocal → ECI rotation done in doubles (3-1-3 Euler).
static func _rotate_d(p: Vec3d, raan: float, i: float, argp: float) -> Vec3d:
	var cO := cos(raan); var sO := sin(raan)
	var ci := cos(i);    var si := sin(i)
	var cw := cos(argp); var sw := sin(argp)
	var x := (cO * cw - sO * sw * ci) * p.x + (-cO * sw - sO * cw * ci) * p.y
	var y := (sO * cw + cO * sw * ci) * p.x + (-sO * sw + cO * cw * ci) * p.y
	var z := (sw * si) * p.x + (cw * si) * p.y
	return Vec3d.new(x, y, z)


## Analytic two-body propagation of elements by [param dt] seconds.
static func kepler_propagate(el: Dictionary, dt: float) -> Dictionary:
	var a: float = el["a"]
	var e: float = el["e"]
	var n := sqrt(MU / (a * a * a))
	var nu0: float = el["nu"]
	var E0 := 2.0 * atan2(sqrt(1.0 - e) * sin(nu0 / 2.0), sqrt(1.0 + e) * cos(nu0 / 2.0))
	var M := E0 - e * sin(E0) + n * dt
	var E := M
	for _k in range(30):
		var dE := (E - e * sin(E) - M) / (1.0 - e * cos(E))
		E -= dE
		if absf(dE) < 1e-14:
			break
	var nu := 2.0 * atan2(sqrt(1.0 + e) * sin(E / 2.0), sqrt(1.0 - e) * cos(E / 2.0))
	var out := el.duplicate()
	out["nu"] = fposmod(nu, TAU)
	return out


## Secular J2 nodal regression rate, rad/s (analytic).
static func j2_raan_rate(a: float, e: float, i: float) -> float:
	var p := a * (1.0 - e * e)
	var n := sqrt(MU / (a * a * a))
	return -1.5 * n * J2 * (RE / p) * (RE / p) * cos(i)


## Set state from perigee/apogee altitudes (m) and angles (rad).
func set_from_apsides(hp: float, ha: float, i: float, raan: float, argp: float, nu: float) -> void:
	var rp := RE + hp
	var ra := RE + ha
	var a := (rp + ra) / 2.0
	var e := (ra - rp) / (ra + rp)
	var s := elements_to_state(a, e, i, raan, argp, nu)
	r = s["r"]
	v = s["v"]
