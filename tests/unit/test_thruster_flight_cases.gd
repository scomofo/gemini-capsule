## Gemini IV flight-derived thruster cases (THRUSTER_VALIDATION.md §4),
## driven from assets/data/spacecraft/thruster_flight_cases.json. Sourced
## figures are asserted; structural cases assert sign/order and print the
## values the report transcription will be compared against.
extends GutTest

const FIXTURE := "res://assets/data/spacecraft/thruster_flight_cases.json"
const FTLBF_PER_NM := 1.0 / (4.4482216152605 * 0.3048)

var _table: ThrusterTable
var _mass: MassProperties
var _cases: Dictionary


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	_table = ThrusterTable.load_default()
	_mass = MassProperties.load_default()
	var f := FileAccess.open(FIXTURE, FileAccess.READ)
	_cases = JSON.parse_string(f.get_as_text())


func _case(id: String) -> Dictionary:
	for c in _cases["cases"]:
		if c["id"] == id:
			return c
	return {}


## Mass state (cg, inertia) of a case's condition at its reference load.
func _state(c: Dictionary) -> Dictionary:
	var ref: Dictionary = _mass.data["configurations"][c["condition"]]["reference"]
	return _mass.compute(c["condition"], ref["propellant_kg"])


## Resolve a fire spec (array of ids, or "group@SYSTEM") to ids, dropping failed jets.
func _ids(spec: Variant, failed: Array) -> Array:
	var out := []
	if spec is String:
		var parts := (spec as String).split("@")
		out = _table.group_in_system(parts[0], parts[1])
	else:
		out = Array(spec)
	return out.filter(func(id): return not failed.has(id))


func _torque(ids: Array, cg: Vector3) -> Vector3:
	var t := Vector3.ZERO
	for id in ids:
		t += _table.torque(id, cg)
	return t


func _accel_deg_s2(ids: Array, st: Dictionary) -> Vector3:
	var tq := _torque(ids, st["cg"])
	var i: Vector3 = st["inertia"]
	return Vector3(rad_to_deg(tq.x / i.x), rad_to_deg(tq.y / i.y), rad_to_deg(tq.z / i.z))


func test_fixture_covers_the_five_documented_cases() -> void:
	var ids := []
	for c in _cases["cases"]:
		ids.append(c["id"])
		assert_true(["sourced", "structural", "transcription_pending"].has(c["status"]), c["id"])
		assert_true(_mass.has_configuration(c["condition"]), c["id"] + " condition")
		for f in c.get("failed", []):
			assert_true(_table.thrusters.has(f), c["id"] + " failed jet " + str(f))
	assert_eq(ids, ["THR-SC4-01", "THR-SC4-02", "THR-SC4-03", "THR-SC4-04", "THR-SC4-05"])


func test_thr_sc4_01_tca9_failed_tca10_against_pitch_pair() -> void:
	var c := _case("THR-SC4-01")
	assert_eq(c["status"], "sourced")
	var st := _state(c)
	var failed: Array = c["failed"]
	var tol := float(c["expect"]["tolerance_ftlbf"])
	var got := {}
	for k in c["fire"]:
		got[k] = _torque(_ids(c["fire"][k], failed), st["cg"]).y * FTLBF_PER_NM
		var want := float(c["expect"]["torque_pitch_ftlbf"][k])
		assert_almost_eq(got[k], want, tol, "%s pitch torque ft·lbf" % k)
	gut.p("THR-SC4-01: TCA 10 %+.0f, pitch pair %+.0f, complement %+.0f ft·lbf" % [got["tca10"], got["pitch_pair"], got["complement"]])
	# The failed jet really is inert in the dynamics, not just in the fixture.
	assert_true(_ids(["oams_9", "oams_10"], failed) == ["oams_10"])


func test_thr_sc4_02_rcs_operational_check_rows() -> void:
	var c := _case("THR-SC4-02")
	var st := _state(c)
	var lo := float(c["expect"]["dominant_deg_s2_range"][0])
	var hi := float(c["expect"]["dominant_deg_s2_range"][1])
	var axis_of := {"pitch": 1, "roll": 0, "yaw": 2}
	for row in c["rows"]:
		var cmd: String = row["command"]
		var ids := _table.group_in_system(cmd, row["system"])
		var a := _accel_deg_s2(ids, st)
		var ax: int = axis_of[cmd.substr(0, cmd.length() - 1)]
		var sgn := 1.0 if cmd.ends_with("+") else -1.0
		gut.p("THR-SC4-02 %s %s: pitch %.2f roll %.2f yaw %.2f deg/s²" % [row["system"], cmd, a.y, a.x, a.z])
		assert_between(absf(a[ax]), lo, hi, "%s %s dominant-axis acceleration" % [row["system"], cmd])
		assert_gt(a[ax] * sgn, 0.0, "%s %s sign" % [row["system"], cmd])
		if row["expected_deg_s2"] != null:
			var e: Array = row["expected_deg_s2"]
			assert_almost_eq(a.y, float(e[0]), 0.5, cmd + " pitch vs report")
			assert_almost_eq(a.x, float(e[1]), 0.5, cmd + " roll vs report")
			assert_almost_eq(a.z, float(e[2]), 0.5, cmd + " yaw vs report")


