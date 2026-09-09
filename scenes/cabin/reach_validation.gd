## Visual M1 reach-validation aid.
##
## This is not an anthropometric truth model. The radius and shoulder offset
## are provisional engineering aids until documented crew-station dimensions
## and reach data are added to reference/datum_sheet.md.
extends Node3D
class_name ReachValidation

@export var reach_radius := 0.78
@export var shoulder_drop_from_eye := 0.20
@export var shoulder_back_from_eye := 0.08
@export var show_envelope := true

var _cabin: CabinBlockout


func _ready() -> void:
	_cabin = get_parent() as CabinBlockout
	assert(_cabin != null, "ReachValidation must be a child of CabinBlockout")
	position = _cabin.get_command_pilot_design_eye() + Vector3(0.0, -shoulder_drop_from_eye, shoulder_back_from_eye)
	if show_envelope:
		_build_envelope()


func panel_centre_distance(panel: Node3D) -> float:
	return global_position.distance_to(panel.global_position)


func panel_centre_within_provisional_reach(panel: Node3D) -> bool:
	return panel_centre_distance(panel) <= reach_radius


func report() -> Dictionary:
	var result := {}
	for panel in _cabin.get_panel_planes():
		result[panel.name] = {
			"distance_m": panel_centre_distance(panel),
			"within_provisional_reach": panel_centre_within_provisional_reach(panel),
		}
	return result


func _build_envelope() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = reach_radius
	sphere.height = reach_radius * 2.0
	sphere.radial_segments = 24
	sphere.rings = 12

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.72, 0.95, 0.09)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "ProvisionalReachEnvelope"
	mesh_instance.mesh = sphere
	mesh_instance.material_override = mat
	add_child(mesh_instance)
