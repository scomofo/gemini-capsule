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

var _wall_mat := StandardMaterial3D.new()
var _panel_mat := StandardMaterial3D.new()
var _unreachable_mat := StandardMaterial3D.new()
var _seat_mat := StandardMaterial3D.new()
var _hatch_mat := StandardMaterial3D.new()
var _window_mat := StandardMaterial3D.new()


func _ready() -> void:
	if datum == null:
		datum = CabinDatum.new()
	_wall_mat.albedo_color = Color(0.42, 0.47, 0.42)
	_wall_mat.roughness = 0.9
	_wall_mat.cull_mode = BaseMaterial3D.CULL_FRONT  # we are inside the vessel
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
	_add_mesh(vessel, "AftBulkhead", aft, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, datum.aft_z)), _wall_mat)
	var fwd := CylinderMesh.new()
	fwd.top_radius = datum.forward_radius
	fwd.bottom_radius = datum.forward_radius
	fwd.height = 0.01
	fwd.radial_segments = 48
	_add_mesh(vessel, "ForwardBulkhead", fwd, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0, datum.forward_z)), _wall_mat)


func _build_seats() -> void:
	for side in [["CommandPilotSeat", -1.0], ["PilotSeat", 1.0]]:
		var seat := Node3D.new()
		seat.name = side[0]
		var eye := datum.eye_point_cmd
		eye.x = absf(eye.x) * side[1]
		seat.position = eye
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
		var plate := BoxMesh.new()
		plate.size = Vector3(datum.hatch_size.x, 0.03, datum.hatch_size.y)
		var plate_xf := Transform3D(Basis.IDENTITY, Vector3(-side[1] * datum.hatch_size.x / 2.0, 0, 0))
		_add_mesh(hinge, "Plate", plate, plate_xf, _hatch_mat)
		var win := BoxMesh.new()
		win.size = Vector3(datum.window_size.x, 0.035, datum.window_size.y)
		var win_xf := Transform3D(Basis.IDENTITY,
			Vector3(-side[1] * datum.hatch_size.x / 2.0, 0, datum.window_offset_along))
		_add_mesh(hinge, "Window", win, win_xf, _window_mat)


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