func test_thr_sc4_03_failed_pitch_jet_couples_into_roll() -> void:
	var c := _case("THR-SC4-03")
	var st := _state(c)
	var intact := _accel_deg_s2(_ids(c["fire"]["pitch_up"], []), st)
	var degraded := _accel_deg_s2(_ids(c["fire"]["pitch_up"], c["failed"]), st)
	gut.p("THR-SC4-03: intact pitch %.2f roll %.3f; with %s failed pitch %.2f roll %.3f deg/s²" % [
		intact.y, intact.x, c["failed"][0], degraded.y, degraded.x])
	var ratio := absf(degraded.x) / absf(degraded.y)
	assert_gt(ratio, float(c["expect"]["min_coupling_ratio"]), "substantial roll from the surviving jet")
	assert_lt(absf(intact.x) / absf(intact.y), 0.05, "the intact pair is nearly pure pitch")
	var r: Array = c["expect"]["authority_ratio_vs_intact"]
	assert_between(degraded.y / intact.y, float(r[0]), float(r[1]), "roughly half the pitch authority")
	# Sign: the surviving jet's lateral offset sets the roll direction.
	var survivor: Array = _ids(c["fire"]["pitch_up"], c["failed"])
	var expected_sign := signf(_table.torque(survivor[0], st["cg"]).x)
	assert_eq(signf(degraded.x), expected_sign)


func test_thr_sc4_04_yaw_to_roll_coupling_from_cg_offset() -> void:
	var c := _case("THR-SC4-04")
	var st := _state(c)
	var cg: Vector3 = st["cg"]
	assert_almost_eq(cg.z, Units.inch_to_m(1.58), 1e-4, "re-entry CG offset toward the crew's feet")
	for k in c["fire"]:
		var ids := _ids(c["fire"][k], [])
		var tq := _torque(ids, cg)
		# Analytic: the pair's roll torques cancel about z=0 and leave 2*cg_z*F_y.
		var fy := 0.0
		for id in ids:
			fy += _table.force(id).y
		assert_almost_eq(tq.x, cg.z * fy, 1e-4, k + " roll torque = cg_z * sum(F_y)")
		var ratio := absf(tq.x) / absf(tq.z)
		gut.p("THR-SC4-04 %s: yaw %.1f N·m, coupled roll %.2f N·m (%.1f%%)" % [k, tq.z, tq.x, ratio * 100.0])
		assert_gt(ratio, float(c["expect"]["min_coupling_ratio"]), k + " measurable roll coupling")
		assert_eq(signf(tq.x), signf(cg.z * fy), k + " coupling sign")
	# Without the offset the coupling vanishes: the check is really about the CG.
	var flat := _torque(_ids(c["fire"]["yaw_right"], []), Vector3(cg.x, cg.y, 0.0))
	assert_almost_eq(flat.x, 0.0, 1e-6)


func test_thr_sc4_05_single_oams_firing_rate_change() -> void:
	var c := _case("THR-SC4-05")
	var dyn := Dynamics.new()
	add_child_autofree(dyn)
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(dyn)
	var id: String = c["fire"]["single"][0]
	var burn := float(c["burn_s"])
	var w0 := dyn.attitude.omega
	Bus.set_value("prop.thruster.%s.cmd" % id, true)
	SimClock.advance(burn)
	Bus.set_value("prop.thruster.%s.cmd" % id, false)
	SimClock.advance(0.5)
	var dw := dyn.attitude.omega - w0
	# Analytic impulse: torque * burn, with the ramp-up lost and the tail-off gained.
	var tq := _table.torque(id, dyn.cg)
	var eff := burn - dyn.TAU_ON + dyn.TAU_OFF
	var i: Vector3 = dyn.attitude.inertia
	var pred := Vector3(tq.x / i.x, tq.y / i.y, tq.z / i.z) * eff
	gut.p("THR-SC4-05 %s %.1f s: Δrate roll %.3f pitch %.3f yaw %.3f deg/s (analytic %.3f %.3f %.3f)" % [
		id, burn, rad_to_deg(dw.x), rad_to_deg(dw.y), rad_to_deg(dw.z), rad_to_deg(pred.x), rad_to_deg(pred.y), rad_to_deg(pred.z)])
	var tol := float(c["expect"]["rate_change_matches_analytic_within"])
	assert_almost_eq((dw - pred).length() / pred.length(), 0.0, tol, "vector rate change vs torque/inertia")
	if c["expect"]["observed_deg_s"] != null:
		var o: Array = c["expect"]["observed_deg_s"]
		assert_almost_eq(rad_to_deg(dw.y), float(o[0]), 0.2, "pitch vs report")


func test_failed_thruster_is_inert_and_survives_snapshot() -> void:
	var dyn := Dynamics.new()
	add_child_autofree(dyn)
	Mission.load_file("res://assets/data/missions/gemini_4/mission.json").start_in_orbit(dyn)
	dyn.failed_thrusters = ["oams_9"]
	Bus.set_value("prop.thruster.oams_9.cmd", true)
	Bus.set_value("prop.thruster.oams_10.cmd", true)
	SimClock.advance(0.5)
	assert_almost_eq(dyn.level["oams_9"], 0.0, 1e-9, "failed jet never fires")
	assert_gt(dyn.level["oams_10"], 0.9)
	assert_gt(dyn.attitude.omega.y, 0.0, "TCA 10 alone pitches nose-up (the +340 ft·lbf case) instead of translating cleanly")
	var d := dyn.snapshot()
	assert_eq(d["failed"], ["oams_9"])
	dyn.failed_thrusters = []
	dyn.restore(d)
	assert_eq(dyn.failed_thrusters, ["oams_9"])
