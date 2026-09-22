## Perspective panel-geometry QA helpers for M3C.
##
## The overlay is deliberately a measurement tool, not a source of geometry.
## Drawing edge points are expressed in the panel's physical XY plane, then
## projected into a seat view. Measurements ray-cast the screen points back
## onto that same plane and report millimetre offsets from the current panel
## rectangle. Synthetic/estimated evidence must never be promoted to an M3C
## acceptance pass; callers provide the evidence status separately.
class_name PanelGeometryQA
extends RefCounted

const EDGE_NAMES = ["left", "right", "bottom", "top"]
const EPSILON := 1.0e-8


static func focal_length_px(vertical_fov_deg: float, viewport_size: Vector2) -> float:
	assert(vertical_fov_deg > 0.0 and vertical_fov_deg < 179.0)
	assert(viewport_size.x > 0.0 and viewport_size.y > 0.0)
	return (viewport_size.y * 0.5) / tan(deg_to_rad(vertical_fov_deg) * 0.5)


## Project one world point through a Godot-style camera (+X right, +Y up,
## camera looking along local -Z) into viewport pixels. INF means behind the
## eye or otherwise non-projectable.
static func project_point(world_point: Vector3, camera_transform: Transform3D,
		vertical_fov_deg: float, viewport_size: Vector2) -> Vector2:
	var local := camera_transform.affine_inverse() * world_point
	var depth := -local.z
	if depth <= EPSILON:
		return Vector2(INF, INF)
	var focal := focal_length_px(vertical_fov_deg, viewport_size)
	return Vector2(
		viewport_size.x * 0.5 + local.x * focal / depth,
		viewport_size.y * 0.5 - local.y * focal / depth)


