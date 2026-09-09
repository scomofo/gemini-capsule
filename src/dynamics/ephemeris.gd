## Low-precision Sun and Moon directions in ECI (J2000 equatorial), good to
## ~0.01° (Sun, Astronomical Almanac formula) and ~1° (Moon, truncated
## Meeus). Enough for lighting, horizon sensors and the FDAI; not for
## navigation.
class_name Ephemeris
extends RefCounted


static func _obliquity(n: float) -> float:
	return deg_to_rad(23.439 - 0.0000004 * n)


## Unit vector from Earth toward the Sun, ECI.
static func sun_direction(jd: float) -> Vector3:
	var n := jd - 2451545.0
	var L := fposmod(280.460 + 0.9856474 * n, 360.0)
	var g := deg_to_rad(fposmod(357.528 + 0.9856003 * n, 360.0))
	var lam := deg_to_rad(L + 1.915 * sin(g) + 0.020 * sin(2.0 * g))
	var eps := _obliquity(n)
	return Vector3(cos(lam), cos(eps) * sin(lam), sin(eps) * sin(lam)).normalized()


## Unit vector from Earth toward the Moon, ECI, and distance in metres.
static func moon(jd: float) -> Dictionary:
	var T := (jd - 2451545.0) / 36525.0
	var Lp := deg_to_rad(fposmod(218.316 + 481267.881 * T, 360.0))   # mean longitude
	var D := deg_to_rad(fposmod(297.850 + 445267.112 * T, 360.0))    # mean elongation
	var M := deg_to_rad(fposmod(357.529 + 35999.050 * T, 360.0))     # Sun mean anomaly
	var Mp := deg_to_rad(fposmod(134.963 + 477198.868 * T, 360.0))   # Moon mean anomaly
	var F := deg_to_rad(fposmod(93.272 + 483202.018 * T, 360.0))     # argument of latitude
	var lon := Lp + deg_to_rad(6.289 * sin(Mp) - 1.274 * sin(Mp - 2.0 * D) + 0.658 * sin(2.0 * D) \
		- 0.186 * sin(M) - 0.059 * sin(2.0 * Mp - 2.0 * D) - 0.057 * sin(Mp - 2.0 * D + M))
	var lat := deg_to_rad(5.128 * sin(F) + 0.281 * sin(Mp + F) - 0.278 * sin(F - Mp) - 0.173 * sin(F - 2.0 * D))
	var dist := 385001e3 - 20905e3 * cos(Mp) - 3699e3 * cos(2.0 * D - Mp) - 2956e3 * cos(2.0 * D)
	var eps := _obliquity(jd - 2451545.0)
	var ecl := Vector3(cos(lat) * cos(lon), cos(lat) * sin(lon), sin(lat))
	var eq := Vector3(ecl.x, cos(eps) * ecl.y - sin(eps) * ecl.z, sin(eps) * ecl.y + cos(eps) * ecl.z)
	return {"dir": eq.normalized(), "distance": dist}
