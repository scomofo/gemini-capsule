## Parameterized M1 cabin blockout.
##
## IMPORTANT: crew-station dimensions in reference/datum_sheet.md are still
## TBD. Values below are intentionally tagged as provisional estimates so the
## blockout can support VR reach/eyepoint validation without becoming a source
## of historical truth. Replace values only when the datum sheet is updated.
extends Node3D
class_name CabinBlockout

@export_group("Provisional cabin dimensions (metres)")
@export var cabin_width := 2.05
@export var cabin_depth := 1.55
@export var cabin_height := 1.45
@export var shell_thickness := 0.035

@export_group("Crew station")
@export var command_pilot_x := -0.38
@export var seat_anchor_z := 0.22
@export var design_eye_height := 1.05
@export var seat_back_angle_deg := 18.0

@export_group("Panel planes")
@export var centre_panel_width := 0.76
@export var centre_panel_height := 0.56
@export var centre_panel_z := -0.58
@export var centre_panel_y := 0.86
@export var centre_panel_tilt_deg := 20.0
@export var side_panel_width := 0.44
@export var side_panel_toe_deg := 23.0

@onready var command_pilot_seat_anchor: Marker3D = $Datums/CommandPilotSeatAnchor
@onready var command_pilot_design_eye: Marker3D = $Datums/CommandPilotDesignEye


func _ready() -> void:
	_sync_datums()
	_build_blockout()


func get_command_pilot_seat_anchor() -> Vector3:
	return command_pilot_seat_anchor.position


func get_command_pilot_design_eye() -> Vector3:
	return command_pilot_design_eye.position


func get_panel_planes() -> Array[Node3D]:
	var planes: Array[Node3D] = []
	for child in $Geometry/Panels.get_children():
		planes.append(child)
	return planes


func _sync_datums() -> void:
	command_pilot_seat_anchor.position = Vector3(command_pilot_x, 0.0, seat_anchor_z)
	command_pilot_design_eye.position = Vector3(command_pilot_x, design_eye_height, seat_anchor_z)


func _build_blockout() -> void:
	for child in $Geometry.get_children():
		if child.name != "Panels":
			child.queue_free()
	for child in $Geometry/Panels.get_children():
		child.queue_free()

	var shell_mat := _material(Color(0.30, 0.34, 0.31, 1.0), 0.92)
	var panel_mat := _material(Color(0.19, 0.22, 0.20, 1.0), 0.86)
	var seat_mat := _material(Color(0.22, 0.24, 0.22, 1.0), 0.95)
	var datum_mat := _material(Color(0.95, 0.67, 0.16, 0.45), 0.7, true)

	# Pressure-vessel envelope. Deliberately primitive until source dimensions
	# graduate from estimated/TBD in the datum sheet.
	_add_box($Geometry, "Floor", Vector3(cabin_width, shell_thickness, cabin_depth), Vector3(0, -shell_thickness * 0.5, 0), Vector3.ZERO, shell_mat)
	_add_box($Geometry, "Roof", Vector3(cabin_width, shell_thickness, cabin_depth), Vector3(0, cabin_height + shell_thickness * 0.5, 0), Vector3.ZERO, shell_mat)
	_add_box($Geometry, "LeftWall", Vector3(shell_thickness, cabin_height, cabin_depth), Vector3(-cabin_width * 0.5, cabin_height * 0.5, 0), Vector3.ZERO, shell_mat)
	_add_box($Geometry, "RightWall", Vector3(shell_thickness, cabin_height, cabin_depth), Vector3(cabin_width * 0.5, cabin_height * 0.5, 0), Vector3.ZERO, shell_mat)
	_add_box($Geometry, "AftWall", Vector3(cabin_width, cabin_height, shell_thickness), Vector3(0, cabin_height * 0.5, cabin_depth * 0.5), Vector3.ZERO, shell_mat)

	# Seat envelopes provide a physical sanity check for eye position and reach.
	_add_seat("CommandPilotSeat", command_pilot_x, seat_mat)
	_add_seat("PilotSeat", -command_pilot_x, seat_mat)

	# Three primary panel planes. These are validation surfaces, not final panels.
	_add_box($Geometry/Panels, "CentrePanelPlane", Vector3(centre_panel_width, centre_panel_height, 0.025), Vector3(0, centre_panel_y, centre_panel_z), Vector3(deg_to_rad(-centre_panel_tilt_deg), 0, 0), panel_mat)
	_add_box($Geometry/Panels, "LeftPanelPlane", Vector3(side_panel_width, centre_panel_height, 0.025), Vector3(-0.60, centre_panel_y - 0.02, centre_panel_z + 0.08), Vector3(deg_to_rad(-centre_panel_tilt_deg), deg_to_rad(-side_panel_toe_deg), 0), panel_mat)
	_add_box($Geometry/Panels, "RightPanelPlane", Vector3(side_panel_width, centre_panel_height, 0.025), Vector3(0.60, centre_panel_y - 0.02, centre_panel_z + 0.08), Vector3(deg_to_rad(-centre_panel_tilt_deg), deg_to_rad(side_panel_toe_deg), 0), panel_mat)

	# Window-clearance proxies. Amber/translucent means "reference TBD".
	_add_box($Geometry, "LeftWindowProxy", Vector3(0.46, 0.30, 0.018), Vector3(-0.46, 1.17, -0.735), Vector3(deg_to_rad(-14), deg_to_rad(-8), 0), datum_mat)
	_add_box($Geometry, "RightWindowProxy", Vector3(0.46, 0.30, 0.018), Vector3(0.46, 1.17, -0.735), Vector3(deg_to_rad(-14), deg_to_rad(8), 0), datum_mat)


func _add_seat(node_name: String, x: float, mat: Material) -> void:
	_add_box($Geometry, node_name + "Base", Vector3(0.48, 0.12, 0.52), Vector3(x, 0.22, 0.20), Vector3.ZERO, mat)
	_add_box($Geometry, node_name + "Back", Vector3(0.48, 0.72, 0.10), Vector3(x, 0.60, 0.38), Vector3(deg_to_rad(-seat_back_angle_deg), 0, 0), mat)


func _add_box(parent: Node, node_name: String, size: Vector3, position: Vector3, rotation: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = position
	instance.rotation = rotation
	instance.material_override = mat
	parent.add_child(instance)
	return instance


func _material(color: Color, roughness: float, transparent := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat
