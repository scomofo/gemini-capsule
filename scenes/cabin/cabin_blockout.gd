## Generates the cabin from the working datum and source-guided native profiles.
## Geometry remains a provisional photo fit; see PANORAMA_LAYOUT_PASS.md.
@tool
extends Node3D

const PANELS_GLB := "res://assets/models/panels.glb"
const CONTROLLER_VISUALS := preload("res://scenes/controls/controller_visuals.gd")

## Standalone inspection only. Main attaches the two functioning controls.
@export var preview_controllers := true

## Optional authoring/QA scene; shipped builds use PANELS_GLB.
@export var panels_scene: PackedScene

@export var datum: CabinDatum:
	set(value):
		datum = value
		if is_inside_tree():
			rebuild()
## Tint pilot-side (unreachable) plates for the M1 reach inspection. Off
## for captures and the shipped look (ART_PIPELINE.md: QA materials never ship).
@export var qa_reach_tint: bool = false

var _wall_mat := ShaderMaterial.new()
var _bulkhead_mat: Material
var _panel_mat: Material
var _unreachable_mat: Material
var _seat_mat: Material
var _webbing_mat: Material
var _buckle_mat: Material
var _hose_mat: Material
var _cable_mat: Material
var _hatch_mat: Material
var _window_mat: Material
var _panel_mounts: Dictionary = {}
var _bezel_mat: Material

# Estimated presentation only. Not a drawing dimension.
const PANEL_LIP_WIDTH := 0.007
const PANEL_LIP_DEPTH := 0.003
const VESSEL_SEGMENTS := 48
const WINDOW_FRAME_WIDTH := 0.008
const WINDOW_FRAME_DEPTH := 0.006
const WEB_W := 0.038
const WEB_T := 0.004
const HOSE_R := 0.014
const CABLE_R := 0.005


func _ready() -> void:
	if datum == null:
		datum = CabinDatum.new() # The setter rebuilds when already in the tree.
	else:
		rebuild()


## Shared role materials (CabinMaterials). The wall shader retains the
## delivered maps and adds its local structural bands.
## Called before any build, including one the datum setter triggers
## before _ready.
func _init_materials() -> void:
	if _panel_mat != null:
		return
	_bulkhead_mat = CabinMaterials.get_material("bulkhead")
	_wall_mat.shader = _wall_shader()
	var wall := CabinMaterials.get_material("wall") as StandardMaterial3D
	_wall_mat.set_shader_parameter("albedo", wall.albedo_color)
	_wall_mat.set_shader_parameter("use_material_maps", wall.albedo_texture != null)
	_wall_mat.set_shader_parameter("albedo_map", wall.albedo_texture)
	_wall_mat.set_shader_parameter("roughness_map", wall.roughness_texture)
	_wall_mat.set_shader_parameter("normal_map", wall.normal_texture)
	_wall_mat.set_shader_parameter("material_roughness", wall.roughness)
	_panel_mat = CabinMaterials.get_material("panel_face")
	_unreachable_mat = CabinMaterials.get_material("panel_unreachable") if qa_reach_tint else _panel_mat
	_seat_mat = CabinMaterials.get_material("seat")
	_webbing_mat = CabinMaterials.get_material("webbing")
	_buckle_mat = CabinMaterials.get_material("buckle")
	_hose_mat = CabinMaterials.get_material("hose")
	_cable_mat = CabinMaterials.get_material("cable")
	_hatch_mat = CabinMaterials.get_material("hatch")
	_bezel_mat = CabinMaterials.get_material("bezel")
	# Each pane gets its own glass instance: cabin_presentation tints it
	# with the plasma proxy per window.
	_window_mat = CabinMaterials.get_material("glass")


func rebuild() -> void:
	_init_materials()
	_panel_mounts.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_build_vessel()
	_build_seats()
	_build_centerline_stowage()
	_build_maneuver_handle()
	_build_periscope()
	_build_rear_view()
	_build_cabin_props()
	_build_flood_cans()
	_build_hatches()
	CabinHatchStructure.build(self, datum)
	_build_panels()
	CabinPanelStructure.build(self, datum)
	CabinCentreEquipment.build(self)
	CabinRightEquipment.build(self)
	CabinSideEquipment.build(self)
	CabinOverheadEquipment.build(self)


