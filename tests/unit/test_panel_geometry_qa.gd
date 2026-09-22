## M3C calibration tests: the panel overlay math must recover physical edge
## errors after a perspective round trip without granting authority to a
## synthetic drawing.
extends GutTest

const QA := preload("res://src/qa/panel_geometry_qa.gd")
const DATUM_SCRIPT := preload("res://src/cabin/cabin_datum.gd")

var _datum: CabinDatum
var _panel: Dictionary
var _panel_xf: Transform3D
var _camera_xf: Transform3D
const VIEWPORT := Vector2(1600.0, 900.0)
const FOV_DEG := 68.0


func before_each() -> void:
	_datum = DATUM_SCRIPT.new()
	for p in _datum.panels:
		if p["name"] == "LeftInstrumentPanel":
			_panel = p
			break
	assert_false(_panel.is_empty())
	_panel_xf = DATUM_SCRIPT.panel_transform(_panel)
	_camera_xf = Transform3D(Basis.IDENTITY, _datum.eye_point_cmd)


func test_projection_round_trip_recovers_panel_coordinates() -> void:
	var local_points := PackedVector2Array([
		Vector2(-0.14, -0.16),
		Vector2(0.13, -0.12),
		Vector2(0.08, 0.15),
	])
	var screen := QA.project_panel_points(local_points, _panel_xf, _camera_xf, FOV_DEG, VIEWPORT)
	for i in local_points.size():
		var recovered: Vector2 = QA.screen_to_panel_local(screen[i], _panel_xf, _camera_xf, FOV_DEG, VIEWPORT)
		assert_almost_eq(recovered.distance_to(local_points[i]), 0.0, 1.0e-6,
			"perspective round trip point %d" % i)


func test_synthetic_rectangle_offsets_survive_projection() -> void:
	# Intentionally wrong drawing: 12 mm wide on the left, 7 mm on the
	# right, 4 mm low, and 9 mm high relative to the blockout.
	var expected := {"left": -0.012, "right": 0.007, "bottom": -0.004, "top": 0.009}
	var drawing_edges := QA.rectangle_edges_local(_panel["size"], expected)
	var screen_edges := QA.project_edges(drawing_edges, _panel_xf, _camera_xf, FOV_DEG, VIEWPORT)
	var report := QA.measure_edge_offsets(screen_edges, _panel["size"], _panel_xf,
		_camera_xf, FOV_DEG, VIEWPORT)
	for edge in expected:
		assert_almost_eq(float(report["edges"][edge]["mean_m"]), float(expected[edge]), 1.0e-6, edge)
	assert_almost_eq(float(report["max_abs_m"]), 0.012, 1.0e-6)


func test_skew_is_not_hidden_by_mean_edge_error() -> void:
	var edges := QA.rectangle_edges_local(_panel["size"])
	var half: Vector2 = _panel["size"] * 0.5
	edges["top"] = PackedVector2Array([
		Vector2(-half.x, half.y + 0.003),
		Vector2(half.x, half.y + 0.011),
	])
	var screen_edges := QA.project_edges(edges, _panel_xf, _camera_xf, FOV_DEG, VIEWPORT)
	var report := QA.measure_edge_offsets(screen_edges, _panel["size"], _panel_xf,
		_camera_xf, FOV_DEG, VIEWPORT)
	assert_almost_eq(float(report["edges"]["top"]["mean_m"]), 0.007, 1.0e-6)
	assert_almost_eq(float(report["edges"]["top"]["skew_m"]), 0.008, 1.0e-6)
	assert_almost_eq(float(report["edges"]["top"]["max_abs_m"]), 0.011, 1.0e-6)


func _declared_evidence() -> Dictionary:
	# Synthetic metadata used only to exercise the review contract.
	return {"source_id": "TEST-DRAWING", "locator": "test sheet 1", "spacecraft": "SC-4",
		"effectivity_locator": "test effectivity note", "frame_mapping": "test cabin frame",
		"pose_locator": "test installation view"}


