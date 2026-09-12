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
var _webbing_mat: Material
var _buckle_mat: Material
var _hose_mat: Material
var _cable_mat: Material
var _hatch_mat: Material
var _window_mat: Material
var _bezel_mat: Material

# Estimated presentation only. Not a drawing dimension.
const PANEL_LIP_WIDTH := 0.007
const PANEL_LIP_DEPTH := 0.003
const WINDOW_FRAME_WIDTH := 0.008
const WINDOW_FRAME_DEPTH := 0.006
const CUSHION_THICKNESS := 0.016
const WEB_W := 0.038
const WEB_T := 0.004
const HOSE_R := 0.014
const CABLE_R := 0.005


func _ready() -> void:
	if datum == null:
		datum = CabinDatum.new()
	_init_materials()
	rebuild()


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
	_webbing_mat = CabinMaterials.get_material("webbing")
	_buckle_mat = CabinMaterials.get_material("buckle")
	_hose_mat = CabinMaterials.get_material("hose")
	_cable_mat = CabinMaterials.get_material("cable")
	_hatch_mat = CabinMaterials.get_material("hatch")
	_bezel_mat = CabinMaterials.get_material("bezel")
	_window_mat = CabinMaterials.get_material("glass")


func rebuild() -> void:
	_init_materials()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_build_vessel()
	_build_seats()
	_build_centerline_stowage()
	_build_maneuver_handle()
	_build_periscope()
	_build_rear_view()
	_build_flood_cans()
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


func _add_box(parent: Node, name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	return _add_mesh(parent, name, box, Transform3D(Basis.IDENTITY, pos), mat)


func _build_vessel() -> void:
	var vessel := Node3D.new()
	vessel.name = "PressureVessel"
	add_child(vessel)
	var length := datum.aft_z - datum.forward_z
	var cone := CylinderMesh.new()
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
		_add_restraint_webbing(seat)
		_add_seat_furniture(seat, float(side[1]))
		var eye_marker := SphereMesh.new()
		eye_marker.radius = 0.015
		eye_marker.height = 0.03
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
			* Basis(Vector3.BACK, side[1] * deg_to_rad(datum.hatch_open_deg)), hinge_pos)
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
		var win := BoxMesh.new()
		win.size = Vector3(ww, 0.01, wl)
		var glass := _add_mesh(plate, "Window", win, Transform3D(Basis.IDENTITY, Vector3(0, 0, wz)), _window_mat.duplicate())
		glass.add_to_group("window")
		_add_window_frame(plate, side[1], ww, wl, wz)
		_add_hatch_fasteners(plate, ww, wl, wz)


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
		xf.origin -= xf.basis.z * 0.01
		var mat := _panel_mat if p["reachable"] else _unreachable_mat
		var mi := _add_mesh(panels, p["name"], plate, xf, mat)
		mi.set_meta("reachable", p["reachable"])
		_add_panel_lip(mi, p["size"])


func _add_panel_lip(plate: MeshInstance3D, size: Vector2) -> void:
	var w := PANEL_LIP_WIDTH
	var d := PANEL_LIP_DEPTH
	var z := 0.01 + d * 0.5
	_add_box(plate, "LipTop", Vector3(size.x, w, d), Vector3(0.0, size.y * 0.5 - w * 0.5, z), _bezel_mat)
	_add_box(plate, "LipBottom", Vector3(size.x, w, d), Vector3(0.0, -size.y * 0.5 + w * 0.5, z), _bezel_mat)
	var side_h := maxf(size.y - 2.0 * w, w)
	_add_box(plate, "LipLeft", Vector3(w, side_h, d), Vector3(-size.x * 0.5 + w * 0.5, 0.0, z), _bezel_mat)
	_add_box(plate, "LipRight", Vector3(w, side_h, d), Vector3(size.x * 0.5 - w * 0.5, 0.0, z), _bezel_mat)


func _add_cushion(host: MeshInstance3D, size: Vector3) -> void:
	var cush := BoxMesh.new()
	cush.size = Vector3(size.x * 0.92, CUSHION_THICKNESS, size.z * 0.92)
	var y := size.y * 0.5 + CUSHION_THICKNESS * 0.5
	_add_mesh(host, "Cushion", cush, Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0)), _cushion_mat)