func _add_mesh(parent: Node, name: String, mesh: Mesh, xf: Transform3D, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.transform = xf
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_vessel() -> void:
	var vessel := Node3D.new()
	vessel.name = "PressureVessel"
	add_child(vessel)
	_add_mesh(vessel, "ConeWall", _vessel_wall(), Transform3D.IDENTITY, _wall_mat)
	var aft := CylinderMesh.new()
	aft.top_radius = datum.aft_radius
	aft.bottom_radius = datum.aft_radius
	aft.height = 0.01
	aft.radial_segments = VESSEL_SEGMENTS
	_add_mesh(vessel, "AftBulkhead", aft, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, datum.aft_z)), _bulkhead_mat)
	var fwd := CylinderMesh.new()
	fwd.top_radius = datum.forward_radius
	fwd.bottom_radius = datum.forward_radius
	fwd.height = 0.01
	fwd.radial_segments = VESSEL_SEGMENTS
	_add_mesh(vessel, "ForwardBulkhead", fwd, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, datum.forward_z)), _bulkhead_mat)


## Cut the fixed hatch bays into the cone, independent of leaf motion.
## A rectangular cut sits under each formed frame; the actual lip, bezel
## and pane define the visible window. Splaying the returns from the design
## eye is a construction fit, not a measured inner mould line.
func _vessel_wall() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces: Array[PackedVector3Array] = []
	for i in VESSEL_SEGMENTS:
		var a := Vector2.from_angle(TAU * i / VESSEL_SEGMENTS)
		var b := Vector2.from_angle(TAU * ((i + 1) % VESSEL_SEGMENTS) / VESSEL_SEGMENTS)
		faces.append(PackedVector3Array([
			Vector3(a.x * datum.forward_radius, a.y * datum.forward_radius, datum.forward_z),
			Vector3(b.x * datum.forward_radius, b.y * datum.forward_radius, datum.forward_z),
			Vector3(b.x * datum.aft_radius, b.y * datum.aft_radius, datum.aft_z),
			Vector3(a.x * datum.aft_radius, a.y * datum.aft_radius, datum.aft_z)]))
	for side in [-1.0, 1.0]:
		faces = _cut_hatch(st, faces, side)
	var slope := (datum.aft_radius - datum.forward_radius) / (datum.aft_z - datum.forward_z)
	for face in faces:
		var start := atan2(face[0].y, face[0].x)
		for i in range(1, face.size() - 1):
			# The cone is seen from inside. Unwrap U across the angular seam.
			for point: Vector3 in [face[0], face[i], face[i + 1]]:
				var radial := Vector2(point.x, point.y).normalized()
				var angle := start + wrapf(radial.angle() - start, -PI, PI)
				st.set_normal(Vector3(-radial.x, -radial.y, slope).normalized())
				st.set_uv(Vector2(angle / TAU, inverse_lerp(datum.forward_z, datum.aft_z, point.z)))
				st.add_vertex(point)
	st.generate_tangents()
	st.index()
	return st.commit()


func _cut_hatch(st: SurfaceTool, faces: Array[PackedVector3Array], side: float) -> Array[PackedVector3Array]:
	var eye := datum.eye_point_cmd
	eye.x = absf(eye.x) * side
	var origin := datum.hatch_centre_cmd
	origin.x = absf(origin.x) * side
	var frame := Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(datum.hatch_tilt_deg)), origin)
	var hatch_plane := Plane(frame.basis.y, origin)
	var half := datum.hatch_size * 0.5 - Vector2.ONE * CabinHatchStructure.FRAME_WIDTH
	var corners := CabinWindowOutline.rect(half * 2.0)
	var planes: Array[Plane] = []
	for i in corners.size():
		var a := frame * Vector3(corners[i].x, 0, corners[i].y)
		var b := frame * Vector3(corners[i - 1].x, 0, corners[i - 1].y)
		var plane := Plane(eye, a, b)
		planes.append(-plane if plane.is_point_over(origin) else plane)

	var retained: Array[PackedVector3Array] = []
	for face in faces:
		# Keep the outside of each half-space and clip only the remainder.
		var cut := face
		for plane in planes:
			var outside := Geometry3D.clip_polygon(cut, -plane)
			if outside.size() >= 3:
				retained.append(outside)
			cut = Geometry3D.clip_polygon(cut, plane)
			if cut.size() < 3:
				break
		if cut.size() < 3:
			continue
		# Only boundary edges need a return. Neighbouring cone segments
		# contribute matching ends, so the liner meets the shell exactly.
		for i in cut.size():
			var a := cut[i]
			var b := cut[i - 1]
			for plane in planes:
				if plane.has_point(a, 0.000001) and plane.has_point(b, 0.000001):
					_hatch_return(st, eye, hatch_plane, a, b, plane.normal)
					break
	return retained


