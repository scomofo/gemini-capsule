## M4D: atmosphere, bank-steered re-entry from the real retrofire state,
## chute sequence to splashdown, and PHYSICS row 4 (lift-up vs lift-down
## footprint), all software-validated with estimated aero data.
extends GutTest

var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = _build()


func _build() -> SimRuntime:
	var r := SimRuntime.build(self, "", false)
	autofree(r.dynamics)
	autofree(r.sequencer)
	for k in r.systems:
		autofree(r.systems[k])
	return r


func test_atmosphere_table() -> void:
	var atm := Atmosphere.load_default()
	assert_almost_eq(atm.density(0.0), 1.225, 0.01)
	assert_almost_eq(atm.density(11000.0), 0.364, 0.01)
	assert_almost_eq(atm.density(50000.0) / 1.03e-3, 1.0, 0.05)
	assert_almost_eq(atm.density(100000.0) / 5.6e-7, 1.0, 0.1)
	assert_almost_eq(atm.density(200000.0), 0.0, 1e-12)
	assert_gt(atm.density(121000.0), 0.0)


## Retrofire from orbit coast and coast to entry interface; select the
## RE-ENT mode with the given bank mode and automatic chute backup.
func _fly_to_entry(bank_mode: int, chute_auto: int = 1) -> void:
	rt.sequencer.start("orbit_coast")
	for c in ["ctl.elec.main_batt_1", "ctl.elec.main_batt_2", "ctl.elec.main_batt_3", "ctl.elec.main_batt_4", "ctl.elec.squib_batt_1", "ctl.ace.power"]:
		Bus.set_value(c, 1)
	Bus.set_value("ctl.ace.source", 1)
	Bus.set_value("ctl.ace.mode", 6)   # PLATFORM
	Bus.set_value("ctl.guid.retro_align", 1)
	var t0 := SimClock.get_seconds
	while not Bus.get_value("guid.retro_att_ok", false) and SimClock.get_seconds - t0 < 150.0:
		SimClock.advance(1.0)
	Bus.set_value("ctl.seq.retro_arm", 1)
	SimClock.advance(0.1)
	Bus.set_value("ctl.seq.sep_adapt", true)
	SimClock.advance(0.1)
	Bus.set_value("ctl.seq.sep_adapt", false)
	Bus.set_value("ctl.seq.retro_fire", 1)
	SimClock.advance(0.1)
	Bus.set_value("ctl.seq.retro_fire", 0)
	Bus.set_value("ctl.guid.bank_mode", bank_mode)
	Bus.set_value("ctl.seq.chute_auto", chute_auto)
	while Bus.get_value("mission.phase") != "reentry" and SimClock.get_seconds - t0 < 2000.0:
		SimClock.advance(1.0)
	assert_eq(Bus.get_value("mission.phase"), "reentry")
	Bus.set_value("ctl.ace.mode", 4)   # RE-ENT: automatic bank to guid.bank_cmd_deg


## Fly until splashdown, collecting observables. Returns a report.
func _descend(max_s: float = 2500.0) -> Dictionary:
	var rep := {"peak_g": 0.0, "blackout": false, "max_alt_step": 0.0, "monotonic": true,
		"t_ei": SimClock.get_seconds, "drogue_alt": -1.0, "main_alt": -1.0, "descent_rate": 0.0}
	var prev_alt: float = Bus.get_value("dyn.alt_m")
	var t0 := SimClock.get_seconds
	var alt_hist: Array[float] = []
	while Bus.get_value("mission.phase") != "splashdown" and SimClock.get_seconds - t0 < max_s:
		SimClock.advance(1.0)
		var alt: float = Bus.get_value("dyn.alt_m")
		rep["peak_g"] = maxf(rep["peak_g"], float(Bus.get_value("dyn.accel_g", 0.0)))
		if bool(Bus.get_value("aero.blackout", false)):
			rep["blackout"] = true
		rep["max_alt_step"] = maxf(rep["max_alt_step"], absf(alt - prev_alt))
		if alt < 80000.0 and alt > prev_alt + 1.0:
			rep["monotonic"] = false
		if rep["drogue_alt"] < 0.0 and bool(Bus.get_value("recovery.drogue", false)):
			rep["drogue_alt"] = alt
		if rep["main_alt"] < 0.0 and bool(Bus.get_value("recovery.main", false)):
			rep["main_alt"] = alt
		alt_hist.append(alt)
		prev_alt = alt
	if alt_hist.size() > 40:
		rep["descent_rate"] = (alt_hist[-40] - alt_hist[-10]) / 30.0
	rep["t_splash"] = SimClock.get_seconds
	rep["lat"] = Bus.get_value("dyn.lat_deg")
	rep["lon"] = Bus.get_value("dyn.lon_deg")
	return rep