func _add_restraint_webbing(seat: Node3D) -> void:
	var web := Node3D.new()
	web.name = "Webbing"
	seat.add_child(web)
	var pan := datum.seat_pan
	var pan_c := datum.seat_pan_centre
	var back := datum.seat_back
	var back_c := datum.seat_back_centre
	var y_lap := pan_c.y + pan.y * 0.5 + CUSHION_THICKNESS + WEB_T * 0.5
	var z_lap := pan_c.z - 0.02
	_add_box(web, "LapBelt", Vector3(pan.x * 0.90, WEB_T, WEB_W), Vector3(0.0, y_lap, z_lap), _webbing_mat)
	_add_box(web, "Buckle", Vector3(0.056, 0.016, 0.044), Vector3(0.0, y_lap + 0.008, z_lap), _buckle_mat)
	var y_leg := y_lap
	var z_leg := pan_c.z - pan.z * 0.28
	_add_box(web, "LegL", Vector3(pan.x * 0.36, WEB_T, WEB_W * 0.85), Vector3(-pan.x * 0.22, y_leg, z_leg), _webbing_mat)
	_add_box(web, "LegR", Vector3(pan.x * 0.36, WEB_T, WEB_W * 0.85), Vector3(pan.x * 0.22, y_leg, z_leg), _webbing_mat)
	var buckle := Vector3(0.0, y_lap, z_lap)
	var shoulder_y := back_c.y + back.y * 0.22
	var shoulder_z := back_c.z - back.z * 0.55
	_add_strap(web, "ShoulderL", Vector3(-0.11, shoulder_y, shoulder_z), buckle + Vector3(-0.03, 0.01, 0.0), WEB_W)
	_add_strap(web, "ShoulderR", Vector3(0.11, shoulder_y, shoulder_z), buckle + Vector3(0.03, 0.01, 0.0), WEB_W)
	var chest_y := lerpf(shoulder_y, y_lap, 0.28)
	var chest_z := lerpf(shoulder_z, z_lap, 0.28)
	_add_box(web, "ChestStrap", Vector3(0.22, WEB_T, WEB_W * 0.75), Vector3(0.0, chest_y, chest_z), _webbing_mat)
	var y_stir := pan_c.y + pan.y * 0.15
	var z_stir := pan_c.z - pan.z * 0.48
	_add_box(web, "StirrupL", Vector3(WEB_W * 0.7, WEB_T, 0.09), Vector3(-0.10, y_stir, z_stir), _webbing_mat)
	_add_box(web, "StirrupR", Vector3(WEB_W * 0.7, WEB_T, 0.09), Vector3(0.10, y_stir, z_stir), _webbing_mat)


func _add_strap(parent: Node, name: String, a: Vector3, b: Vector3, width: float) -> MeshInstance3D:
	var delta := b - a
	var length := delta.length()
	if length < 0.01:
		return _add_box(parent, name, Vector3(width, WEB_T, width), a, _webbing_mat)
	var z_axis := delta / length
	var x_axis := z_axis.cross(Vector3.UP)
	if x_axis.length() < 0.08:
		x_axis = z_axis.cross(Vector3.RIGHT)
	x_axis = x_axis.normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	var box := BoxMesh.new()
	box.size = Vector3(width, WEB_T, length)
	return _add_mesh(parent, name, box, Transform3D(Basis(x_axis, y_axis, z_axis), (a + b) * 0.5), _webbing_mat)


func _add_seat_furniture(seat: Node3D, side_sign: float) -> void:
	var pan := datum.seat_pan
	var pan_c := datum.seat_pan_centre
	var back := datum.seat_back
	var back_c := datum.seat_back_centre
	var inboard := -side_sign
	_add_box(seat, "Headrest", Vector3(0.28, 0.09, 0.10), Vector3(0.0, back_c.y + back.y * 0.42, back_c.z - 0.02), _cushion_mat)
	var arm_y := pan_c.y + pan.y * 0.55
	var arm_z := pan_c.z - 0.04
	_add_box(seat, "ArmrestOut", Vector3(0.05, 0.035, 0.30), Vector3(side_sign * pan.x * 0.48, arm_y, arm_z), _seat_mat)
	_add_box(seat, "ArmrestIn", Vector3(0.05, 0.035, 0.30), Vector3(inboard * pan.x * 0.48, arm_y, arm_z), _seat_mat)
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
	_add_attitude_handle(seat, inboard)
	_add_map_case(seat, side_sign)


func _add_attitude_handle(seat: Node3D, inboard: float) -> void:
	var h := Node3D.new()
	h.name = "AttitudeHandle"
	h.position = Vector3(inboard * 0.22, -0.28, -0.06)
	h.rotation_degrees = Vector3(-22.0, inboard * 10.0, 0.0)
	seat.add_child(h)
	_add_box(h, "Base", Vector3(0.05, 0.028, 0.05), Vector3.ZERO, _bezel_mat)
	_add_tube(h, "Shaft", Vector3(0.0, 0.014, 0.0), Vector3(0.0, 0.09, -0.02), 0.011, _bezel_mat)
	_add_box(h, "Grip", Vector3(0.036, 0.11, 0.042), Vector3(0.0, 0.15, -0.03), _seat_mat)
	_add_box(h, "Trigger", Vector3(0.012, 0.028, 0.016), Vector3(0.0, 0.125, -0.052), _buckle_mat)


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
	h.position = Vector3(0.0, -0.26, -0.22)
	add_child(h)
	_add_box(h, "Pedestal", Vector3(0.08, 0.06, 0.08), Vector3.ZERO, _bezel_mat)
	_add_tube(h, "Shaft", Vector3(0.0, 0.03, 0.0), Vector3(0.0, 0.11, 0.0), 0.010, _bezel_mat)
	_add_box(h, "Bar", Vector3(0.14, 0.018, 0.022), Vector3(0.0, 0.12, 0.0), _seat_mat)
	_add_box(h, "KnobL", Vector3(0.022, 0.022, 0.022), Vector3(-0.07, 0.12, 0.0), _buckle_mat)
	_add_box(h, "KnobR", Vector3(0.022, 0.022, 0.022), Vector3(0.07, 0.12, 0.0), _buckle_mat)
	_add_box(h, "Clip", Vector3(0.028, 0.008, 0.012), Vector3(0.0, 0.038, 0.05), _buckle_mat)
	_add_box(h, "Sheet", Vector3(0.10, 0.002, 0.16), Vector3(0.0, 0.034, 0.12), _webbing_mat)


