extends GutTest


func test_julian_date_j2000() -> void:
	assert_almost_eq(Frames.julian_date(2000, 1, 1, 12, 0, 0.0), 2451545.0, 1e-9)


func test_julian_date_gemini_iv_liftoff() -> void:
	# 1965-06-03 15:15:59 UTC
	var jd := Frames.julian_date(1965, 6, 3, 15, 15, 59.0)
	assert_almost_eq(jd, 2438915.136099537, 1e-6)


func test_gmst_at_j2000_epoch() -> void:
	# GMST at 2000-01-01 12:00 UTC is 18h 41m 50.55s = 280.46°
	var deg := rad_to_deg(Frames.gmst_rad(2451545.0))
	assert_almost_eq(deg, 280.46062, 1e-3)


func test_gmst_advances_one_sidereal_rotation_per_day() -> void:
	var g0 := Frames.gmst_rad(2451545.0)
	var g1 := Frames.gmst_rad(2451546.0)
	var delta := fmod(g1 - g0 + TAU, TAU)
	# 360.9856° per solar day
	assert_almost_eq(rad_to_deg(delta), 0.9856473, 1e-4)


func test_eci_ecef_round_trip() -> void:
	var jd := 2438915.5
	var r := Vector3(6.5e6, 1.2e6, 3.0e6)
	var back := Frames.ecef_to_eci(Frames.eci_to_ecef(r, jd), jd)
	assert_almost_eq(back.x, r.x, 1.0)
	assert_almost_eq(back.y, r.y, 1.0)
	assert_almost_eq(back.z, r.z, 1.0)


func test_eci_to_ecef_rotates_with_gmst() -> void:
	# A point on the ECI +X axis at GMST = 90° should be on ECEF -Y.
	# GMST at J2000 is 280.46°, so advance to 450° (= 90°) at 360.9856°/day.
	var jd := 2451545.0 + (450.0 - 280.46062) / 360.9856473
	assert_almost_eq(rad_to_deg(Frames.gmst_rad(jd)), 90.0, 1e-2)
	var v := Frames.eci_to_ecef(Vector3(1, 0, 0), jd)
	assert_almost_eq(v.x, 0.0, 1e-3)
	assert_almost_eq(v.y, -1.0, 1e-3)


func test_geodetic_equator_sea_level() -> void:
	var g := Frames.ecef_to_geodetic(Vector3(6378137.0, 0.0, 0.0))
	assert_almost_eq(g.lat, 0.0, 1e-9)
	assert_almost_eq(g.lon, 0.0, 1e-9)
	assert_almost_eq(g.alt, 0.0, 1e-3)


func test_geodetic_pole() -> void:
	var b := 6378137.0 * (1.0 - 1.0 / 298.257223563)
	var g := Frames.ecef_to_geodetic(Vector3(0.0, 0.0, b + 1000.0))
	assert_almost_eq(rad_to_deg(g.lat), 90.0, 1e-6)
	# Vector3 is float32: ~0.5 m resolution at Earth radius (see PHYSICS.md §2).
	assert_almost_eq(g.alt, 1000.0, 1.0)


func test_lvlh_axes() -> void:
	# Circular equatorial orbit: r along +X, v along +Y.
	var r := Vector3(6.7e6, 0, 0)
	var v := Vector3(0, 7700, 0)
	var b := Frames.lvlh_basis_in_eci(r, v)
	assert_almost_eq(b.x.distance_to(Vector3(0, 1, 0)), 0.0, 1e-6)   # along-track
	assert_almost_eq(b.z.distance_to(Vector3(-1, 0, 0)), 0.0, 1e-6)  # nadir
	assert_almost_eq(b.y.distance_to(Vector3(0, 0, -1)), 0.0, 1e-6)  # completes RH
	assert_true(b.is_conformal())


func test_lvlh_round_trip() -> void:
	var r := Vector3(4e6, 3e6, 4e6)
	var v := Vector3(-3000, 5000, 3000)
	var x := Vector3(1, 2, 3)
	var back := Frames.lvlh_to_eci(Frames.eci_to_lvlh(x, r, v), r, v)
	assert_almost_eq(back.distance_to(x), 0.0, 1e-5)


func test_body_to_godot_axes() -> void:
	assert_eq(Frames.body_to_godot(Vector3(1, 0, 0)), Vector3(0, 0, -1))  # nose forward
	assert_eq(Frames.body_to_godot(Vector3(0, 1, 0)), Vector3(1, 0, 0))   # right hatch
	assert_eq(Frames.body_to_godot(Vector3(0, 0, 1)), Vector3(0, -1, 0))  # feet down
	assert_true(Frames.BODY_TO_GODOT.is_conformal())
	assert_almost_eq(Frames.BODY_TO_GODOT.determinant(), 1.0, 1e-9)


func test_godot_body_round_trip() -> void:
	var v := Vector3(0.3, -0.7, 1.9)
	assert_almost_eq(Frames.godot_to_body(Frames.body_to_godot(v)).distance_to(v), 0.0, 1e-7)


func test_lvlh_basis_stays_orthonormal_without_an_along_track_velocity() -> void:
	# Zero or radial velocity (a landed module) has no orbit normal; the
	# frame falls back to east as along-track instead of collapsing.
	var r := Vector3(4000.0e3, -3000.0e3, 3500.0e3)
	for v in [Vector3.ZERO, r.normalized() * 5.0]:
		var b := Frames.lvlh_basis_in_eci(r, v)
		assert_almost_eq(b.x.length(), 1.0, 1e-5)
		assert_almost_eq(b.y.length(), 1.0, 1e-5)
		assert_almost_eq(b.determinant(), 1.0, 1e-5)
		assert_almost_eq(b.z.dot(-r.normalized()), 1.0, 1e-5, "nadir kept")
		var east := Vector3(0, 0, 1).cross(r.normalized()).normalized()
		assert_almost_eq(b.x.dot(east), 1.0, 1e-5, "along-track is east")
