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

var _wall_mat := ShaderMaterial.new()
var _bulkhead_mat := StandardMaterial3D.new()
var _panel_mat := StandardMaterial3D.new()
var _unreachable_mat := StandardMaterial3D.new()
var _seat_mat := StandardMaterial3D.new()
var _hatch_mat := StandardMaterial3D.new()
var _window_mat := StandardMaterial3D.new()


func _ready() -> void:
	if datum == null:
		datum = CabinDatum.new()
	_bulkhead_mat.albedo_color = Color(0.42, 0.47, 0.42)
	_bulkhead_mat.roughness = 0.9
	_bulkhead_mat.cull_mode = BaseMaterial3D.CULL_FRONT  # we are inside the vessel
	_wall_mat.shader = _wall_shader()
	_panel_mat.albedo_color = Color(0.08, 0.08, 0.09)
	_panel_mat.roughness = 0.6
	_unreachable_mat.albedo_color = Color(0.16, 0.12, 0.12)
	_seat_mat.albedo_color = Color(0.25, 0.25, 0.28)
	_hatch_mat.albedo_color = Color(0.35, 0.38, 0.35)
	_window_mat.albedo_color = Color(0.5, 0.7, 1.0, 0.25)
	_window_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rebuild()


func rebuild() -> void:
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
		# The seat-local model is defined relative to its design-eye placeholder;
		# rotate the complete assembly by the sourced SEDR installation cant.
		# The eye location itself remains provisional until a dimensioned SC-4
		# crew-station anchor is acquired.
		seat.transform = Transform3D(datum.seat_installation_basis(side[1]), eye)
		add_child(seat)
		var pan := BoxMesh.new()
		pan.size = datum.seat_pan
		_add_mesh(seat, "Pan", pan, Transform3D(Basis.IDENTITY, datum.seat_pan_centre), _seat_mat)
		var back := BoxMesh.new()
		back.size = datum.seat_back
		var back_basis := Basis(Vector3.RIGHT, deg_to_rad(datum.seat_back_angle_deg))
		_add_mesh(seat, "Back", back, Transform3D(back_basis, datum.seat_back_centre), _seat_mat)
		var eye_marker := SphereMesh.new()
		eye_marker.radius = 0.015
		eye_marker.height = 0.03
		_add_mesh(seat, "DesignEyePoint", eye_marker, Transform3D.IDENTITY, _window_mat)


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
		var glass := _add_mesh(plate, "Window", win, Transform3D(Basis.IDENTITY, Vector3(0, 0, wz)), _window_mat)
		glass.add_to_group("window")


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
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	for (int i = 0; i < 2; i++) {
		vec3 l = (window_inv[i] * vec4(world_pos, 1.0)).xyz;
		if (all(lessThan(abs(l), window_half))) { discard; }
	}
	ALBEDO = albedo.rgb;
	ROUGHNESS = 0.9;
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


## Node under which controls for [param panel_name] should be placed; its
## transform is the panel's datum plane (local +Z toward the crew).
func panel_node(panel_name: String) -> Node3D:
	return get_node_or_null("Panels/" + panel_name)
