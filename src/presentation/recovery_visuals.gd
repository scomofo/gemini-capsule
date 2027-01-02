## Main parachute as seen from the fixed cabin, in metres. Recovery owns
## deployment stages and the crew's single-point / two-point / release events.
## Only the main enters the nominal hatch view on two-point suspension.
##
## SEDR 300 Vol I XII, pp. 12-15..18, Figs. 12-8..10: 72 orange/white gores,
## 58 ft projected span by 22 ft depth (84.2 ft nominal fabric diameter),
## suspension line, integral riser and bridle dimensions. Profiles between
## those landmarks, seam relief, attachment offsets and colours are estimates.
## This is a kinematic view of the attached assembly, without opening loads,
## wind, detached hardware trajectories or canopy dynamics on the water.
extends Node3D

const INCH := CabinStations.METRES_PER_INCH
const FOOT := 12.0 * INCH
const GORES := 72
const OPEN_RADIUS := 29.0 * FOOT
const REEFED_RADIUS := 0.105 * 42.1 * FOOT
const LINE_LENGTH := 949.6 * INCH
const RISER_LENGTH := 3.25 * FOOT
const FORWARD_LENGTH := 85.0 * INCH
const AFT_LENGTH := 106.0 * INCH
const RCS_FACE := 201.47  # McDonnell 52-00103 Rev B, R&R aft station.
const AFT_ANCHOR := 114.0  # Estimated position of the disconnect near the hoist loop.
const WEBBING := Color(0.57, 0.52, 0.41)

var _canopy: MeshInstance3D
var _riser: MeshInstance3D
var _forward: MeshInstance3D
var _aft: MeshInstance3D
var _main: Dictionary
var visual_level := 1.0


func _ready() -> void:
	_main = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/spacecraft/aero.json"))["chutes"]["main"]
	update_from_bus()


func _process(_delta: float) -> void:
	update_from_bus()


func update_from_bus() -> void:
	# No independent timer or retained deployment state. This also handles
	# paused checkpoint loads, skipped frames and a return to an earlier phase.
	var stage: String = Bus.get_value("recovery.main_stage", "stowed")
	visible = stage in ["reefed", "disreefing", "open"]
	if not visible:
		return
	if _canopy == null:
		_build()
	var age := SimClock.get_seconds - float(Bus.get_value("mission.event_get.main", SimClock.get_seconds))
	var ramp := float(_main["inflate_s"])
	var inflation := smoothstep(0.0, ramp, age) if stage == "reefed" else 1.0
	var spread := smoothstep(0.0, ramp, age - float(_main["disreef_after_s"]))
	if _canopy.get_blend_shape_value(0) != spread:
		_canopy.set_blend_shape_value(0, spread)
	var nose_z := CabinStations.cabin_z(RCS_FACE)
	var joint := Vector3(0, 0, nose_z)
	var axis := Vector3.FORWARD
	var hang = Bus.get_value("recovery.hang_deg")
	_forward.visible = hang != null
	_aft.visible = hang != null
	if hang != null:
		var front := Vector3(0, 0.49, nose_z)
		var rear := Vector3(0, CabinStations.oml_radius(AFT_ANCHOR), CabinStations.cabin_z(AFT_ANCHOR))
		# Intersect two circles in the longitudinal plane. Choose the point
		# above the capsule, preserving both bridle lengths.
		var span := rear - front
		var along := (FORWARD_LENGTH ** 2 - AFT_LENGTH ** 2 + span.length_squared()) / (2.0 * span.length())
		var height := sqrt(FORWARD_LENGTH ** 2 - along ** 2)
		joint = front + span.normalized() * along + span.normalized().cross(Vector3.RIGHT) * height
		_place_strap(_forward, front, joint)
		_place_strap(_aft, rear, joint)
		# _hang_attitude measures nose elevation above the local horizontal.
		axis = Vector3.UP.rotated(Vector3.RIGHT, -deg_to_rad(float(hang)) + _settling_angle())
	var root := joint + axis * RISER_LENGTH
	_place_strap(_riser, joint, root)
	# Extend the lines before the bag opens. Avoid zero-scale mesh transforms.
	var radial := lerpf(0.02, 1.0, inflation)
	var length := lerpf(0.08, 1.0, smoothstep(0.0, 0.25 * ramp, age))
	var basis := Basis(Vector3.RIGHT, axis, Vector3.RIGHT.cross(axis))
	_canopy.transform = Transform3D(basis, root).scaled_local(Vector3(radial, length, radial))


## An estimated, damped settling motion of the suspended canopy after LDG ATT.
## Swing the intact riser about the bridle joint. Neither the flight attitude
## nor either camera follows this kinematic effect.
func _settling_angle() -> float:
	var event = Bus.get_value("mission.event_get.landing_att")
	if event == null or visual_level <= 0.0 or Bus.get_value("dyn.landed", false):
		return 0.0
	var elapsed := maxf(0.0, SimClock.get_seconds - float(event))
	var frequency := sqrt(Units.G0 / (LINE_LENGTH + RISER_LENGTH))
	return visual_level * deg_to_rad(1.8) * sin(frequency * elapsed) * exp(-elapsed / 12.0)