func _hatch_return(st: SurfaceTool, eye: Vector3, hatch_plane: Plane,
		a: Vector3, b: Vector3, outward: Vector3) -> void:
	# Where the flat hatch crosses the cone the ruled strip changes sides.
	# Split at that crossing rather than joining opposite corners across it.
	var end_a: Vector3 = hatch_plane.intersects_ray(eye, a - eye)
	var end_b: Vector3 = hatch_plane.intersects_ray(eye, b - eye)
	var crossing: Variant = hatch_plane.intersects_segment(a, b)
	# A recessed hatch exposes the inside of the liner, a projecting hatch
	# exposes the outside. Keep the crew-facing surface on each side.
	var normal_a := outward if hatch_plane.is_point_over(a) else -outward
	var normal_b := outward if hatch_plane.is_point_over(b) else -outward
	_liner_triangle(st, a, end_a, crossing if crossing != null else end_b, normal_a)
	_liner_triangle(st, b, end_b, crossing if crossing != null else a, normal_b)


func _liner_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	var cross := (c - a).cross(b - a)
	if cross.length_squared() < 1e-18:
		return
	var along := normal.cross(Vector3.BACK).normalized()
	var across := normal.cross(along)
	for point: Vector3 in [a, b, c] if cross.dot(normal) > 0 else [a, c, b]:
		st.set_normal(normal)
		st.set_uv(Vector2(point.dot(along), point.dot(across)))
		st.add_vertex(point)


func _build_seats() -> void:
	for side in [["CommandPilotSeat", -1.0], ["PilotSeat", 1.0]]:
		var seat := Node3D.new()
		seat.name = side[0]
		var eye := datum.eye_point_cmd
		eye.x = absf(eye.x) * side[1]
		seat.transform = Transform3D(datum.seat_body_basis(side[1]), eye)
		add_child(seat)
		# CabinSeatStructure supplies the clipped bases and all soft goods.
		_add_mesh(seat, "Pan", null, Transform3D(Basis.IDENTITY, datum.seat_pan_centre), _seat_mat)
		var back_basis := Basis(Vector3.RIGHT, deg_to_rad(datum.seat_back_angle_deg))
		_add_mesh(seat, "Back", null, Transform3D(back_basis, datum.seat_back_centre), _seat_mat)
		CabinSeatStructure.build(seat, datum)
		_add_seat_furniture(seat, float(side[1]))
		var eye_marker := SphereMesh.new()
		eye_marker.radius = 0.015
		eye_marker.height = 0.03
		# Datum marker for tools; hidden in the shipped look (ART_PIPELINE QA).
		var eye_n := _add_mesh(seat, "DesignEyePoint", eye_marker, Transform3D.IDENTITY, _seat_mat)
		eye_n.visible = false


func _build_hatches() -> void:
	for side in [["HatchL", -1.0], ["HatchR", 1.0]]:
		var centre := datum.hatch_centre_cmd
		centre.x = absf(centre.x) * side[1]
		var hinge := Node3D.new()
		hinge.name = side[0]
		var hinge_pos := centre + Vector3(side[1] * datum.hatch_size.x / 2.0, 0, 0)
		hinge.transform = Transform3D(
			Basis(Vector3.RIGHT, -deg_to_rad(datum.hatch_tilt_deg))
			* Basis(Vector3.BACK, -side[1] * deg_to_rad(datum.hatch_open_deg)), hinge_pos)
		add_child(hinge)
		var plate := Node3D.new()
		plate.name = "Plate"
		plate.position = Vector3(-side[1] * datum.hatch_size.x / 2.0, 0, 0)
		hinge.add_child(plate)
		var hw := datum.hatch_size.x
		var hl := datum.hatch_size.y
		var ww := datum.window_size.x
		var wl := datum.window_size.y
		var wz := datum.window_offset_along
		var t := 0.03
		var fwd_len := (hl / 2.0 + wz) - wl / 2.0
		var aft_len := (hl / 2.0 - wz) - wl / 2.0
		_add_box(plate, "Fwd", Vector3(hw, t, fwd_len), Vector3(0, 0, -hl / 2.0 + fwd_len / 2.0), _hatch_mat)
		_add_box(plate, "Aft", Vector3(hw, t, aft_len), Vector3(0, 0, hl / 2.0 - aft_len / 2.0), _hatch_mat)
		_add_box(plate, "SideOut", Vector3((hw - ww) / 2.0, t, wl), Vector3(side[1] * (ww / 2.0 + (hw - ww) / 4.0), 0, wz), _hatch_mat)
		_add_box(plate, "SideIn", Vector3((hw - ww) / 2.0, t, wl), Vector3(-side[1] * (ww / 2.0 + (hw - ww) / 4.0), 0, wz), _hatch_mat)
		# The plate's rectangular hole is the pane's extent; a bezel fills it
		# out to the pane's truncated-ellipse outline (CabinWindowOutline).
		var narrow := datum.window_narrow_sign(side[1])
		var outline := CabinWindowOutline.points(datum.window_size, narrow)
		var bezel := CabinWindowOutline.ring_mesh(CabinWindowOutline.rect(datum.window_size), outline, -t / 2.0, t / 2.0)
		_add_mesh(plate, "WindowBezel", bezel, Transform3D(Basis.IDENTITY, Vector3(0, 0, wz)), _hatch_mat)
		var win := CabinWindowOutline.pane_mesh(outline, -0.005, 0.005)
		var glass := _add_mesh(plate, "Window", win, Transform3D(Basis.IDENTITY, Vector3(0, 0, wz)), _window_mat.duplicate())
		glass.set_meta("narrow_sign", narrow)
		glass.add_to_group("window")
		_add_window_frame(plate, outline, narrow, t * 0.5)