func test_source_label_alone_cannot_claim_acceptance() -> void:
	var good := {"max_abs_m": 0.006}
	for source in ["synthetic", "estimated", "drawing"]:
		assert_eq(QA.acceptance_status(good, 0.010, source), "CALIBRATION_ONLY")
	var evidence := _declared_evidence()
	assert_eq(QA.acceptance_status(good, 0.010, "drawing", evidence, false), "CALIBRATION_ONLY")
	assert_eq(QA.acceptance_status(good, 0.010, "drawing", evidence, true), "PANEL_ENVELOPE_PASS")
	assert_eq(QA.acceptance_status({"max_abs_m": 0.014}, 0.010, "drawing", evidence, true), "PANEL_ENVELOPE_FAIL")
	assert_eq(QA.acceptance_status({"max_abs_m": 0.010}, 0.010, "drawing", evidence, true), "PANEL_ENVELOPE_FAIL", "strictly less than 10 mm")
	for key in evidence:
		var incomplete := evidence.duplicate()
		incomplete.erase(key)
		assert_eq(QA.acceptance_status(good, 0.010, "drawing", incomplete, true), "CALIBRATION_ONLY", key)
	assert_eq(QA.acceptance_status(good, 0.010, "synthetic", evidence, true), "CALIBRATION_ONLY")


func test_independent_reference_pose_exposes_misplaced_panel() -> void:
	var edges := QA.rectangle_edges_local(_panel.size)
	var reference := _panel_xf
	reference.origin += Vector3(0.0, 0.0, 0.10)
	var screen := QA.project_edges(edges, reference, _camera_xf, FOV_DEG, VIEWPORT)
	var local_only := QA.measure_edge_offsets(screen, _panel.size, reference, _camera_xf, FOV_DEG, VIEWPORT)
	assert_almost_eq(float(local_only.max_abs_m), 0.0, 1e-6, "size-only check misses placement")
	var placement := QA.measure_panel_placement(_panel.size, _panel_xf, edges, reference)
	assert_almost_eq(float(placement.max_abs_m), 0.10, 1e-6)
	assert_almost_eq(float(placement.centre_distance_m), 0.10, 1e-6)
	assert_eq(QA.acceptance_status(placement, 0.010, "drawing", _declared_evidence(), true), "PANEL_ENVELOPE_FAIL")


func test_rotation_error_is_detected_even_with_matching_centre_and_size() -> void:
	var edges := QA.rectangle_edges_local(_panel.size)
	var reference := _panel_xf
	reference.basis = reference.basis * Basis(Vector3.BACK, deg_to_rad(5.0))
	var placement := QA.measure_panel_placement(_panel.size, _panel_xf, edges, reference)
	assert_almost_eq(float(placement.centre_distance_m), 0.0, 1e-6)
	assert_gt(float(placement.max_abs_m), 0.03)
	assert_eq(QA.acceptance_status(placement, 0.010, "drawing", _declared_evidence(), true), "PANEL_ENVELOPE_FAIL")


func test_nonfinite_or_missing_measurement_cannot_pass() -> void:
	for report in [{}, {"max_abs_m": NAN}, {"max_abs_m": INF}, {"max_abs_m": -1}, {"max_abs_m": "0"}]:
		assert_eq(QA.acceptance_status(report, 0.010, "drawing", _declared_evidence(), true), "INVALID_MEASUREMENT")
	for tolerance in [0.0, -0.01, INF, NAN]:
		assert_eq(QA.acceptance_status({"max_abs_m": 0.0}, tolerance, "drawing", _declared_evidence(), true), "INVALID_MEASUREMENT")


func test_tool_spec_rejects_malformed_camera_pose_and_edges() -> void:
	var valid: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/panel_geometry_synthetic.json"))
	assert_eq(QA.validate_spec(valid), "")
	for patch in [{"camera": {"position_m": [0, 1]}}, {"camera": {"vertical_fov_deg": 0}},
			{"camera": {"viewport_px": [0, 900]}}, {"camera": {"rotation_deg": [0, INF, 0]}},
			{"reference_panel": {"centre_m": [0, 0, 0]}}, {"reference_panel": []},
			{"drawing_edges_mm": {}}, {"evidence": []}, {"tolerance_mm": -1}]:
		var invalid := valid.duplicate(true)
		invalid.merge(patch, true)
		assert_ne(QA.validate_spec(invalid), "", str(patch))
	valid.drawing_edges_mm.left = [[0, 0], [0, 0]]
	assert_ne(QA.validate_spec(valid), "")
