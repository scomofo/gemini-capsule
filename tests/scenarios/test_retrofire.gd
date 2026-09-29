## M4C: platform hold and retro-attitude alignment, the four-motor Gemini IV
## retro sequence, source-backed S/C-4 crew arming/separation semantics,
## entry-interface detection, and PHYSICS row 3 against an analytic prediction.
extends GutTest

var rt: SimRuntime


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	rt = SimRuntime.build(self, "", false)
	autofree(rt.dynamics)
	autofree(rt.sequencer)
	for k in rt.systems:
		autofree(rt.systems[k])
	rt.sequencer.start("orbit_coast")
	Bus.set_value("ctl.elec.main_batt_1", 1)
	Bus.set_value("ctl.elec.main_batt_2", 1)
	Bus.set_value("ctl.elec.squib_batt_1", 2) # UMB/OFF/ON
	Bus.set_value("ctl.elec.squib_batt_2", 2)
	Bus.set_value("ctl.elec.squib_batt_3", 1)
	# RCS alignment requires the crew's powered isolation-squib command;
	# selecting an ACE source or ring does not activate its propellant feed.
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
	SimClock.advance(0.05)


func _align_retro(timeout_s: float = 150.0) -> float:
	Bus.set_value("ctl.platform.mode", 4)
	var t0 := SimClock.get_seconds
	while not Bus.get_value("guid.retro_att_ok", false) and SimClock.get_seconds - t0 < timeout_s:
		SimClock.advance(1.0)
	return SimClock.get_seconds - t0


func _pulse(channel: String) -> void:
	Bus.set_value(channel, true)
	SimClock.advance(0.02)
	Bus.set_value(channel, false)
	SimClock.advance(0.02)


func _arm_retro_path() -> void:
	Bus.set_value("ctl.seq.retro_power_arm", 1)
	for i in range(1, 5):
		Bus.set_value("ctl.seq.retro_squib_%d" % i, 1)
	SimClock.advance(0.05)
	assert_eq(Bus.get_value("mission.phase"), "retro_prep")


func _separate_adapter() -> void:
	_pulse("ctl.seq.sep_oams")
	_pulse("ctl.seq.sep_elec")
	_pulse("ctl.seq.sep_adapt")
	assert_true(Bus.get_value("mission.event.sep_equip", false))
	assert_eq(rt.dynamics.config, "retro")


func _start_manual_retro() -> void:
	_pulse("ctl.seq.man_fire_retro")
	assert_eq(Bus.get_value("mission.phase"), "retrofire")
	assert_true(Bus.get_value("retro.motor.retro_1.on"))


func _jett_retro_after_cue(timeout_s: float = 60.0) -> void:
	var t0 := SimClock.get_seconds
	while int(Bus.get_value("seq.ind.jett_retro", 0)) != 1 and SimClock.get_seconds - t0 < timeout_s:
		SimClock.advance(0.5)
	assert_eq(int(Bus.get_value("seq.ind.jett_retro", 0)), 1, "45-s JETT RETRO cue")
	Bus.set_value("ctl.seq.retro_jett_arm", 1)
	_pulse("ctl.seq.jett_retro")
	assert_true(Bus.get_value("mission.event.sep_retro", false))
	assert_eq(Bus.get_value("mission.phase"), "coast_to_entry")


func test_platform_mode_holds_orbit_rate_attitude() -> void:
	rt.dynamics.attitude.q = (rt.dynamics.attitude.q * Quaternion(Vector3(0, 1, 0), deg_to_rad(30.0))).normalized()
	SimClock.advance(90.0)
	var q: Quaternion = Bus.get_value("guid.att.lvlh")
	assert_lt(rad_to_deg(q.get_angle()), 2.0, "attitude error after 90 s")


func test_retro_att_align_reaches_retro_attitude() -> void:
	var took := _align_retro()
	gut.p("retro attitude reached in %.0f s, error %.2f deg" % [took, Bus.get_value("guid.att_error_deg")])
	assert_true(Bus.get_value("guid.retro_att_ok"))
	assert_lt(took, 150.0)
	var nose: Vector3 = rt.dynamics.attitude.eci_from_body().x
	assert_lt(nose.dot(rt.dynamics.orbit.v.to_v3().normalized()), -0.9)


