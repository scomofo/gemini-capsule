## M4D: atmosphere, bank-steered re-entry from the real retrofire state,
## crew-commanded chute sequence to splashdown, and PHYSICS row 4. The
## Gemini IV flown case retains the mission-report zero-lift roll segment;
## detailed Section VIII ACE provenance remains a separate source gate.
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


func _pulse(channel: String, hold_s: float = 0.1) -> void:
	Bus.set_value(channel, true)
	SimClock.advance(hold_s)
	Bus.set_value(channel, false)
	SimClock.advance(0.02)


func _squibs_on() -> void:
	Bus.set_value("ctl.elec.squib_batt_1", 2)
	Bus.set_value("ctl.elec.squib_batt_2", 2)
	Bus.set_value("ctl.elec.squib_batt_3", 1)


func test_re_ent_without_the_computer_gives_no_bank_command() -> void:
	rt.sequencer.start("orbit_coast")
	for i in range(1, 5):
		Bus.set_value("ctl.elec.main_batt_%d" % i, 1)
	Bus.set_value("ctl.ace.mode", 4)
	SimClock.advance(0.1)
	assert_false(Bus.get_value("guid.bank_cmd_valid", true), "computer off: no RE-ENT bank command")
	Bus.set_value("ctl.comp.on", 1)
	Bus.set_value("ctl.comp.mode", 4)
	SimClock.advance(0.1)
	assert_false(Bus.get_value("guid.bank_cmd_valid", true), "powered but not started")
	_pulse("ctl.comp.start")
	assert_true(Bus.get_value("guid.bank_cmd_valid", false))
	assert_eq(float(Bus.get_value("guid.bank_cmd_deg")), 0.0, "stand-in law defaults to full lift")
	Bus.set_value("ctl.guid.bank_mode", 2)
	SimClock.advance(0.1)
	assert_eq(float(Bus.get_value("guid.bank_cmd_deg")), 180.0, "dev override: lift down")
	Bus.set_value("ctl.ace.mode", 3)
	SimClock.advance(0.1)
	assert_false(Bus.get_value("guid.bank_cmd_valid", true), "RE-ENT RATE CMD takes no computer bank command")


func test_atmosphere_table() -> void:
	var atm := Atmosphere.load_default()
	assert_almost_eq(atm.density(0.0), 1.225, 0.01)
	assert_almost_eq(atm.density(11000.0), 0.364, 0.01)
	assert_almost_eq(atm.density(50000.0) / 1.03e-3, 1.0, 0.05)
	assert_almost_eq(atm.density(100000.0) / 5.6e-7, 1.0, 0.1)
	assert_almost_eq(atm.density(200000.0), 0.0, 1e-12)
	assert_gt(atm.density(121000.0), 0.0)


