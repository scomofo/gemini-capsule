## Reference frames and time conversions (see PHYSICS.md §1).
##
## Frames:
##   ECI  - Earth-centred inertial, J2000 equator/equinox. Propagation state.
##   ECEF - Earth-fixed, rotated from ECI by GMST about +Z.
##   LVLH - +Z toward nadir, +X along velocity (in-plane), +Y = Z × X.
##   Body - Gemini axes: +X out the nose (the crew's line of sight), +Z the
##          crew's "down" (away from the hatches), +Y completes right-hand
##          (toward the pilot's seat). Sign convention to be confirmed
##          against FAM §7; see PHYSICS.md §1.
##   Godot - engine axes: -Z forward, +Y up, +X right.
##
## All functions name the frame of every vector in the parameter name.
class_name Frames
extends RefCounted

## Earth rotation rate, rad/s (WGS84).
const EARTH_ROTATION_RATE: float = 7.2921150e-5
const J2000_JD: float = 2451545.0

## Rotation taking Gemini body axes to Godot cabin axes: body +X (nose) →
## Godot -Z, body +Y (right) → Godot +X, body +Z (crew down) → Godot -Y.
static var BODY_TO_GODOT: Basis = Basis(
	Vector3(0, 0, -1),  # body X expressed in Godot
	Vector3(1, 0, 0),   # body Y
	Vector3(0, -1, 0)   # body Z
)


## Greenwich Mean Sidereal Time in radians for a UTC Julian Date.
## IAU 1982 formula; ~0.1 arcsec accuracy, far beyond what is needed.
static func gmst_rad(jd_utc: float) -> float:
	var t := (jd_utc - J2000_JD) / 36525.0
	var gmst_s := 67310.54841 + (876600.0 * 3600.0 + 8640184.812866) * t \
		+ 0.093104 * t * t - 6.2e-6 * t * t * t
	var gmst := fmod(gmst_s, 86400.0) * (TAU / 86400.0)
	if gmst < 0.0:
		gmst += TAU
	return gmst


## Basis rotating an ECI vector into ECEF.
static func eci_to_ecef_basis(jd_utc: float) -> Basis:
	return Basis(Vector3.BACK, -gmst_rad(jd_utc))  # Vector3.BACK = +Z


static func eci_to_ecef(v_eci: Vector3, jd_utc: float) -> Vector3:
	return eci_to_ecef_basis(jd_utc) * v_eci


static func ecef_to_eci(v_ecef: Vector3, jd_utc: float) -> Vector3:
	return eci_to_ecef_basis(jd_utc).inverse() * v_ecef


## Geodetic latitude, longitude (rad) and altitude (m) from an ECEF position,
## using the WGS84 ellipsoid (Bowring's iterative method).
static func ecef_to_geodetic(r_ecef: Vector3) -> Dictionary:
	var a := 6378137.0
	var f := 1.0 / 298.257223563
	var b := a * (1.0 - f)
	var e2 := f * (2.0 - f)
	var p := sqrt(r_ecef.x * r_ecef.x + r_ecef.y * r_ecef.y)
	var lon := atan2(r_ecef.y, r_ecef.x)
	var lat := atan2(r_ecef.z, p * (1.0 - e2))
	var h := 0.0
	for _i in range(5):
		var sin_lat := sin(lat)
		var n := a / sqrt(1.0 - e2 * sin_lat * sin_lat)
		# Two equivalent height formulas; pick the numerically stable one.
		if absf(lat) < PI / 4.0:
			h = p / cos(lat) - n
		else:
			h = r_ecef.z / sin_lat - n * (1.0 - e2)
		lat = atan2(r_ecef.z, p * (1.0 - e2 * n / (n + h)))
	return {"lat": lat, "lon": lon, "alt": h, "b": b}


## Basis whose columns are the LVLH axes expressed in ECI. Multiplying an
## LVLH vector by it gives the ECI vector.
static func lvlh_basis_in_eci(r_eci: Vector3, v_eci: Vector3) -> Basis:
	var z := -r_eci.normalized()                 # nadir
	var y := z.cross(v_eci)                      # -orbit normal
	if y.length_squared() < 1e-12:
		# No along-track direction (zero or radial velocity): take east, the
		# direction the ground moves, so the frame stays orthonormal instead
		# of collapsing to a basis that cannot be cast to a rotation.
		y = z.cross(Vector3(0, 0, 1).cross(r_eci.normalized()))
		if y.length_squared() < 1e-12:
			y = Vector3(0, 1, 0)   # over a pole: any horizontal axis
	y = y.normalized()
	var x := y.cross(z).normalized()             # along-track
	return Basis(x, y, z)


static func eci_to_lvlh(v_eci: Vector3, r_ref_eci: Vector3, v_ref_eci: Vector3) -> Vector3:
	return lvlh_basis_in_eci(r_ref_eci, v_ref_eci).inverse() * v_eci


static func lvlh_to_eci(v_lvlh: Vector3, r_ref_eci: Vector3, v_ref_eci: Vector3) -> Vector3:
	return lvlh_basis_in_eci(r_ref_eci, v_ref_eci) * v_lvlh


static func body_to_godot(v_body: Vector3) -> Vector3:
	return BODY_TO_GODOT * v_body


static func godot_to_body(v_godot: Vector3) -> Vector3:
	return BODY_TO_GODOT.inverse() * v_godot


## Julian Date from a UTC calendar date/time (Fliegel & Van Flandern).
static func julian_date(year: int, month: int, day: int, hour: int = 0, minute: int = 0, second: float = 0.0) -> float:
	@warning_ignore("integer_division")
	var jdn := (1461 * (year + 4800 + (month - 14) / 12)) / 4 \
		+ (367 * (month - 2 - 12 * ((month - 14) / 12))) / 12 \
		- (3 * ((year + 4900 + (month - 14) / 12) / 100)) / 4 + day - 32075
	return float(jdn) - 0.5 + (hour + minute / 60.0 + second / 3600.0) / 24.0