func test_retro_sequence_delta_v_and_jettisons() -> void:
	_align_retro()
	var m_orbit := rt.dynamics.mass
	_arm_retro_path()
	assert_eq(rt.dynamics.config, "orbit", "arming does not separate anything")
	_separate_adapter()
	assert_lt(rt.dynamics.mass, m_orbit - 500.0, "equipment section gone")
	var v_before: float = rt.dynamics.orbit.v.length()
	var m_retro := rt.dynamics.mass
	_start_manual_retro()
	assert_false(Bus.get_value("retro.motor.retro_3.on"))
	SimClock.advance(5.6)
	assert_true(Bus.get_value("retro.motor.retro_3.on"), "Gemini IV motor 3 is second, +5.5 s")
	assert_false(Bus.get_value("retro.motor.retro_1.on"), "first motor burned out")
	assert_false(Bus.get_value("retro.motor.retro_2.on"))
	SimClock.advance(5.2)
	assert_true(Bus.get_value("retro.motor.retro_2.on"), "Gemini IV motor 2 is third, +10.7 s")
	SimClock.advance(15.0)
	assert_true(Bus.get_value("retro.complete"))
	var dv: float = Bus.get_value("retro.delta_v_mps")
	var isp: float = rt.systems["retro"].config["isp_s"]
	var capacity: float = rt.dynamics.mass_props.data["tanks"]["RETRO"]["capacity_kg"]
	var burned := capacity - float(Bus.get_value("prop.retro.qty_kg"))
	var ideal := isp * Units.G0 * log(m_retro / (m_retro - burned))
	gut.p("retro delta-v %.1f m/s (rocket equation %.1f, %.1f kg burned)" % [dv, ideal, burned])
	# Propellant burned is set by the sourced thrust and burn and the estimated Isp, motor by motor.
	# The 113 kg RETRO tank is an [estimated] placeholder (mass_properties.json), not a burnout
	# mass, so the tank is not expected to empty exactly at fourth-motor burnout.
	var expected_burn := 0.0
	for motor in rt.systems["retro"].config["motors"]:
		expected_burn += Units.mass_flow(float(motor["thrust_n"]), isp) * float(motor["burn_s"])
	assert_almost_eq(burned, expected_burn, 1.0, "all four motors burned thrust x burn / (Isp g0)")
	assert_lt(burned, capacity, "the placeholder tank keeps a residual")
	assert_almost_eq(dv / ideal, 1.0, 0.03)
	assert_lt(rt.dynamics.mass, m_retro - 100.0, "the burn itself lowered the mass")
	var f := FileAccess.open("res://reference/gemini_te385_retro_motor.json", FileAccess.READ)
	var te385: Dictionary = JSON.parse_string(f.get_as_text())
	var impulse_cc := 4.0 * float(te385["performance"]["total_impulse_ns_crosscheck"])
	var dv_cc := impulse_cc / (m_retro - 0.5 * burned)
	gut.p("retro delta-v vs TE-385 total-impulse cross-check: %.1f m/s" % dv_cc)
	assert_almost_eq(dv / dv_cc, 1.0, 0.03, "four sourced motors over the mean burn mass")
	assert_almost_eq(v_before - rt.dynamics.orbit.v.length(), dv, 12.0)
	# The Mission Report supplies ~46.3 s as historical separation timing;
	# SEDR IV supplies the crew action: the timer illuminates JETT RETRO,
	# then the Command Pilot presses it. Do not make the historical time an
	# automatic state reset.
	_jett_retro_after_cue()
	assert_eq(rt.dynamics.config, "reentry")
	assert_almost_eq(m_retro - rt.dynamics.mass, 320.0, 15.0, "retro section gone")
	assert_false(rt.dynamics.system_available("RETRO"))


