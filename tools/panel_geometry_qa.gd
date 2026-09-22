## M3C panel geometry overlay/report generator.
##
## Usage:
##   godot --headless --path . tools/panel_geometry_qa.tscn -- \
##     tests/fixtures/panel_geometry_synthetic.json \
##     build/panel_geometry_qa.json build/panel_geometry_qa.svg
##
## The input contains transcribed physical drawing edges in panel-local mm.
## The SVG is a projected seat-view overlay; the JSON is the metric report.
extends Node

const QA := preload("res://src/qa/panel_geometry_qa.gd")
const CABIN := preload("res://scenes/cabin/cabin_blockout.tscn")


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("panel_geometry_qa: missing spec JSON")
		get_tree().quit(2)
		return
	var spec_path := _filesystem_path(args[0])
	var report_path := _filesystem_path(args[1] if args.size() > 1 else "build/panel_geometry_qa.json")
	var svg_path := _filesystem_path(args[2] if args.size() > 2 else "build/panel_geometry_qa.svg")
	var spec_file := FileAccess.open(spec_path, FileAccess.READ)
	if spec_file == null:
		push_error("panel_geometry_qa: cannot read %s" % spec_path)
		get_tree().quit(2)
		return
	var parsed = JSON.parse_string(spec_file.get_as_text())
	if not parsed is Dictionary:
		push_error("panel_geometry_qa: spec is not a JSON object")
		get_tree().quit(2)
		return
	var spec: Dictionary = parsed
	var input_error := QA.validate_spec(spec)
	if input_error != "":
		push_error("panel_geometry_qa: " + input_error)
		get_tree().quit(2)
		return
	var cabin: Node3D = CABIN.instantiate()
	add_child(cabin)
	var datum: CabinDatum = cabin.datum
	var panel := _panel_by_name(datum.panels, String(spec.get("panel", "")))
	if panel.is_empty():
		push_error("panel_geometry_qa: unknown panel %s" % spec.get("panel", ""))
		get_tree().quit(2)
		return
	var camera_spec: Dictionary = spec.get("camera", {})
	var viewport_px := _vector2(camera_spec.get("viewport_px", [1600.0, 900.0]))
	var fov_deg := float(camera_spec.get("vertical_fov_deg", 68.0))
	var camera_position: Vector3 = datum.eye_point_cmd
	if camera_spec.has("position_m"):
		camera_position = _vector3(camera_spec["position_m"])
	var rotation_deg := _vector3(camera_spec.get("rotation_deg", [0.0, 0.0, 0.0]))
	var camera_basis := Basis.from_euler(Vector3(
		deg_to_rad(rotation_deg.x), deg_to_rad(rotation_deg.y), deg_to_rad(rotation_deg.z)))
	var camera_xf := Transform3D(camera_basis, camera_position)
	var panel_xf := preload("res://src/cabin/cabin_datum.gd").panel_transform(panel)
	var drawing_edges := _drawing_edges_m(spec.get("drawing_edges_mm", {}))
	if drawing_edges.size() != QA.EDGE_NAMES.size():
		push_error("panel_geometry_qa: drawing_edges_mm requires left/right/bottom/top, two endpoints each")
		get_tree().quit(2)
		return
	var independent_pose := spec.has("reference_panel")
	var reference_xf := panel_xf
	if independent_pose:
		var pose: Dictionary = spec.reference_panel
		reference_xf = CabinDatum.panel_transform({"centre": _vector3(pose.centre_m),
			"tilt_deg": pose.tilt_deg, "toe_deg": pose.toe_deg, "roll_deg": pose.roll_deg})
	var drawing_screen := QA.project_edges(drawing_edges, reference_xf, camera_xf, fov_deg, viewport_px)
	var blockout_local := QA.rectangle_edges_local(panel["size"])
	var blockout_screen := QA.project_edges(blockout_local, panel_xf, camera_xf, fov_deg, viewport_px)
	for projected in [drawing_screen, blockout_screen]:
		for edge in QA.EDGE_NAMES:
			for point in projected[edge]:
				if not point.is_finite():
					push_error("panel_geometry_qa: geometry is behind the camera or cannot be projected")
					get_tree().quit(2)
					return
	var measured := QA.measure_edge_offsets(drawing_screen, panel["size"], reference_xf,
		camera_xf, fov_deg, viewport_px)
	var tolerance_mm := float(spec.get("tolerance_mm", 10.0))
	var source_status := String(spec.get("source_status", "synthetic"))
	var placement := QA.measure_panel_placement(panel["size"], panel_xf, drawing_edges, reference_xf)
	var metric: Dictionary = placement if independent_pose else measured
	var evidence: Dictionary = spec.get("evidence", {})
	var gaps := QA.evidence_gaps(source_status, evidence, independent_pose)
	var status := QA.acceptance_status(metric, tolerance_mm / 1000.0, source_status, evidence, independent_pose)
	if status == "INVALID_MEASUREMENT":
		push_error("panel_geometry_qa: nonfinite or invalid measurement")
		get_tree().quit(2)
		return
	var report := {
		"schema": 2,
		"panel": panel["name"],
		"source_id": evidence.get("source_id", spec.get("source_id", "")),
		"source_status": source_status,
		"m3c_acceptance_eligible": false,
		"panel_envelope_acceptance_eligible": gaps.is_empty() and status != "INVALID_MEASUREMENT",
		"evidence_gaps": gaps,
		"evidence": evidence,
		"measurement_scope": "panel_envelope_placement" if independent_pose else "panel_local_edges_only",
		"current_panel": {"centre_m": [panel.centre.x, panel.centre.y, panel.centre.z],
			"size_m": [panel.size.x, panel.size.y], "tilt_deg": panel.tilt_deg,
			"toe_deg": panel.toe_deg, "roll_deg": panel.get("roll_deg", 0.0)},
		"reference_panel": spec.get("reference_panel", null),
		"placement": placement if independent_pose else null,
		"status": status,
		"tolerance_mm": tolerance_mm,
		"max_abs_mm": float(metric["max_abs_m"]) * 1000.0,
		"rms_mm": float(metric["rms_m"]) * 1000.0,
		"edge_offsets_mm": _edge_report_mm(measured["edges"]),
		"camera": {
			"position_m": [camera_position.x, camera_position.y, camera_position.z],
			"rotation_deg": [rotation_deg.x, rotation_deg.y, rotation_deg.z],
			"vertical_fov_deg": fov_deg,
			"viewport_px": [viewport_px.x, viewport_px.y],
		},
		"drawing_edges_screen_px": _screen_edges_json(drawing_screen),
		"blockout_edges_screen_px": _screen_edges_json(blockout_screen),
		"warning": "Overlay measurements do not create geometry authority. Panel-envelope acceptance does not validate the eye point, physical panel silhouette, controls, hatch/window geometry or whole-cabin M3C. Evidence metadata is a reviewer declaration; source documents must still be reviewed.",
	}
	_ensure_parent(report_path)
	_ensure_parent(svg_path)
	var out := FileAccess.open(report_path, FileAccess.WRITE)
	if out == null:
		push_error("panel_geometry_qa: cannot write report")
		get_tree().quit(2)
		return
	out.store_string(JSON.stringify(report, "  ") + "\n")
	var svg := FileAccess.open(svg_path, FileAccess.WRITE)
	if svg == null:
		push_error("panel_geometry_qa: cannot write SVG")
		get_tree().quit(2)
		return
	svg.store_string(_make_svg(viewport_px, blockout_screen, drawing_screen, status,
		String(panel["name"]), tolerance_mm, float(report["max_abs_mm"])))
	print("panel_geometry_qa: %s %s max=%.3f mm -> %s" % [panel["name"], source_status,
		float(report["max_abs_mm"]), status])
	print("panel_geometry_qa: wrote %s and %s" % [report_path, svg_path])
	get_tree().quit(0)


