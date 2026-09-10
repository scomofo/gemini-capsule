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


func test_only_drawing_evidence_can_produce_m3c_pass_or_fail() -> void:
	var good := {"max_abs_m": 0.006}
	var bad := {"max_abs_m": 0.014}
	assert_eq(QA.acceptance_status(good, 0.010, "synthetic"), "CALIBRATION_ONLY")
	assert_eq(QA.acceptance_status(good, 0.010, "estimated"), "CALIBRATION_ONLY")
	assert_eq(QA.acceptance_status(good, 0.010, "drawing"), "PASS")
	assert_eq(QA.acceptance_status(bad, 0.010, "drawing"), "FAIL")