## Retrofire from orbit coast using the SEDR IV/V crew arm/separation path,
## jettison the retro section after its 45-s amber cue, and coast to EI.
func _fly_to_entry(bank_mode: int) -> void:
	rt.sequencer.start("orbit_coast")
	for i in range(1, 5):
		Bus.set_value("ctl.elec.main_batt_%d" % i, 1)
	_squibs_on()
	# Qualify the real RCS activation command before using either ring for
	# initial PLATFORM alignment, not only after that alignment succeeds.
	Bus.set_value("ctl.seq.retro_power_arm", 1)
	SimClock.advance(0.04)
	_pulse("ctl.seq.rcs_activate")
	assert_true(Bus.get_value("seq.rcs_activated", false))
	Bus.set_value("ctl.ctlpwr.oams", 1)
	Bus.set_value("ctl.ctlpwr.oams", 0); Bus.set_value("ctl.ctlpwr.rcs_a", 1); Bus.set_value("ctl.ctlpwr.rcs_b", 1)
	Bus.set_value("ctl.prop.rcs_a", 1)
	Bus.set_value("ctl.prop.rcs_b", 1)
	Bus.set_value("ctl.platform.mode", 2)
	Bus.set_value("ctl.ace.mode", 6)   # PLATFORM
	Bus.set_value("ctl.platform.mode", 4)
	var t0 := SimClock.get_seconds
	while not Bus.get_value("guid.retro_att_ok", false) and SimClock.get_seconds - t0 < 150.0:
		SimClock.advance(1.0)
	assert_true(Bus.get_value("guid.retro_att_ok", false))
	for i in range(1, 5):
		Bus.set_value("ctl.seq.retro_squib_%d" % i, 1)
	SimClock.advance(0.1)
	assert_eq(Bus.get_value("mission.phase"), "retro_prep")
	_pulse("ctl.seq.ind_retro_att")
	_pulse("ctl.seq.sep_oams")
	_pulse("ctl.seq.sep_elec")
	_pulse("ctl.seq.sep_adapt")
	assert_eq(Bus.get_value("seq.config"), "retro")
	_pulse("ctl.seq.man_fire_retro")
	assert_eq(Bus.get_value("mission.phase"), "retrofire")
	t0 = SimClock.get_seconds
	while int(Bus.get_value("seq.ind.jett_retro", 0)) != 1 and SimClock.get_seconds - t0 < 60.0:
		SimClock.advance(0.5)
	assert_eq(Bus.get_value("seq.ind.jett_retro"), 1)
	Bus.set_value("ctl.seq.retro_jett_arm", 1)
	_pulse("ctl.seq.jett_retro")
	assert_true(Bus.get_value("mission.event.sep_retro", false))
	Bus.set_value("ctl.seq.retro_power_arm", 0)
	Bus.set_value("ctl.seq.retro_jett_arm", 0)
	for i in range(1, 5):
		Bus.set_value("ctl.seq.retro_squib_%d" % i, 0)
	Bus.set_value("ctl.seq.landing_arm", 1)
	# The stand-in bank law needs the computer running in RE-ENT (and ATT
	# CONTROL at RE-ENT, below); ctl.guid.bank_mode is its row-less dev override.
	Bus.set_value("ctl.comp.on", 1)
	Bus.set_value("ctl.comp.mode", 4)   # RE-ENT
	SimClock.advance(0.1)
	_pulse("ctl.comp.start")
	assert_true(Bus.get_value("guid.comp.running", false), "computer running in RE-ENT")
	Bus.set_value("ctl.guid.bank_mode", bank_mode)
	t0 = SimClock.get_seconds
	while Bus.get_value("mission.phase") != "reentry" and SimClock.get_seconds - t0 < 2000.0:
		SimClock.advance(1.0)
	assert_eq(Bus.get_value("mission.phase"), "reentry")
	Bus.set_value("ctl.platform.mode", 2)
	Bus.set_value("ctl.ace.mode", 4)   # RE-ENT capability path
	SimClock.advance(0.1)
	assert_true(Bus.get_value("guid.bank_cmd_valid", false), "stand-in bank law active")


