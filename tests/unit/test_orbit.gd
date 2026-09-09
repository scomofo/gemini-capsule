## PHYSICS.md §6 validation targets 1 and 2, plus element conversions.
extends GutTest


func test_elements_round_trip() -> void:
	var a := 6.6e6; var e := 0.01; var i := deg_to_rad(32.5)
	var raan := deg_to_rad(40.0); var argp := deg_to_rad(70.0); var nu := deg_to_rad(120.0)
	var s := Orbit.elements_to_state(a, e, i, raan, argp, nu)
	var el := Orbit.state_to_elements(s["r"], s["v"])
	assert_almost_eq(el["a"], a, 1.0)
	assert_almost_eq(el["e"], e, 1e-8)
	assert_almost_eq(el["i"], i, 1e-9)
	assert_almost_eq(el["raan"], raan, 1e-9)
	assert_almost_eq(el["argp"], argp, 1e-7)
	assert_almost_eq(el["nu"], nu, 1e-7)


func test_gemini_iv_apsides() -> void:
	var o := Orbit.new()
	o.set_from_apsides(162e3, 282e3, deg_to_rad(32.53), 0.0, 0.0, 0.0)
	assert_almost_eq(o.altitude(), 162e3, 1.0)
	assert_almost_eq(o.period(), 88.9 * 60.0, 30.0)  # Gemini IV: ~88.9 min


func test_two_body_rk4_matches_kepler_one_orbit() -> void:
	# Target 1: < 10 m after one orbit, no J2, 1 s steps.
	var o := Orbit.new()
	o.use_j2 = false
	o.set_from_apsides(162e3, 282e3, deg_to_rad(32.53), deg_to_rad(10.0), deg_to_rad(30.0), deg_to_rad(20.0))
	var el0 := o.elements()
	var T := o.period()
	o.propagate(T, 1.0)
	var el1 := Orbit.kepler_propagate(el0, T)
	var ref := Orbit.elements_to_state(el1["a"], el1["e"], el1["i"], el1["raan"], el1["argp"], el1["nu"])
	var err: float = o.r.distance_to(ref["r"])
	gut.p("position error after one orbit: %.3f m" % err)
	assert_lt(err, 10.0)


func test_j2_nodal_regression_three_days() -> void:
	# Target 2: within 2% of the analytic secular rate over 3 days.
	var o := Orbit.new()
	o.set_from_apsides(162e3, 282e3, deg_to_rad(32.53), deg_to_rad(50.0), deg_to_rad(30.0), 0.0)
	var el0 := o.elements()
	var days := 3.0
	o.propagate(days * 86400.0, 10.0)
	var el1 := o.elements()
	var draan := fposmod(el1["raan"] - el0["raan"] + PI, TAU) - PI
	var expected := Orbit.j2_raan_rate(el0["a"], el0["e"], el0["i"]) * days * 86400.0
	gut.p("RAAN drift: %.3f deg simulated vs %.3f deg analytic" % [rad_to_deg(draan), rad_to_deg(expected)])
	assert_lt(rad_to_deg(expected), -5.0, "sanity: regression is several degrees per day westward")
	assert_almost_eq(draan / expected, 1.0, 0.02)
	# No secular drift in a; the osculating value oscillates by ~J2 (Re/a)².
	assert_almost_eq(el1["a"] / el0["a"], 1.0, 2e-3)


func test_sun_direction_j2000() -> void:
	# Sun at 2000-01-01 12:00 TT: RA 18h 44.9m (281.2°), Dec -23.03°.
	var d := Ephemeris.sun_direction(2451545.0)
	var ra := rad_to_deg(atan2(d.y, d.x))
	var dec := rad_to_deg(asin(d.z))
	assert_almost_eq(fposmod(ra, 360.0), 281.2, 0.5)
	assert_almost_eq(dec, -23.03, 0.2)


func test_sun_direction_gemini_iv_launch_day() -> void:
	# Early June: Sun near RA 4h50m (72°), Dec +22.4°.
	var d := Ephemeris.sun_direction(Frames.julian_date(1965, 6, 3, 15, 16, 0.0))
	assert_almost_eq(rad_to_deg(atan2(d.y, d.x)), 72.0, 1.5)
	assert_almost_eq(rad_to_deg(asin(d.z)), 22.4, 0.3)


func test_moon_is_unit_and_plausible_distance() -> void:
	var m := Ephemeris.moon(Frames.julian_date(1965, 6, 3))
	assert_almost_eq(m["dir"].length(), 1.0, 1e-6)
	assert_between(m["distance"], 356e6, 407e6)