func test_reentry_lift_up_to_splashdown() -> void:
	_fly_to_entry(0)
	var ei_lat: float = Bus.get_value("dyn.lat_deg")
	var ei_lon: float = Bus.get_value("dyn.lon_deg")
	SimClock.advance(60.0)
	gut.p("bank after 60 s in RE-ENT lift-up: %.1f deg" % Bus.get_value("guid.bank_deg"))
	assert_almost_eq(Bus.get_value("guid.bank_deg"), 0.0, 10.0, "RE-ENT mode holds lift up")
	var rep := _descend()
	gut.p("entry: peak %.1f g, blackout %s, drogue at %.0f m, main at %.0f m, descent %.1f m/s, EI to splash %.0f s" % [
		rep["peak_g"], rep["blackout"], rep["drogue_alt"], rep["main_alt"], rep["descent_rate"], rep["t_splash"] - rep["t_ei"]])
	assert_eq(Bus.get_value("mission.phase"), "splashdown")
	assert_true(Bus.get_value("dyn.landed"))
	assert_true(Bus.get_value("mission.event.entry_interface"))
	assert_between(rep["peak_g"], 3.0, 12.0, "lift-up from this shallow entry; Gemini flights peaked around 7-8 g from steeper entries")
	var rcs_left: float = Bus.get_value("prop.rcs_a.qty_kg") + Bus.get_value("prop.rcs_b.qty_kg")
	gut.p("RCS remaining at splashdown: %.1f kg" % rcs_left)
	assert_gt(rcs_left, 5.0, "bank hold and chute descent do not exhaust the RCS")
	assert_true(rep["blackout"], "communications blackout occurred")
	assert_true(rep["monotonic"], "altitude never increased below 80 km")
	assert_lt(rep["max_alt_step"], 1500.0, "no state discontinuity (m per second; entry sink rate is a few hundred)")
	assert_almost_eq(rep["drogue_alt"], 15240.0, 300.0)
	assert_almost_eq(rep["main_alt"], 3230.0, 300.0)
	assert_between(rep["descent_rate"], 6.0, 13.0, "terminal descent under the main")
	assert_between(rep["t_splash"] - rep["t_ei"], 500.0, 2000.0)
	assert_gt(Bus.get_value("recovery.splashdown_get_s"), 0.0)
	assert_true(Bus.get_value("recovery.landing_att"))
	# Splashdown is downrange of entry interface, and the state stays frozen.
	assert_gt(_gc_km(ei_lat, ei_lon, rep["lat"], rep["lon"]), 500.0)
	SimClock.advance(5.0)
	assert_almost_eq(Bus.get_value("dyn.alt_m"), 0.0, 1.0)


## Fly the Gemini IV flown entry (mission.json 'reentry_flown'): RE-ENT
## RATE CMD with the roll stick held so the module rolls continuously and
## the lift vector averages to zero. Returns the descent report plus the
## bank angles seen during the heating pulse.
func _fly_zero_lift_rolling() -> Dictionary:
	_fly_to_entry(0)
	var flown: Dictionary = rt.mission.data["reentry_flown"]
	Bus.set_value("ctl.ace.mode", 3)   # RE-ENT RATE CMD
	Bus.set_value("ctl.hand_controller.roll", 1.0)
	var banks: Array[float] = []
	var t0 := SimClock.get_seconds
	while float(Bus.get_value("dyn.accel_g", 0.0)) < 1.0 and SimClock.get_seconds - t0 < 900.0:
		SimClock.advance(1.0)
	var rate: float = Bus.get_value("guid.rate.roll")
	assert_almost_eq(rate, float(flown["roll_rate_deg_s"]), 3.0, "commanded roll rate under load")
	for _i in range(60):
		SimClock.advance(1.0)
		banks.append(float(Bus.get_value("guid.bank_deg")))
	var rep := _descend()
	rep["banks"] = banks
	return rep