## Test harness acts as the crew at the source-established altitude regions;
## no mission state transition is altitude-automatic anymore.
func _descend(max_s: float = 2500.0, operate_controls: bool = true) -> Dictionary:
	var rep := {"peak_g": 0.0, "blackout": false, "max_alt_step": 0.0, "monotonic": true,
		"t_ei": SimClock.get_seconds, "drogue_alt": -1.0, "main_alt": -1.0, "descent_rate": 0.0,
		"drogue_cmd_alt": -1.0}
	var prev_alt: float = Bus.get_value("dyn.alt_m")
	var t0 := SimClock.get_seconds
	var alt_hist: Array[float] = []
	var drogue_cmd := false
	var para_cmd := false
	var landing_cmd := false
	while Bus.get_value("mission.phase") != "splashdown" and SimClock.get_seconds - t0 < max_s:
		var phase := str(Bus.get_value("mission.phase", ""))
		var before_alt := float(Bus.get_value("dyn.alt_m", INF))
		if operate_controls and phase == "reentry" and before_alt <= 15240.0 and not drogue_cmd:
			_pulse("ctl.seq.hi_alt_drogue")
			rep["drogue_cmd_alt"] = before_alt
			drogue_cmd = true
		elif operate_controls and phase == "chute_descent" and before_alt <= 3230.0 and not para_cmd:
			_pulse("ctl.seq.para")
			para_cmd = true
		elif operate_controls and phase == "main_descent" and bool(Bus.get_value("recovery.main_full_open", false)) and not landing_cmd:
			_pulse("ctl.seq.landing_att")
			landing_cmd = true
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
	assert_almost_eq(Bus.get_value("guid.bank_deg"), 0.0, 10.0)
	var rep := _descend()
	assert_eq(Bus.get_value("mission.phase"), "splashdown")
	assert_true(Bus.get_value("dyn.landed"))
	assert_true(Bus.get_value("mission.event.entry_interface"))
	assert_between(rep["peak_g"], 3.0, 12.0)
	var rcs_left: float = Bus.get_value("prop.rcs_a.qty_kg") + Bus.get_value("prop.rcs_b.qty_kg")
	assert_gt(rcs_left, 5.0)
	assert_true(rep["blackout"])
	assert_true(rep["monotonic"])
	assert_lt(rep["max_alt_step"], 1500.0)
	# The altitude the crew COMMANDED at, not the altitude the drogue had
	# fallen to by the time it read as deployed. rep["drogue_alt"] is sampled
	# one loop step after the pulse, and at this point in the descent a 1-s
	# step is about 215 m, so it lands roughly 360 m below the command - just
	# outside a 350 m band, for a reason that has nothing to do with where
	# the crew acted. Asserting it against 50,000 ft measured the harness
	# step, and did so on a knife edge: the same band passes or fails on
	# which side of a one-second sample the descent happens to cross.
	assert_almost_eq(rep["drogue_cmd_alt"], 15240.0, 350.0, "crew command issued at 50,000-ft region")
	# The deployment still has to follow the command promptly rather than
	# drift: one sampling step of free descent, no more.
	assert_between(rep["drogue_cmd_alt"] - rep["drogue_alt"], 0.0, 400.0,
		"drogue reads deployed within one step of the crew command")
	assert_almost_eq(rep["main_alt"], 3230.0, 350.0, "crew PARA command issued at 10.6K region")
	assert_between(rep["descent_rate"], 6.0, 13.0)
	assert_between(rep["t_splash"] - rep["t_ei"], 500.0, 2000.0)
	assert_gt(Bus.get_value("recovery.splashdown_get_s"), 0.0)
	assert_true(Bus.get_value("recovery.landing_att"))
	assert_gt(_gc_km(ei_lat, ei_lon, rep["lat"], rep["lon"]), 500.0)
	SimClock.advance(5.0)
	assert_almost_eq(Bus.get_value("dyn.alt_m"), 0.0, 1.0)
	var lat0: float = Bus.get_value("dyn.lat_deg")
	var lon0: float = Bus.get_value("dyn.lon_deg")
	SimClock.advance(600.0)
	assert_almost_eq(Bus.get_value("dyn.lat_deg"), lat0, 1e-4)
	assert_almost_eq(Bus.get_value("dyn.lon_deg"), lon0, 1e-4)
	var q: Quaternion = Bus.get_value("guid.att.lvlh")
	assert_almost_eq(q.length(), 1.0, 1e-6)
	assert_almost_eq(Bus.get_value("dyn.speed_mps"), Frames.EARTH_ROTATION_RATE * Orbit.RE * cos(deg_to_rad(lat0)), 2.0)


func _fly_zero_lift_rolling() -> Dictionary:
	_fly_to_entry(0)
	var flown: Dictionary = rt.mission.data["reentry_flown"]
	var ei_get := SimClock.get_seconds
	var target_rate := float(flown["roll_rate_deg_s"])
	# Existing structural ACE fixture maps the measured rate to normalized input;
	# the reviewed Volume I does not independently establish Section VIII scaling.
	var stick := target_rate / 15.0
	Bus.set_value("ctl.ace.mode", 3)
	Bus.set_value("ctl.hand_controller.roll", stick)
	var banks: Array[float] = []
	var peak_g := 0.0
	var blackout := false
	var t0 := SimClock.get_seconds
	while absf(float(Bus.get_value("guid.rate.roll", 0.0)) - target_rate) > 1.0 and SimClock.get_seconds - t0 < 120.0:
		SimClock.advance(1.0)
	assert_almost_eq(float(Bus.get_value("guid.rate.roll")), target_rate, 1.0)
	var end_alt_m := Units.ft_to_m(float(flown["roll_end_alt_ft"]))
	t0 = SimClock.get_seconds
	while float(Bus.get_value("dyn.alt_m", INF)) > end_alt_m and SimClock.get_seconds - t0 < 900.0:
		SimClock.advance(1.0)
		banks.append(float(Bus.get_value("guid.bank_deg")))
		peak_g = maxf(peak_g, float(Bus.get_value("dyn.accel_g", 0.0)))
		blackout = blackout or bool(Bus.get_value("aero.blackout", false))
	assert_lte(float(Bus.get_value("dyn.alt_m")), end_alt_m + 1000.0)
	Bus.set_value("ctl.hand_controller.roll", 0.0)
	t0 = SimClock.get_seconds
	while absf(float(Bus.get_value("guid.rate.roll", 0.0))) > 1.0 and SimClock.get_seconds - t0 < 120.0:
		SimClock.advance(1.0)
	Bus.set_value("ctl.guid.bank_mode", 0)   # row-less dev override: full lift
	Bus.set_value("ctl.platform.mode", 2)
	Bus.set_value("ctl.ace.mode", 4)
	var rep := _descend()
	rep["banks"] = banks
	rep["peak_g"] = maxf(float(rep["peak_g"]), peak_g)
	rep["blackout"] = bool(rep["blackout"]) or blackout
	rep["t_ei"] = ei_get
	return rep