func _add_box(parent: Node, name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _add_mesh(parent, name, box, Transform3D(Basis.IDENTITY, pos), mat)


func _wall_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform vec4 albedo : source_color = vec4(0.42, 0.47, 0.42, 1.0);
uniform bool use_material_maps = false;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_map : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float material_roughness = 0.9;
varying vec3 cabin_pos;
void vertex() { cabin_pos = VERTEX; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float ring = 1.0 - smoothstep(0.0, 0.012, abs(fract(cabin_pos.z * 4.0 + 0.5) - 0.5) - 0.02);
	float grime = vnoise(cabin_pos.xy * 9.0 + cabin_pos.z * 3.0) * 0.12 + vnoise(cabin_pos.xz * 41.0) * 0.05;
	vec3 surface_albedo = albedo.rgb;
	float surface_roughness = material_roughness;
	if (use_material_maps) {
		surface_albedo *= texture(albedo_map, UV).rgb;
		surface_roughness *= texture(roughness_map, UV).r;
		NORMAL_MAP = texture(normal_map, UV).rgb;
	}
	ALBEDO = surface_albedo * (1.0 - grime) * (1.0 - 0.25 * ring);
	ROUGHNESS = clamp(surface_roughness + 0.1 * grime, 0.0, 1.0);
}
"""
	return sh


func _build_panels() -> void:
	if _try_instance_panels_glb():
		# The delivered GLB contains the earlier rectangular scaffold. Native
		# source-guided profiles replace its shapes/poses together, so controls
		# cannot move to the new datum while stale imported plates stay behind.
		# An explicit QA/authoring scene retains its own geometry and axes.
		if panels_scene == null:
			for p in datum.panels:
				var mesh := panel_mesh(p["name"])
				mesh.mesh = CabinPanelStructure.plate_mesh(p)
				mesh.global_transform = global_transform * CabinDatum.panel_transform(p)
			# A scaffold built from an older datum can carry plates the datum
			# has since merged (the side switch plates, until the 2026-09-27
			# regeneration). Drop them rather than leave stale plates in the cabin.
			_remove_undeclared_plates(get_node("Panels"))
			# The lips come after that clean-up, which removes any mesh not named for a panel.
			for p in datum.panels:
				_add_panel_lip(panel_mesh(p["name"]), p)
		_create_panel_mounts()
		return
	var panels := Node3D.new()
	panels.name = "Panels"
	add_child(panels)
	for p in datum.panels:
		var plate := CabinPanelStructure.plate_mesh(p)
		var xf := CabinDatum.panel_transform(p)
		var mat := _panel_mat if p["reachable"] else _unreachable_mat
		var mi := _add_mesh(panels, p["name"], plate, xf, mat)
		mi.set_meta("reachable", p["reachable"])
		_add_panel_lip(mi, p)
	_create_panel_mounts()


## One continuous bevel per native plate, in the same frame as the face.
func _add_panel_lip(plate: MeshInstance3D, panel: Dictionary) -> void:
	var lip := CabinPanelStructure.lip_mesh(panel, PANEL_LIP_WIDTH, PANEL_LIP_DEPTH)
	_add_mesh(plate, "Lip", lip, Transform3D.IDENTITY, _bezel_mat)


func _try_instance_panels_glb() -> bool:
	var packed: PackedScene = panels_scene
	if packed == null:
		if not ResourceLoader.exists(PANELS_GLB):
			return false
		packed = load(PANELS_GLB) as PackedScene
	if packed == null:
		return false
	var inst: Node = packed.instantiate()
	if inst == null:
		return false
	inst.name = "Panels"
	add_child(inst)
	_bind_panel_materials(inst)
	var found := 0
	for p in datum.panels:
		if panel_mesh(p["name"]) != null:
			found += 1
	if found < datum.panels.size():
		remove_child(inst)
		inst.queue_free()
		return false
	return true


func _remove_undeclared_plates(root: Node) -> void:
	var declared := {}
	for p in datum.panels:
		declared[p["name"]] = true
	for mesh in root.find_children("*", "MeshInstance3D", true, false):
		if not declared.has(str(mesh.name)):
			mesh.get_parent().remove_child(mesh)
			mesh.queue_free()


func _bind_panel_materials(root: Node) -> void:
	for p in datum.panels:
		var mi := _find_named_mesh(root, p["name"])
		if mi == null:
			continue
		mi.set_meta("reachable", p["reachable"])
		mi.material_override = _panel_mat if p["reachable"] else _unreachable_mat


func _find_named_mesh(root: Node, mesh_name: String) -> MeshInstance3D:
	if root == null:
		return null
	if root is MeshInstance3D and root.name == mesh_name:
		return root
	for child in root.get_children():
		var found := _find_named_mesh(child, mesh_name)
		if found != null:
			return found
	return null


## Render geometry keeps its authored transform. A glTF mesh's local axes
## need not match the cockpit coordinate contract, even when its vertices
## arrive in the correct world position.
func panel_mesh(panel_name: String) -> MeshInstance3D:
	var direct := get_node_or_null("Panels/" + panel_name)
	if direct is MeshInstance3D:
		return direct
	return _find_named_mesh(get_node_or_null("Panels"), panel_name)


func _create_panel_mounts() -> void:
	for p in datum.panels:
		var mesh := panel_mesh(p["name"])
		var mount := Node3D.new()
		mount.name = p["name"]
		mesh.add_child(mount)
		# Mount on the FRONT datum plane, not the plate centre 10 mm behind
		# it. This also keeps labels, needles and touch volumes out of the
		# plate. Geometry is neither moved nor rotated to achieve this.
		mount.global_transform = global_transform * CabinDatum.panel_transform(p)
		mount.set_meta("reachable", p["reachable"])
		_panel_mounts[p["name"]] = mount


## NASA-HIST-DIAG GEMINI-CABIN-EQUIPMENT-1/2 show one central handle.
## Keep the command-seat preview path, with the console's own datum pose.
func _add_attitude_handle(seat: Node3D) -> void:
	var h := Node3D.new()
	h.name = "AttitudeHandle"
	h.transform = seat.transform.affine_inverse() * datum.hand_controller_mount
	seat.add_child(h)
	CONTROLLER_VISUALS.attitude(h, h)


## Additional fittings only. The installed seat already includes its
## head support, side guards, crowned pads and four draped restraints.
func _add_seat_furniture(seat: Node3D, side_sign: float) -> void:
	var pan := datum.seat_pan
	var pan_c := datum.seat_pan_centre
	var inboard := -side_sign
	var arm_y := pan_c.y + pan.y * 0.55
	var arm_z := pan_c.z - 0.04
	var loop := TorusMesh.new()
	loop.inner_radius = 0.052
	loop.outer_radius = 0.060
	loop.rings = 14
	loop.ring_segments = 10
	var loop_xf := Transform3D(Basis(Vector3.FORWARD, PI / 2.0), Vector3(side_sign * pan.x * 0.50, arm_y + 0.04, arm_z - 0.02))
	_add_mesh(seat, "ArmRestraint", loop, loop_xf, _buckle_mat)
	var hoses := Node3D.new()
	hoses.name = "Hoses"
	seat.add_child(hoses)
	var chest := Vector3(inboard * 0.08, -0.16, 0.04)
	var drape := Vector3(inboard * 0.18, -0.28, -0.02)
	var drop := Vector3(inboard * 0.22, -0.40, 0.08)
	var couple := Vector3(inboard * 0.20, -0.46, 0.16)
	_add_hose_run(hoses, "O2Hose", [chest, drape, drop, couple], HOSE_R, _hose_mat)
	_add_hose_run(hoses, "CommLine", [chest + Vector3(0.02, -0.02, 0.02), drape + Vector3(0.03, -0.01, 0.01), drop + Vector3(0.03, 0.0, 0.02), couple + Vector3(0.03, 0.01, 0.02)], CABLE_R, _cable_mat)
	_add_box(hoses, "O2Coupler", Vector3(0.028, 0.028, 0.036), couple, _buckle_mat)
	if preview_controllers and side_sign < 0.0:
		_add_attitude_handle(seat)
	_add_map_case(seat, side_sign)


## Segmented tube along [param points]. Radii and waypoints are estimated.
func _add_hose_run(parent: Node, name: String, points: Array, radius: float, mat: Material) -> void:
	var run := Node3D.new()
	run.name = name
	parent.add_child(run)
	for i in range(points.size() - 1):
		_add_tube(run, "Seg%d" % i, points[i], points[i + 1], radius, mat)


func _add_tube(parent: Node, name: String, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var delta := b - a
	var length := maxf(delta.length(), 0.008)
	var y_axis := delta.normalized() if delta.length() > 0.001 else Vector3.UP
	var x_axis := y_axis.cross(Vector3.FORWARD)
	if x_axis.length() < 0.08:
		x_axis = y_axis.cross(Vector3.RIGHT)
	x_axis = x_axis.normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = 10
	return _add_mesh(parent, name, cyl, Transform3D(Basis(x_axis, y_axis, z_axis), (a + b) * 0.5), mat)


## Soft-goods bin on the cabin centreline between the two couches. Size is
## estimated from the empty gap, not a stowage drawing.
func _build_centerline_stowage() -> void:
	var bin := Node3D.new()
	bin.name = "CenterlineStowage"
	bin.position = Vector3(0.0, -0.22, 0.12)
	add_child(bin)
	_add_box(bin, "Bay", Vector3(0.22, 0.16, 0.36), Vector3.ZERO, _seat_mat)
	_add_box(bin, "Lid", Vector3(0.22, 0.012, 0.36), Vector3(0.0, 0.086, 0.0), _bezel_mat)
	_add_box(bin, "StrapFwd", Vector3(0.20, WEB_T, WEB_W * 0.7), Vector3(0.0, 0.096, -0.10), _webbing_mat)
	_add_box(bin, "StrapAft", Vector3(0.20, WEB_T, WEB_W * 0.7), Vector3(0.0, 0.096, 0.10), _webbing_mat)
func _build_flood_cans() -> void:
	var root := Node3D.new()
	root.name = "FloodCans"
	add_child(root)
	for pair in [["FloodL", -0.35], ["FloodR", 0.35]]:
		var can := Node3D.new()
		can.name = pair[0]
		root.add_child(can)
		can.position = Vector3(pair[1], 0.52, -0.12)
		can.look_at(Vector3(pair[1], 0.15, -0.55), Vector3.UP)
		var body := CylinderMesh.new()
		body.top_radius = 0.028
		body.bottom_radius = 0.034
		body.height = 0.055
		body.radial_segments = 12
		_add_mesh(can, "Can", body, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.0, 0.02)), _bezel_mat)
		var lens := CylinderMesh.new()
		lens.top_radius = 0.022
		lens.bottom_radius = 0.022
		lens.height = 0.008
		lens.radial_segments = 12
		_add_mesh(can, "Lens", lens, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.0, -0.01)), _buckle_mat)
	var over := Node3D.new()
	over.name = "FloodOver"
	root.add_child(over)
	over.position = Vector3(0.0, 0.62, -0.18)
	over.look_at(Vector3(0.0, 0.20, -0.50), Vector3.UP)
	var obody := CylinderMesh.new()
	obody.top_radius = 0.030
	obody.bottom_radius = 0.036
	obody.height = 0.060
	obody.radial_segments = 12
	_add_mesh(over, "Can", obody, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.0, 0.02)), _bezel_mat)
	var olens := CylinderMesh.new()
	olens.top_radius = 0.024
	olens.bottom_radius = 0.024
	olens.height = 0.008
	olens.radial_segments = 12
	_add_mesh(over, "Lens", olens, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.0, -0.01)), _buckle_mat)


func _build_maneuver_handle() -> void:
	var h := Node3D.new()
	h.name = "ManeuverHandle"
	h.transform = datum.maneuver_controller_mount
	add_child(h)
	if preview_controllers:
		CONTROLLER_VISUALS.maneuver(h, h)
	# The flight-plan clip stays on the centre pedestal in both scenes.
	var centre := h.transform.affine_inverse() * Vector3(0.0, -0.26, -0.22)
	_add_box(h, "Pedestal", Vector3(0.08, 0.06, 0.08), centre, _bezel_mat)
	_add_box(h, "Clip", Vector3(0.028, 0.008, 0.012), centre + Vector3(0.0, 0.038, 0.05), _buckle_mat)
	_add_box(h, "Sheet", Vector3(0.10, 0.002, 0.16), centre + Vector3(0.0, 0.034, 0.12), _webbing_mat)


func _build_periscope() -> void:
	var p := Node3D.new()
	p.name = "PeriscopeShroud"
	# Aft of the seated eyes (z > 0): every control is forward of them, so nothing here can
	# hide one. It stood in front of the centre panel and hid TapePlybk, AntSel and HfAnt.
	p.position = Vector3(0.0, 0.30, 0.18)
	add_child(p)
	_add_tube(p, "Tube", Vector3(0.0, 0.0, 0.06), Vector3(0.0, 0.02, -0.10), 0.028, _bezel_mat)
	_add_box(p, "Hood", Vector3(0.08, 0.05, 0.06), Vector3(0.0, 0.01, 0.08), _seat_mat)
	_add_tube(p, "Eyepiece", Vector3(0.0, 0.01, 0.10), Vector3(0.0, 0.01, 0.13), 0.018, _buckle_mat)
	var glass := CylinderMesh.new()
	glass.top_radius = 0.014
	glass.bottom_radius = 0.014
	glass.height = 0.004
	glass.radial_segments = 12
	_add_mesh(p, "Lens", glass, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.01, 0.132)), CabinMaterials.get_material("instrument_glass"))


## Estimated stowage stand-ins so the seat view is not empty (docs/VISUAL_ASSET_CHECKLIST.md,
## "Presentation stand-ins"): food box, waste can, water gun, mic boom, helmet bag and camera
## can. Sizes and places are estimated presentation, not GEO_PROPS and not a drawing. They sit
## behind the seats against the aft bulkhead (z > 0.3), aft of the seated eyes, so none can lie
## on a sightline to a control.
func _build_cabin_props() -> void:
	var root := Node3D.new()
	root.name = "CabinProps"
	add_child(root)
	var food := Node3D.new()
	food.name = "FoodBox"
	food.position = Vector3(-0.30, -0.36, 0.58)
	root.add_child(food)
	_add_box(food, "Case", Vector3(0.22, 0.14, 0.14), Vector3.ZERO, _seat_mat)
	_add_box(food, "Latch", Vector3(0.05, 0.02, 0.006), Vector3(0.0, 0.03, -0.073), _buckle_mat)
	var waste := Node3D.new()
	waste.name = "WasteCan"
	waste.position = Vector3(0.30, -0.36, 0.58)
	root.add_child(waste)
	var can := CylinderMesh.new()
	can.top_radius = 0.05
	can.bottom_radius = 0.05
	can.height = 0.16
	can.radial_segments = 12
	_add_mesh(waste, "Can", can, Transform3D.IDENTITY, _bezel_mat)
	_add_tube(waste, "Hose", Vector3(0.0, 0.08, 0.0), Vector3(0.0, 0.14, -0.05), 0.008, _hose_mat)
	var gun := Node3D.new()
	gun.name = "WaterGun"
	gun.position = Vector3(0.0, -0.30, 0.62)
	root.add_child(gun)
	_add_box(gun, "Body", Vector3(0.05, 0.10, 0.05), Vector3.ZERO, _bezel_mat)
	_add_tube(gun, "Nozzle", Vector3(0.0, 0.05, 0.0), Vector3(0.0, 0.10, -0.06), 0.008, _buckle_mat)
	var mic := Node3D.new()
	mic.name = "MicBoom"
	mic.position = Vector3(-0.42, 0.40, 0.36)
	root.add_child(mic)
	_add_tube(mic, "Boom", Vector3(0.0, 0.0, 0.0), Vector3(0.05, -0.02, -0.10), 0.004, _cable_mat)
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.010
	capsule.height = 0.035
	capsule.radial_segments = 10
	_add_mesh(mic, "Capsule", capsule, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.05, -0.02, -0.11)), _bezel_mat)
	var helmet := Node3D.new()
	helmet.name = "HelmetBag"
	helmet.position = Vector3(0.42, -0.34, 0.56)
	root.add_child(helmet)
	var bag := SphereMesh.new()
	bag.radius = 0.13
	bag.height = 0.26
	bag.radial_segments = 14
	bag.rings = 8
	_add_mesh(helmet, "Bag", bag, Transform3D.IDENTITY, _webbing_mat)
	var cam := Node3D.new()
	cam.name = "CameraCan"
	cam.position = Vector3(0.0, 0.02, 0.62)
	root.add_child(cam)
	var camera_body := CylinderMesh.new()
	camera_body.top_radius = 0.045
	camera_body.bottom_radius = 0.045
	camera_body.height = 0.10
	camera_body.radial_segments = 12
	_add_mesh(cam, "Body", camera_body, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), _bezel_mat)
	var lens := CylinderMesh.new()
	lens.top_radius = 0.032
	lens.bottom_radius = 0.032
	lens.height = 0.02
	lens.radial_segments = 12
	_add_mesh(cam, "Lens", lens, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.0, -0.06)), CabinMaterials.get_material("instrument_glass"))


func _build_rear_view() -> void:
	var m := Node3D.new()
	m.name = "RearView"
	# Aft of the seated eyes (z > 0), tilted 142 deg about X so the glass faces forward and
	# down toward the crew. Forward of them it hung across the overhead bank and the upper
	# ECS bank and hid them from both seats. Estimated presentation.
	m.position = Vector3(0.0, 0.60, 0.10)
	m.rotation_degrees = Vector3(142.0, 0.0, 0.0)
	add_child(m)
	_add_box(m, "Frame", Vector3(0.16, 0.08, 0.008), Vector3.ZERO, _bezel_mat)
	_add_box(m, "Glass", Vector3(0.14, 0.064, 0.003), Vector3(0.0, 0.0, 0.006), CabinMaterials.get_material("instrument_glass"))
	_add_box(m, "Bracket", Vector3(0.03, 0.02, 0.04), Vector3(0.0, -0.05, -0.02), _bezel_mat)


func _add_map_case(seat: Node3D, side_sign: float) -> void:
	var c := Node3D.new()
	c.name = "MapCase"
	c.position = Vector3(side_sign * 0.30, -0.12, 0.06)
	seat.add_child(c)
	_add_box(c, "Box", Vector3(0.04, 0.18, 0.22), Vector3.ZERO, _seat_mat)
	_add_box(c, "Lid", Vector3(0.006, 0.17, 0.21), Vector3(-side_sign * 0.022, 0.0, 0.0), _bezel_mat)
	_add_box(c, "Card", Vector3(0.002, 0.14, 0.16), Vector3(-side_sign * 0.028, 0.0, 0.0), _webbing_mat)


## The outside retainer and the crew-side lip follow the same pane.
## Ring section, screw spacing and count remain presentation estimates.
func _add_window_frame(plate: Node3D, outline: PackedVector2Array, narrow: float, face: float) -> void:
	var outer := CabinWindowOutline.points(datum.window_size, narrow, WINDOW_FRAME_WIDTH)
	var ring := CabinWindowOutline.ring_mesh(outer, outline, face, face + WINDOW_FRAME_DEPTH)
	var offset := Vector3(0, 0, datum.window_offset_along)
	_add_mesh(plate, "WindowRetainer", ring, Transform3D(Basis.IDENTITY, offset), _bezel_mat)
	var group := Node3D.new()
	group.name = "Fasteners"
	group.position = offset
	plate.add_child(group)
	var path := Curve2D.new()
	path.bake_interval = WINDOW_FRAME_WIDTH * 0.25
	for point in CabinWindowOutline.points(datum.window_size, narrow, WINDOW_FRAME_WIDTH * 0.5):
		path.add_point(point)
	path.add_point(path.get_point_position(0))
	var cap := CylinderMesh.new()
	cap.top_radius = WINDOW_FRAME_WIDTH * 0.4
	cap.bottom_radius = cap.top_radius
	cap.height = WINDOW_FRAME_DEPTH
	cap.radial_segments = 8
	var y := face + WINDOW_FRAME_DEPTH + cap.height * 0.5
	for i in 8:
		var point := path.sample_baked(path.get_baked_length() * i / 8.0)
		var xf := Transform3D(Basis.IDENTITY, Vector3(point.x, y, point.y))
		_add_mesh(group, "Fastener%d" % i, cap, xf, _buckle_mat)


## Stable attachment frame: local X/Y are panel coordinates and +Z faces
## the crew. The same frame is used with imported and fallback geometry.
func panel_node(panel_name: String) -> Node3D:
	return _panel_mounts.get(panel_name)