static func project_panel_points(local_points: PackedVector2Array, panel_transform: Transform3D,
		camera_transform: Transform3D, vertical_fov_deg: float,
		viewport_size: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in local_points:
		out.append(project_point(panel_transform * Vector3(p.x, p.y, 0.0),
			camera_transform, vertical_fov_deg, viewport_size))
	return out


## Return a normalized world-space ray through a viewport pixel.
static func screen_ray_direction(screen_point: Vector2, camera_transform: Transform3D,
		vertical_fov_deg: float, viewport_size: Vector2) -> Vector3:
	var focal := focal_length_px(vertical_fov_deg, viewport_size)
	var local := Vector3(
		(screen_point.x - viewport_size.x * 0.5) / focal,
		-(screen_point.y - viewport_size.y * 0.5) / focal,
		-1.0).normalized()
	return (camera_transform.basis * local).normalized()


## Intersect a screen ray with the physical panel plane. INF means that the
## ray is parallel to the plane or the intersection is behind the camera.
static func screen_to_panel_local(screen_point: Vector2, panel_transform: Transform3D,
		camera_transform: Transform3D, vertical_fov_deg: float,
		viewport_size: Vector2) -> Vector2:
	var ray_origin := camera_transform.origin
	var ray_direction := screen_ray_direction(screen_point, camera_transform,
		vertical_fov_deg, viewport_size)
	var normal := panel_transform.basis.z.normalized()
	var denom := normal.dot(ray_direction)
	if absf(denom) <= EPSILON:
		return Vector2(INF, INF)
	var distance := normal.dot(panel_transform.origin - ray_origin) / denom
	if distance <= EPSILON:
		return Vector2(INF, INF)
	var hit := ray_origin + ray_direction * distance
	var local := panel_transform.affine_inverse() * hit
	return Vector2(local.x, local.y)


## Physical rectangle edges in the panel plane. Optional offsets are useful
## for synthetic calibration fixtures: negative left/bottom and positive
## right/top grow the drawing beyond the current blockout.
static func rectangle_edges_local(size: Vector2, offsets_m: Dictionary = {}) -> Dictionary:
	var half := size * 0.5
	var left: float = -half.x + float(offsets_m.get("left", 0.0))
	var right: float = half.x + float(offsets_m.get("right", 0.0))
	var bottom: float = -half.y + float(offsets_m.get("bottom", 0.0))
	var top: float = half.y + float(offsets_m.get("top", 0.0))
	return {
		"left": PackedVector2Array([Vector2(left, bottom), Vector2(left, top)]),
		"right": PackedVector2Array([Vector2(right, bottom), Vector2(right, top)]),
		"bottom": PackedVector2Array([Vector2(left, bottom), Vector2(right, bottom)]),
		"top": PackedVector2Array([Vector2(left, top), Vector2(right, top)]),
	}


static func project_edges(local_edges: Dictionary, panel_transform: Transform3D,
		camera_transform: Transform3D, vertical_fov_deg: float,
		viewport_size: Vector2) -> Dictionary:
	var out := {}
	for edge in EDGE_NAMES:
		assert(local_edges.has(edge), "missing edge: %s" % edge)
		out[edge] = project_panel_points(local_edges[edge], panel_transform,
			camera_transform, vertical_fov_deg, viewport_size)
	return out


## Compare projected drawing edges with the current blockout rectangle.
## Each edge returns endpoint, mean and skew errors in metres. Skew is the
## difference between endpoint offsets and therefore exposes a rotated or
## non-parallel drawing edge instead of hiding it in the mean.
static func measure_edge_offsets(screen_edges: Dictionary, current_size: Vector2,
		panel_transform: Transform3D, camera_transform: Transform3D,
		vertical_fov_deg: float, viewport_size: Vector2) -> Dictionary:
	var half := current_size * 0.5
	var targets := {"left": -half.x, "right": half.x, "bottom": -half.y, "top": half.y}
	var report := {}
	var overall_max := 0.0
	var sum_sq := 0.0
	var sample_count := 0
	for edge in EDGE_NAMES:
		assert(screen_edges.has(edge), "missing projected edge: %s" % edge)
		var points: PackedVector2Array = screen_edges[edge]
		assert(points.size() == 2, "%s must have two endpoints" % edge)
		var local_a := screen_to_panel_local(points[0], panel_transform, camera_transform,
			vertical_fov_deg, viewport_size)
		var local_b := screen_to_panel_local(points[1], panel_transform, camera_transform,
			vertical_fov_deg, viewport_size)
		var target: float = targets[edge]
		var a_offset := (local_a.x if edge == "left" or edge == "right" else local_a.y) - target
		var b_offset := (local_b.x if edge == "left" or edge == "right" else local_b.y) - target
		var mean := (a_offset + b_offset) * 0.5
		var edge_max := maxf(absf(a_offset), absf(b_offset))
		overall_max = maxf(overall_max, edge_max)
		sum_sq += a_offset * a_offset + b_offset * b_offset
		sample_count += 2
		report[edge] = {
			"endpoint_a_m": a_offset,
			"endpoint_b_m": b_offset,
			"mean_m": mean,
			"skew_m": absf(a_offset - b_offset),
			"max_abs_m": edge_max,
		}
	return {
		"edges": report,
		"max_abs_m": overall_max,
		"rms_m": sqrt(sum_sq / float(sample_count)) if sample_count > 0 else 0.0,
	}


## Compare independent reference and runtime envelopes in the cabin frame.
## Unlike the local-edge round trip, this detects centre/tilt/toe/roll errors.
static func measure_panel_placement(current_size: Vector2, current_transform: Transform3D,
		reference_edges: Dictionary, reference_transform: Transform3D) -> Dictionary:
	var current_edges := rectangle_edges_local(current_size)
	var distances := {}
	var maximum := 0.0
	var sum_sq := 0.0
	for edge in EDGE_NAMES:
		var current: PackedVector2Array = current_edges[edge]
		var reference: PackedVector2Array = reference_edges[edge]
		var values: Array[float] = []
		for i in range(2):
			var a := current_transform * Vector3(current[i].x, current[i].y, 0.0)
			var b := reference_transform * Vector3(reference[i].x, reference[i].y, 0.0)
			var distance := a.distance_to(b)
			values.append(distance)
			maximum = maxf(maximum, distance)
			sum_sq += distance * distance
		distances[edge] = values
	return {"endpoint_distances_m": distances, "max_abs_m": maximum,
		"rms_m": sqrt(sum_sq / 8.0),
		"centre_distance_m": current_transform.origin.distance_to(reference_transform.origin)}


## Metadata is a reviewer declaration, not automatic source authentication.
## A local-size comparison cannot certify panel placement, let alone all M3C.
static func evidence_gaps(source_status: String, evidence: Variant, has_independent_pose: bool) -> Array[String]:
	var info: Dictionary = evidence if evidence is Dictionary else {}
	var gaps: Array[String] = []
	if source_status != "drawing":
		gaps.append("source is not a reviewed drawing transcription")
	if not has_independent_pose:
		gaps.append("independent reference panel pose missing; local edges measure size only")
	for key in ["source_id", "locator", "effectivity_locator", "frame_mapping", "pose_locator"]:
		if not info.get(key) is String or String(info.get(key, "")).strip_edges().is_empty():
			gaps.append("missing evidence." + key)
	if String(info.get("spacecraft", "")) != "SC-4":
		gaps.append("SC-4 applicability not declared")
	return gaps


## This is only panel-envelope acceptance. Whole-cabin/seat-view M3C is a
## separate gate, even when independent dimensioned evidence is available.
static func acceptance_status(report: Dictionary, tolerance_m: float,
		source_status: String, evidence: Variant = {}, has_independent_pose: bool = false) -> String:
	var maximum = report.get("max_abs_m")
	if not (maximum is float or maximum is int) or not is_finite(float(maximum)) \
			or float(maximum) < 0.0 or not is_finite(tolerance_m) or tolerance_m <= 0.0:
		return "INVALID_MEASUREMENT"
	if not evidence_gaps(source_status, evidence, has_independent_pose).is_empty():
		return "CALIBRATION_ONLY"
	# The documented gate is strictly less than 10 mm, not less than or equal.
	return "PANEL_ENVELOPE_PASS" if float(maximum) < tolerance_m else "PANEL_ENVELOPE_FAIL"


static func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _finite_array(value: Variant, count: int) -> bool:
	if not value is Array or value.size() != count:
		return false
	for component in value:
		if not _finite_number(component):
			return false
	return true


## Validate before indexing vectors, building transforms, or projecting.
static func validate_spec(spec: Dictionary) -> String:
	if not spec.get("panel") is String:
		return "panel must be a name"
	var tolerance = spec.get("tolerance_mm", 10.0)
	if not _finite_number(tolerance) or float(tolerance) <= 0.0:
		return "tolerance_mm must be positive and finite"
	if not spec.get("camera", {}) is Dictionary or not spec.get("evidence", {}) is Dictionary:
		return "camera and evidence must be objects"
	var camera: Dictionary = spec.get("camera", {})
	var fov = camera.get("vertical_fov_deg", 68.0)
	if not _finite_number(fov) or float(fov) <= 0.0 or float(fov) >= 179.0:
		return "vertical_fov_deg must be between 0 and 179"
	var viewport = camera.get("viewport_px", [1600, 900])
	if not _finite_array(viewport, 2) or float(viewport[0]) <= 0 or float(viewport[1]) <= 0:
		return "viewport_px must contain two positive finite numbers"
	for key in ["position_m", "rotation_deg"]:
		if camera.has(key) and not _finite_array(camera[key], 3):
			return "camera." + key + " must contain three finite numbers"
	if spec.has("reference_panel"):
		if not spec.reference_panel is Dictionary:
			return "reference_panel must be an object"
		var pose: Dictionary = spec.reference_panel
		if not _finite_array(pose.get("centre_m"), 3):
			return "reference_panel.centre_m must contain three finite numbers"
		for key in ["tilt_deg", "toe_deg", "roll_deg"]:
			if not _finite_number(pose.get(key)):
				return "reference_panel." + key + " must be finite"
	if not spec.get("drawing_edges_mm") is Dictionary:
		return "drawing_edges_mm must be an object"
	for edge in EDGE_NAMES:
		var points = spec.drawing_edges_mm.get(edge)
		if not points is Array or points.size() != 2:
			return edge + " must contain two endpoints"
		for point in points:
			if not _finite_array(point, 2):
				return edge + " endpoints must contain two finite numbers"
		if points[0] == points[1]:
			return edge + " endpoints must be distinct"
	return ""
