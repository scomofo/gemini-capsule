## Generates the primitive cabin from a CabinDatum. Nothing here is placed by
## hand; change the datum instead. Real geometry from Blender replaces these
## nodes one by one in M3, keeping the node names and the datum stations.
@tool
extends Node3D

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
var _cushion_mat: Material
var _hatch_mat: Material
var _window_mat: Material
var _bezel_mat: Material

# Estimated presentation only. Not a drawing dimension.
const PANEL_LIP_WIDTH := 0.007
const PANEL_LIP_DEPTH := 0.003
const WINDOW_FRAME_WIDTH := 0.008
const WINDOW_FRAME_DEPTH := 0.006
const CUSHION_THICKNESS := 0.016


func _ready() -> void:
	if datum == null:
		datum = CabinDatum.new()
	_init_materials()
	rebuild()


## Shared role materials (CabinMaterials); the wall keeps its own shader
## for the window cut-outs but takes the wall colour from the library.
## Called before any build, including one the datum setter triggers
## before _ready.
func _init_materials() -> void:
	if _panel_mat != null:
		return
	_bulkhead_mat = CabinMaterials.get_material("bulkhead")
	_wall_mat.shader = _wall_shader()
	var wall_std := CabinMaterials.get_material("wall") as StandardMaterial3D
	_wall_mat.set_shader_parameter("albedo", wall_std.albedo_color)
	if wall_std.albedo_texture != null:
		_wall_mat.set_shader_parameter("albedo_tex", wall_std.albedo_texture)
		_wall_mat.set_shader_parameter("use_albedo_tex", 1.0)
	_panel_mat = CabinMaterials.get_material("panel_face")
	_unreachable_mat = CabinMaterials.get_material("panel_unreachable") if qa_reach_tint else _panel_mat
	_seat_mat = CabinMaterials.get_material("seat")
	_cushion_mat = CabinMaterials.get_material("seat_cushion")
	_hatch_mat = CabinMaterials.get_material("hatch")
	_bezel_mat = CabinMaterials.get_material("bezel")
	# Each pane gets its own glass instance: cabin_presentation tints it
	# with the plasma proxy per window.
	_window_mat = CabinMaterials.get_material("glass")


func rebuild() -> void:
	_init_materials()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_build_vessel()
	_build_seats()
	_build_hatches()
	_build_panels()
	call_deferred("_update_window_cutouts")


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
	var length := datum.aft_z - datum.forward_z
	var cone := CylinderMesh.new()
	# CylinderMesh axis is +Y; "top" is +Y. After rotating +Y to -Z the top is
	# the forward end.
	cone.top_radius = datum.forward_radius
	cone.bottom_radius = datum.aft_radius
	cone.height = length
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 48
	var mid_z := (datum.aft_z + datum.forward_z) / 2.0
	var xf := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, mid_z))
	_add_mesh(vessel, "ConeWall", cone, xf, _wall_mat)
	var aft := CylinderMesh.new()
	aft.top_radius = datum.aft_radius
	aft.bottom_radius = datum.aft_radius
	aft.height = 0.01
	aft.radial_segments = 48
	_add_mesh(vessel, "AftBulkhead", aft, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, datum.aft_z)), _bulkhead_mat)
	var fwd := CylinderMesh.new()
	fwd.top_radius = datum.forward_radius
	fwd.bottom_radius = datum.forward_radius
	fwd.height = 0.01
	fwd.radial_segments = 48
	_add_mesh(vessel, "ForwardBulkhead", fwd, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, datum.forward_z)), _bulkhead_mat)