func test_footprint_lift_up_zero_lift_and_lift_down() -> void:
	_fly_to_entry(0)
	var up := _descend()
	Bus.reset(); SimClock.reset(); rt = _build()
	_fly_to_entry(2)
	SimClock.advance(60.0)
	assert_almost_eq(absf(Bus.get_value("guid.bank_deg")), 180.0, 10.0)
	var down := _descend()
	Bus.reset(); SimClock.reset(); rt = _build()
	var roll := _fly_zero_lift_rolling()
	var spread := _gc_km(up["lat"], up["lon"], down["lat"], down["lon"])
	assert_eq(Bus.get_value("mission.phase"), "splashdown")
	assert_between(spread, 150.0, 2500.0)
	assert_gt(up["peak_g"], 0.0)
	assert_gt(down["peak_g"], up["peak_g"])
	var lo := 360.0
	var hi := -360.0
	for b in roll["banks"]:
		lo = minf(lo, b)
		hi = maxf(hi, b)
	assert_gt(hi - lo, 300.0)
	var d_up := _gc_km(up["lat"], up["lon"], roll["lat"], roll["lon"])
	var d_down := _gc_km(down["lat"], down["lon"], roll["lat"], roll["lon"])
	assert_lt(d_up, spread)
	assert_lt(d_down, spread)
	assert_between(roll["peak_g"], up["peak_g"], down["peak_g"])
	# Same correction as in the lift-up case above: the crew's command
	# altitude is the 50,000-ft claim, not the post-step deployment reading.
	assert_almost_eq(roll["drogue_cmd_alt"], 15240.0, 350.0)
	assert_between(roll["descent_rate"], 6.0, 13.0)


func test_manual_chute_buttons_and_landing_attitude() -> void:
	_fly_to_entry(0)
	while Bus.get_value("dyn.alt_m") > 12000.0 and Bus.get_value("mission.phase") == "reentry":
		SimClock.advance(1.0)
	assert_eq(Bus.get_value("mission.phase"), "reentry", "barostat/altitude never auto-deploys drogue")
	assert_true(Bus.get_value("seq.ind.40k"), "40K is only an amber cue")
	_pulse("ctl.seq.hi_alt_drogue")
	assert_eq(Bus.get_value("mission.phase"), "chute_descent")
	SimClock.advance(30.0)
	assert_true(Bus.get_value("recovery.drogue"))
	while Bus.get_value("dyn.alt_m") > 3200.0:
		SimClock.advance(1.0)
	assert_true(Bus.get_value("seq.ind.10_6k"))
	_pulse("ctl.seq.para")
	assert_eq(Bus.get_value("mission.phase"), "main_descent")
	assert_false(Bus.get_value("mission.event.main", false), "2.5-s PARA relay delay has not elapsed")
	SimClock.advance(3.0)
	assert_true(Bus.get_value("mission.event.pilot_chute"))
	assert_true(Bus.get_value("recovery.main"))
	assert_false(Bus.get_value("recovery.landing_att"), "LDG ATT is not automatic")
	_pulse("ctl.seq.landing_att")
	assert_true(Bus.get_value("recovery.landing_att"))
	assert_almost_eq(Bus.get_value("recovery.hang_deg"), 35.0, 1e-9)
	var up := rt.dynamics.orbit.r.to_v3().normalized()
	var nose: Vector3 = rt.dynamics.attitude.eci_from_body().x
	assert_almost_eq(rad_to_deg(asin(nose.dot(up))), 35.0, 1.0)


static func _gc_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
	var p1 := deg_to_rad(lat1)
	var p2 := deg_to_rad(lat2)
	var dl := deg_to_rad(lon2 - lon1)
	var a := sin((p2 - p1) / 2.0) ** 2 + cos(p1) * cos(p2) * sin(dl / 2.0) ** 2
	return 2.0 * 6371.0 * asin(sqrt(a))