func test_entry_interface_matches_analytic_prediction() -> void:
	_align_retro()
	_arm_retro_path()
	_separate_adapter()
	_start_manual_retro()
	_jett_retro_after_cue()
	var el := rt.dynamics.orbit.elements()
	var r_ei := Orbit.RE + 121920.0
	var p: float = el["a"] * (1.0 - el["e"] * el["e"])
	var cos_nu: float = (p / r_ei - 1.0) / float(el["e"])
	assert_between(cos_nu, -1.0, 1.0, "the post-burn orbit reaches entry interface")
	var nu_ei := TAU - acos(cos_nu)
	var t_pred := _time_between(el, el["nu"], nu_ei)
	var t0 := SimClock.get_seconds
	while Bus.get_value("mission.phase") == "coast_to_entry" and SimClock.get_seconds - t0 < 3600.0:
		SimClock.advance(1.0)
	var t_sim := SimClock.get_seconds - t0
	gut.p("entry interface: simulated %.0f s after retro-section jettison, analytic %.0f s" % [t_sim, t_pred])
	assert_eq(Bus.get_value("mission.phase"), "reentry")
	assert_true(Bus.get_value("mission.event.entry_interface"))
	assert_almost_eq(t_sim, t_pred, 30.0)
	assert_almost_eq(rt.dynamics.orbit.altitude(), 121920.0, 150.0)


static func _time_between(el: Dictionary, nu0: float, nu1: float) -> float:
	var e: float = el["e"]
	var n := sqrt(Orbit.MU / pow(el["a"], 3))
	var m0 := _mean_anomaly(e, nu0)
	var m1 := _mean_anomaly(e, nu1)
	return fposmod(m1 - m0, TAU) / n


static func _mean_anomaly(e: float, nu: float) -> float:
	var ea := 2.0 * atan2(sqrt(1.0 - e) * sin(nu / 2.0), sqrt(1.0 + e) * cos(nu / 2.0))
	return ea - e * sin(ea)


func test_auto_retrofire_at_tr_when_armed() -> void:
	var tr := SimClock.get_seconds + 20.0
	rt.mission.data["retrofire_get_s"] = tr
	_arm_retro_path()
	# Current GET is already inside the S/C-3/4 TR-30 cue window.
	SimClock.advance(0.05)
	assert_eq(int(Bus.get_value("seq.ind.arm_auto_retro", 0)), 1)
	_pulse("ctl.seq.arm_auto_retro")
	assert_eq(int(Bus.get_value("seq.ind.arm_auto_retro", 0)), 2)
	SimClock.advance(10.0)
	assert_eq(Bus.get_value("mission.phase"), "retro_prep", "not yet TR")
	SimClock.advance(11.0)
	assert_eq(Bus.get_value("mission.phase"), "retrofire")
	assert_almost_eq(Bus.get_value("mission.event_get.retro_1"), tr, 0.1)


func test_retro_state_survives_checkpoint_mid_burn() -> void:
	_align_retro()
	_arm_retro_path()
	_separate_adapter()
	_start_manual_retro()
	SimClock.advance(8.0)
	var snap := SimRuntime.to_json(rt.snapshot())
	SimClock.advance(30.0)
	var dv_ref: float = Bus.get_value("retro.delta_v_mps")
	Bus.reset()
	SimClock.reset()
	var rt2 := SimRuntime.build(self, "", false)
	autofree(rt2.dynamics)
	autofree(rt2.sequencer)
	for k in rt2.systems:
		autofree(rt2.systems[k])
	rt2.restore(SimRuntime.from_json(snap))
	assert_true(Bus.get_value("mission.event.retro_3", false), "second motor (3) already fired at the checkpoint")
	SimClock.advance(0.02)
	assert_true(Bus.get_value("retro.motor.retro_3.on"), "motor 3 still burning after restore")
	SimClock.advance(30.0)
	assert_almost_eq(Bus.get_value("retro.delta_v_mps"), dv_ref, 1e-4)
	assert_true(Bus.get_value("retro.complete"))