func _build() -> void:
	_canopy = MeshInstance3D.new()
	_canopy.name = "MainCanopy"
	_canopy.mesh = _canopy_mesh()
	# The canopy is well outside the cabin's tight directional shadow range.
	_canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_canopy)
	var strap := BoxMesh.new()
	var web := StandardMaterial3D.new()
	web.albedo_color = WEBBING
	strap.material = web
	_riser = _strap("IntegralRiser", strap)
	_forward = _strap("ForwardBridle", strap)
	_aft = _strap("AftBridle", strap)


func _strap(label: String, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	add_child(part)
	return part


static func _place_strap(part: MeshInstance3D, start: Vector3, end: Vector3) -> void:
	var axis := end - start
	var basis := Basis(Vector3.RIGHT * 0.055, axis, Vector3.RIGHT.cross(axis.normalized()) * 0.012)
	part.transform = Transform3D(basis, (start + end) * 0.5)


static func _canopy_mesh() -> ArrayMesh:
	# One surface for all fabric and suspension lines. The GPU interpolates
	# matching vertices, so no mesh is rebuilt while the skirt opens.
	var mesh := ArrayMesh.new()
	# Both profiles contain absolute positions. Interpolate between them so
	# opening the canopy does not add a second suspension-line length.
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var reefed := _profile(false)
	var opened := _profile(true)
	var target := []
	target.resize(Mesh.ARRAY_MAX)
	target[Mesh.ARRAY_VERTEX] = opened[Mesh.ARRAY_VERTEX]
	target[Mesh.ARRAY_NORMAL] = opened[Mesh.ARRAY_NORMAL]
	mesh.add_blend_shape("Disreef")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, reefed, [target])
	# Light reaches the underside through the thin nylon. A diffuse
	# transmission term keeps its apparent brightness tied to the Sun.
	var fabric := ShaderMaterial.new()
	fabric.shader = Shader.new()
	fabric.shader.code = """
shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec3 orange : source_color = vec3(0.96, 0.29, 0.045);
uniform vec3 white : source_color = vec3(0.95, 0.93, 0.86);
uniform vec3 cord : source_color = vec3(0.57, 0.52, 0.41);
void fragment() {
	vec2 pixel = max(fwidth(UV), vec2(0.0001));
	vec2 seam = min(fract(UV), 1.0 - fract(UV)) / pixel;
	float band = mod(floor(UV.x), 2.0);
	// Blend adjacent panels at the vent when narrower than a pixel.
	band = mix(band, 0.5, smoothstep(0.45, 1.0, pixel.x));
	float reinforcement = 0.78 + 0.22 * smoothstep(0.0, 1.0, min(seam.x, seam.y));
	ALBEDO = UV.y < 0.0 ? cord : mix(orange, white, band) * reinforcement;
	ROUGHNESS = 0.95;
}
void light() {
	float cosine = dot(NORMAL, LIGHT);
	float nylon = max(cosine, 0.0) + 0.56 * max(-cosine, 0.0);
	DIFFUSE_LIGHT += ATTENUATION * LIGHT_COLOR * (0.10 + 0.90 * nylon) / PI;
}
"""
	mesh.surface_set_material(0, fabric)
	return mesh


static func _profile(opened: bool) -> Array:
	var radius := OPEN_RADIUS if opened else REEFED_RADIUS
	var skirt := sqrt(LINE_LENGTH ** 2 - radius ** 2)
	var depth := 22.0 * FOOT if opened else 18.0
	# Rings run from skirt to vent. The reefed bag bulges near the crown.
	var widths := [1.0, 1.01, 0.97, 0.89, 0.78, 0.62, 0.42, 0.04] if opened else [1.0, 1.07, 1.2, 1.38, 1.57, 1.72, 1.5, 0.24]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for gore in GORES:
		var angle := TAU * gore / GORES
		var radial := Vector3(cos(angle), 0, sin(angle))
		var half_width := radial.cross(Vector3.UP) * 0.005
		var line_end := radial * radius + Vector3.UP * skirt
		_quad(st, -half_width, half_width, line_end + half_width, line_end - half_width, Vector2(0, -2))
		var previous: Array[Vector3] = []
		for i in widths.size():
			var t := float(i) / (widths.size() - 1)
			var y := skirt + depth * (sin(t * PI * 0.5) if opened else t)
			var r := radius * float(widths[i])
			var arc: Array[Vector3] = []
			for j in 3:
				var a := angle + TAU * (j * 0.5) / GORES
				var billow := 0.012 * r if j == 1 else 0.0
				arc.append(Vector3(cos(a) * (r + billow), y - billow, sin(a) * (r + billow)))
			if i > 0:
				for j in 2:
					_quad(st, previous[j], previous[j + 1], arc[j + 1], arc[j], Vector2(gore + j * 0.5, i - 1))
			previous = arc
	st.generate_normals()
	return st.commit_to_arrays()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Vector2) -> void:
	var points := [a, b, c, d]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv + Vector2(0.5 if i == 1 or i == 2 else 0.0, 1.0 if i >= 2 else 0.0))
		st.add_vertex(points[i])