func _build_seats() -> void:
	for side in [["CommandPilotSeat", -1.0], ["PilotSeat", 1.0]]:
		var seat := Node3D.new()
		seat.name = side[0]
		var eye := datum.eye_point_cmd
		eye.x = absf(eye.x) * side[1]
		seat.transform = Transform3D(datum.seat_installation_basis(side[1]), eye)
		add_child(seat)
		var pan := BoxMesh.new()
		pan.size = datum.seat_pan
		var pan_mi := _add_mesh(seat, "Pan", pan, Transform3D(Basis.IDENTITY, datum.seat_pan_centre), _seat_mat)
		_add_cushion(pan_mi, datum.seat_pan)
		var back := BoxMesh.new()
		back.size = datum.seat_back
		var back_basis := Basis(Vector3.RIGHT, deg_to_rad(datum.seat_back_angle_deg))
		var back_mi := _add_mesh(seat, "Back", back, Transform3D(back_basis, datum.seat_back_centre), _seat_mat)
		_add_cushion(back_mi, datum.seat_back)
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
		# Hinge along the outboard edge; the hatch plate lies in local XZ.
		var hinge := Node3D.new()
		hinge.name = side[0]
		var hinge_pos := centre + Vector3(side[1] * datum.hatch_size.x / 2.0, 0, 0)
		hinge.transform = Transform3D(
			Basis(Vector3.RIGHT, -deg_to_rad(datum.hatch_tilt_deg))
			* Basis(Vector3.BACK, side[1] * deg_to_rad(datum.hatch_open_deg)), hinge_pos)
		add_child(hinge)
		# The hatch plate is four boxes around the window opening so that the
		# window is a real hole; the glass is a thin transparent box in it.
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
		var fwd_len := (hl / 2.0 + wz) - wl / 2.0     # plate ahead of the window
		var aft_len := (hl / 2.0 - wz) - wl / 2.0     # plate behind the window
		_add_box(plate, "Fwd", Vector3(hw, t, fwd_len), Vector3(0, 0, -hl / 2.0 + fwd_len / 2.0), _hatch_mat)
		_add_box(plate, "Aft", Vector3(hw, t, aft_len), Vector3(0, 0, hl / 2.0 - aft_len / 2.0), _hatch_mat)
		_add_box(plate, "SideOut", Vector3((hw - ww) / 2.0, t, wl), Vector3(side[1] * (ww / 2.0 + (hw - ww) / 4.0), 0, wz), _hatch_mat)
		_add_box(plate, "SideIn", Vector3((hw - ww) / 2.0, t, wl), Vector3(-side[1] * (ww / 2.0 + (hw - ww) / 4.0), 0, wz), _hatch_mat)
		var win := BoxMesh.new()
		win.size = Vector3(ww, 0.01, wl)
		var glass := _add_mesh(plate, "Window", win, Transform3D(Basis.IDENTITY, Vector3(0, 0, wz)), _window_mat.duplicate())
		glass.add_to_group("window")
		_add_window_frame(plate, side[1], ww, wl, wz)


