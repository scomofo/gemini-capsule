## Source regression for Gemini IV Mission Report MSC-G-R-65-3
## Table 5.1-VIII, p. 5-59: ANGULAR ACCELERATIONS DURING THE RCS SYSTEM TEST.
##
## The checkout occurred at GET 96:35:40, before adapter separation, so the
## vehicle uses the adapter-attached orbit configuration. The report states
## that TCA 5B was inoperative during the pitch-up Ring-B tests.
extends GutTest

const FIXTURE := "res://assets/data/spacecraft/thruster_flight_cases.json"

var table: ThrusterTable
var mass_props: MassProperties
var case: Dictionary


func before_each() -> void:
	Bus.reset()
	SimClock.reset()
	table = ThrusterTable.load_default()
	mass_props = MassProperties.load_default()
	var f := FileAccess.open(FIXTURE, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	for c in data["cases"]:
		if c["id"] == "THR-SC4-02":
			case = c
			break
	assert_false(case.is_empty())


func _state() -> Dictionary:
	var ref: Dictionary = mass_props.data["configurations"][case["condition"]]["reference"]
	return mass_props.compute(case["condition"], ref["propellant_kg"])


func _ids(row: Dictionary) -> Array:
	var ids := []
	for system in row["systems"]:
		ids.append_array(table.group_in_system(row["command"], system))
	var failed: Array = row.get("failed", [])
	return ids.filter(func(id): return not failed.has(id))


## Return [pitch, roll, yaw] deg/s^2 to match the Mission Report table order.
func _accel(ids: Array, state: Dictionary) -> Array:
	var torque := Vector3.ZERO
	for id in ids:
		torque += table.torque(id, state["cg"])
	var inertia: Vector3 = state["inertia"]
	return [
		rad_to_deg(torque.y / inertia.y),
		rad_to_deg(torque.x / inertia.x),
		rad_to_deg(torque.z / inertia.z),
	]


func test_checkout_condition_is_adapter_attached() -> void:
	assert_eq(case["condition"], "orbit")
	assert_almost_eq(float(case["condition_get_s"]), 96.0 * 3600.0 + 35.0 * 60.0 + 40.0, 1e-9)
	assert_true(mass_props.systems_in("orbit").has("OAMS"), "adapter/OAMS still attached at the RCS checkout")


func test_table_5_1_viii_matches_current_model_or_exposes_calibration_debt() -> void:
	var state := _state()
	var tol := float(case["expect"]["report_tolerance_deg_s2"])
	assert_eq(case["report_table_rows"].size(), 5)
	for row in case["report_table_rows"]:
		var ids := _ids(row)
		var got := _accel(ids, state)
		var want: Array = row["expected_deg_s2"]
		gut.p("MR 5.1-VIII ring %s TCA %s: got P/R/Y %.2f %.2f %.2f, report %.2f %.2f %.2f deg/s^2" % [
			row["ring"], str(row["tca"]), got[0], got[1], got[2], float(want[0]), float(want[1]), float(want[2])])
		assert_almost_eq(float(got[0]), float(want[0]), tol, "ring %s TCA %s pitch" % [row["ring"], str(row["tca"])])
		assert_almost_eq(float(got[1]), float(want[1]), tol, "ring %s TCA %s roll" % [row["ring"], str(row["tca"])])
		assert_almost_eq(float(got[2]), float(want[2]), tol, "ring %s TCA %s yaw" % [row["ring"], str(row["tca"])])


func test_ring_b_pitch_up_models_reported_tca_5b_failure() -> void:
	var row: Dictionary = case["report_table_rows"][0]
	assert_eq(row["ring"], "B")
	var tcas: Array = []
	for t in row["tca"]:
		tcas.append(int(t))   # JSON numbers parse as floats
	assert_eq(tcas, [5, 6])
	assert_eq(row["failed"], ["rcsb_5"])
	var ids := _ids(row)
	assert_false(ids.has("rcsb_5"))
	assert_true(ids.has("rcsb_6"))