func _build_periscope() -> void:
	var p := Node3D.new()
	p.name = "PeriscopeShroud"
	p.position = Vector3(0.0, 0.10, -0.50)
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


func _build_rear_view() -> void:
	var m := Node3D.new()
	m.name = "RearView"
	m.position = Vector3(0.0, 0.42, -0.38)
	m.rotation_degrees = Vector3(38.0, 0.0, 0.0)
	add_child(m)
	_add_box(m, "Frame", Vector3(0.16, 0.08, 0.008), Vector3.ZERO, _bezel_mat)
	_add_box(m, "Glass", Vector3(0.14, 0.064, 0.003), Vector3(0.0, 0.0, 0.006), CabinMaterials.get_material("instrument_glass"))
	_add_box(m, "Bracket", Vector3(0.03, 0.02, 0.04), Vector3(0.0, 0.05, -0.02), _bezel_mat)


func _add_map_case(seat: Node3D, side_sign: float) -> void:
	var c := Node3D.new()
	c.name = "MapCase"
	c.position = Vector3(side_sign * 0.30, -0.12, 0.06)
	seat.add_child(c)
	_add_box(c, "Box", Vector3(0.04, 0.18, 0.22), Vector3.ZERO, _seat_mat)
	_add_box(c, "Lid", Vector3(0.006, 0.17, 0.21), Vector3(-side_sign * 0.022, 0.0, 0.0), _bezel_mat)
	_add_box(c, "Card", Vector3(0.002, 0.14, 0.16), Vector3(-side_sign * 0.028, 0.0, 0.0), _webbing_mat)


func _add_hatch_fasteners(plate: Node3D, ww: float, wl: float, wz: float) -> void:
	var group := Node3D.new()
	group.name = "Fasteners"
	plate.add_child(group)
	var y := 0.022
	var inset := 0.018
	var pts: Array[Vector3] = [
		Vector3(-ww * 0.25, y, wz - wl * 0.5 - inset),
		Vector3(ww * 0.25, y, wz - wl * 0.5 - inset),
		Vector3(-ww * 0.25, y, wz + wl * 0.5 + inset),
		Vector3(ww * 0.25, y, wz + wl * 0.5 + inset),
		Vector3(-ww * 0.5 - inset, y, wz - wl * 0.25),
		Vector3(-ww * 0.5 - inset, y, wz + wl * 0.25),
		Vector3(ww * 0.5 + inset, y, wz - wl * 0.25),
		Vector3(ww * 0.5 + inset, y, wz + wl * 0.25),
	]
	for i in range(pts.size()):
		var cap := CylinderMesh.new()
		cap.top_radius = 0.004
		cap.bottom_radius = 0.004
		cap.height = 0.006
		cap.radial_segments = 8
		_add_mesh(group, "Fastener%d" % i, cap, Transform3D(Basis.IDENTITY, pts[i]), _bezel_mat)


func _add_window_frame(plate: Node3D, side_sign: float, ww: float, wl: float, wz: float) -> void:
	var w := WINDOW_FRAME_WIDTH
	var d := WINDOW_FRAME_DEPTH
	var y := 0.018
	_add_box(plate, "WinFrameFwd", Vector3(ww + 2.0 * w, d, w), Vector3(0.0, y, wz - wl * 0.5 - w * 0.5), _bezel_mat)
	_add_box(plate, "WinFrameAft", Vector3(ww + 2.0 * w, d, w), Vector3(0.0, y, wz + wl * 0.5 + w * 0.5), _bezel_mat)
	_add_box(plate, "WinFrameOut", Vector3(w, d, wl), Vector3(side_sign * (ww * 0.5 + w * 0.5), y, wz), _bezel_mat)
	_add_box(plate, "WinFrameIn", Vector3(w, d, wl), Vector3(-side_sign * (ww * 0.5 + w * 0.5), y, wz), _bezel_mat)


func panel_node(panel_name: String) -> Node3D:
	return get_node_or_null("Panels/" + panel_name)