func _add_box(parent: Node, name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _add_mesh(parent, name, box, Transform3D(Basis.IDENTITY, pos), mat)


## Cone wall shader: discards fragments inside either window's oriented box
## so the outside is visible through the hatch openings.
func _wall_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_front;
uniform mat4 window_inv[2];
uniform vec3 window_half = vec3(0.14, 0.2, 0.11);
uniform vec4 albedo : source_color = vec4(0.42, 0.47, 0.42, 1.0);
uniform sampler2D albedo_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float use_albedo_tex = 0.0;
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	for (int i = 0; i < 2; i++) {
		vec3 l = (window_inv[i] * vec4(world_pos, 1.0)).xyz;
		if (all(lessThan(abs(l), window_half))) { discard; }
	}
	// Frame stringers every 0.25 m along the vessel and a little grime:
	// the wall reads as structure instead of a flat cone.
	float ring = smoothstep(0.012, 0.0, abs(fract(world_pos.z * 4.0 + 0.5) - 0.5) - 0.02);
	float grime = vnoise(world_pos.xy * 9.0 + world_pos.z * 3.0) * 0.12 + vnoise(world_pos.xz * 41.0) * 0.05;
	vec3 base = albedo.rgb;
	if (use_albedo_tex > 0.5) {
		base = texture(albedo_tex, world_pos.xz * 0.4).rgb * albedo.rgb;
	}
	ALBEDO = base * (1.0 - grime) * (1.0 - 0.25 * ring);
	ROUGHNESS = 0.85 + 0.1 * grime;
}
"""
	return sh


## Called after the tree is built: hand the window transforms to the wall.
func _update_window_cutouts() -> void:
	var wins := get_tree().get_nodes_in_group("window") if is_inside_tree() else []
	var invs: Array[Transform3D] = []
	for w in wins:
		if is_ancestor_of(w):
			invs.append((w as Node3D).global_transform.affine_inverse())
	while invs.size() < 2:
		invs.append(Transform3D(Basis.IDENTITY, Vector3(1e6, 1e6, 1e6)))
	_wall_mat.set_shader_parameter("window_inv", invs)
	_wall_mat.set_shader_parameter("window_half",
		Vector3(datum.window_size.x / 2.0, 0.2, datum.window_size.y / 2.0))


func _build_panels() -> void:
	var panels := Node3D.new()
	panels.name = "Panels"
	add_child(panels)
	for p in datum.panels:
		var plate := BoxMesh.new()
		plate.size = Vector3(p["size"].x, p["size"].y, 0.02)
		var xf := CabinDatum.panel_transform(p)
		# Push the plate back so its front face is on the datum plane.
		xf.origin -= xf.basis.z * 0.01
		var mat := _panel_mat if p["reachable"] else _unreachable_mat
		var mi := _add_mesh(panels, p["name"], plate, xf, mat)
		mi.set_meta("reachable", p["reachable"])
		_add_panel_lip(mi, p["size"])


## Raised bezel around a generated plate. Width and depth are estimated
## presentation values so the plate reads as a framed panel, not a drawing.
func _add_panel_lip(plate: MeshInstance3D, size: Vector2) -> void:
	var w := PANEL_LIP_WIDTH
	var d := PANEL_LIP_DEPTH
	var z := 0.01 + d * 0.5
	_add_box(plate, "LipTop", Vector3(size.x, w, d), Vector3(0.0, size.y * 0.5 - w * 0.5, z), _bezel_mat)
	_add_box(plate, "LipBottom", Vector3(size.x, w, d), Vector3(0.0, -size.y * 0.5 + w * 0.5, z), _bezel_mat)
	var side_h := maxf(size.y - 2.0 * w, w)
	_add_box(plate, "LipLeft", Vector3(w, side_h, d), Vector3(-size.x * 0.5 + w * 0.5, 0.0, z), _bezel_mat)
	_add_box(plate, "LipRight", Vector3(w, side_h, d), Vector3(size.x * 0.5 - w * 0.5, 0.0, z), _bezel_mat)


## Soft-good slab on a seat pan or back. Thickness is estimated presentation.
func _add_cushion(host: MeshInstance3D, size: Vector3) -> void:
	var cush := BoxMesh.new()
	cush.size = Vector3(size.x * 0.92, CUSHION_THICKNESS, size.z * 0.92)
	var y := size.y * 0.5 + CUSHION_THICKNESS * 0.5
	_add_mesh(host, "Cushion", cush, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), _cushion_mat)


## Darker lip around the hatch window so the pane reads as a framed opening.
## Width and depth are estimated; the opening size comes from the existing datum.
func _add_window_frame(plate: Node3D, side_sign: float, ww: float, wl: float, wz: float) -> void:
	var w := WINDOW_FRAME_WIDTH
	var d := WINDOW_FRAME_DEPTH
	var y := 0.018
	_add_box(plate, "WinFrameFwd", Vector3(ww + 2.0 * w, d, w), Vector3(0.0, y, wz - wl * 0.5 - w * 0.5), _bezel_mat)
	_add_box(plate, "WinFrameAft", Vector3(ww + 2.0 * w, d, w), Vector3(0.0, y, wz + wl * 0.5 + w * 0.5), _bezel_mat)
	_add_box(plate, "WinFrameOut", Vector3(w, d, wl), Vector3(side_sign * (ww * 0.5 + w * 0.5), y, wz), _bezel_mat)
	_add_box(plate, "WinFrameIn", Vector3(w, d, wl), Vector3(-side_sign * (ww * 0.5 + w * 0.5), y, wz), _bezel_mat)


## Node under which controls for [param panel_name] should be placed; its
## transform is the panel's datum plane (local +Z toward the crew).
func panel_node(panel_name: String) -> Node3D:
	return get_node_or_null("Panels/" + panel_name)