func test_footprint_lift_up_zero_lift_and_lift_down() -> void:
	# PHYSICS row 4: bank steering changes the landing point by a distance of
	# the order Gemini could control (~hundreds of km). Software-validated
	# with estimated L/D; the historical span is a later gate. The Gemini IV
	# flown zero-lift rolling entry must land between the two extremes.
	_fly_to_entry(0)
	var up := _descend()
	Bus.reset()
	SimClock.reset()
	rt = _build()
	_fly_to_entry(2)
	SimClock.advance(60.0)
	assert_almost_eq(absf(Bus.get_value("guid.bank_deg")), 180.0, 10.0, "RE-ENT mode holds lift down")
	var down := _descend()
	Bus.reset()
	SimClock.reset()
	rt = _build()
	var roll := _fly_zero_lift_rolling()
	var spread := _gc_km(up["lat"], up["lon"], down["lat"], down["lon"])
	gut.p("footprint: lift-up %.2f,%.2f  lift-down %.2f,%.2f  spread %.0f km" % [up["lat"], up["lon"], down["lat"], down["lon"], spread])
	gut.p("zero-lift rolling: %.2f,%.2f  peak %.1f g (up %.1f, down %.1f)" % [roll["lat"], roll["lon"], roll["peak_g"], up["peak_g"], down["peak_g"]])
	assert_eq(Bus.get_value("mission.phase"), "splashdown")
	assert_between(spread, 150.0, 2500.0)
	assert_gt(up["peak_g"], 0.0)
	assert_gt(down["peak_g"], up["peak_g"], "lift-down is the steeper, harder entry")
	# The rolling entry sweeps the whole bank circle during the heating pulse.
	var lo := 360.0
	var hi := -360.0
	for b in roll["banks"]:
		lo = minf(lo, b)
		hi = maxf(hi, b)
	assert_gt(hi - lo, 300.0, "bank angle circulates instead of holding")
	# ...and lands between the two lifting extremes, with peak g in between.
	var d_up := _gc_km(up["lat"], up["lon"], roll["lat"], roll["lon"])
	var d_down := _gc_km(down["lat"], down["lon"], roll["lat"], roll["lon"])
	assert_lt(d_up, spread, "closer to lift-up than the full footprint")
	assert_lt(d_down, spread, "closer to lift-down than the full footprint")
	assert_between(roll["peak_g"], up["peak_g"], down["peak_g"])
	assert_almost_eq(roll["drogue_alt"], 15240.0, 300.0, "automatic chute sequence")
	assert_between(roll["descent_rate"], 6.0, 13.0)


func test_manual_chute_buttons_and_landing_attitude() -> void:
	_fly_to_entry(0, 0)   # no automatic backup
	while Bus.get_value("dyn.alt_m") > 12000.0 and Bus.get_value("mission.phase") == "reentry":
		SimClock.advance(1.0)
	assert_eq(Bus.get_value("mission.phase"), "reentry", "no drogue without the crew")
	Bus.set_value("ctl.seq.drogue", true)
	SimClock.advance(0.1)
	Bus.set_value("ctl.seq.drogue", false)
	assert_eq(Bus.get_value("mission.phase"), "chute_descent")
	SimClock.advance(30.0)
	assert_true(Bus.get_value("recovery.drogue"))
	Bus.set_value("ctl.seq.para", true)
	SimClock.advance(0.1)
	Bus.set_value("ctl.seq.para", false)
	assert_eq(Bus.get_value("mission.phase"), "main_descent")
	assert_true(Bus.get_value("mission.event.pilot_chute"))
	SimClock.advance(10.0)
	assert_true(Bus.get_value("recovery.main"))
	assert_true(Bus.get_value("recovery.landing_att"), "two-point suspension 8 s after main")
	assert_almost_eq(Bus.get_value("recovery.hang_deg"), 35.0, 1e-9)
	# Hang attitude: nose above the horizon by the hang angle.
	var up := rt.dynamics.orbit.r.to_v3().normalized()
	var nose: Vector3 = rt.dynamics.attitude.eci_from_body().x
	assert_almost_eq(rad_to_deg(asin(nose.dot(up))), 35.0, 1.0)


static func _gc_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
	var p1 := deg_to_rad(lat1); var p2 := deg_to_rad(lat2)
	var dl := deg_to_rad(lon2 - lon1)
	var a := sin((p2 - p1) / 2.0) ** 2 + cos(p1) * cos(p2) * sin(dl / 2.0) ** 2
	return 2.0 * 6371.0 * asin(sqrt(a))