func _panel_by_name(panels: Array[Dictionary], wanted: String) -> Dictionary:
	for panel in panels:
		if String(panel["name"]) == wanted:
			return panel
	return {}


func _drawing_edges_m(raw: Dictionary) -> Dictionary:
	var out := {}
	for edge in QA.EDGE_NAMES:
		if not raw.has(edge) or not raw[edge] is Array or raw[edge].size() != 2:
			return {}
		var a := _vector2(raw[edge][0]) / 1000.0
		var b := _vector2(raw[edge][1]) / 1000.0
		out[edge] = PackedVector2Array([a, b])
	return out


func _edge_report_mm(edges: Dictionary) -> Dictionary:
	var out := {}
	for edge in QA.EDGE_NAMES:
		var row: Dictionary = edges[edge]
		out[edge] = {
			"endpoint_a_mm": float(row["endpoint_a_m"]) * 1000.0,
			"endpoint_b_mm": float(row["endpoint_b_m"]) * 1000.0,
			"mean_mm": float(row["mean_m"]) * 1000.0,
			"skew_mm": float(row["skew_m"]) * 1000.0,
			"max_abs_mm": float(row["max_abs_m"]) * 1000.0,
		}
	return out


func _screen_edges_json(edges: Dictionary) -> Dictionary:
	var out := {}
	for edge in QA.EDGE_NAMES:
		var points: PackedVector2Array = edges[edge]
		out[edge] = [[points[0].x, points[0].y], [points[1].x, points[1].y]]
	return out


func _make_svg(size: Vector2, blockout: Dictionary, drawing: Dictionary, status: String,
		panel_name: String, tolerance_mm: float, max_abs_mm: float) -> String:
	var lines := PackedStringArray()
	lines.append("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\">" % [int(size.x), int(size.y), int(size.x), int(size.y)])
	lines.append("<rect width=\"100%%\" height=\"100%%\" fill=\"#101216\"/>")
	lines.append("<text x=\"24\" y=\"36\" fill=\"white\" font-family=\"monospace\" font-size=\"20\">%s — %s — max %.2f mm / %.2f mm</text>" % [panel_name, status, max_abs_mm, tolerance_mm])
	for edge in QA.EDGE_NAMES:
		lines.append(_svg_line(blockout[edge], "#26c6da", 4.0, 0.95))
		lines.append(_svg_line(drawing[edge], "#ffb300", 2.0, 0.95))
	lines.append("<text x=\"24\" y=\"66\" fill=\"#26c6da\" font-family=\"monospace\" font-size=\"16\">blockout</text>")
	lines.append("<text x=\"124\" y=\"66\" fill=\"#ffb300\" font-family=\"monospace\" font-size=\"16\">drawing</text>")
	lines.append("</svg>")
	return "\n".join(lines) + "\n"


func _svg_line(points: PackedVector2Array, color: String, width: float, opacity: float) -> String:
	return "<line x1=\"%.3f\" y1=\"%.3f\" x2=\"%.3f\" y2=\"%.3f\" stroke=\"%s\" stroke-width=\"%.1f\" opacity=\"%.2f\"/>" % [points[0].x, points[0].y, points[1].x, points[1].y, color, width, opacity]


func _vector2(raw) -> Vector2:
	return Vector2(float(raw[0]), float(raw[1]))


func _vector3(raw) -> Vector3:
	return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))


func _filesystem_path(path: String) -> String:
	if path.is_absolute_path():
		return path
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	return ProjectSettings.globalize_path("res://" + path)


func _ensure_parent(path: String) -> void:
	var parent := path.get_base_dir()
	if not parent.is_empty():
		DirAccess.make_dir_recursive_absolute(parent)
