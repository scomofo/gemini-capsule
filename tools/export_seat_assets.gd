## Reproducible native Godot authoring/export for GEO_SEATS and its soft goods.
## Run: godot --headless --xr-mode off --path . -s tools/export_seat_assets.gd
## Optional: -- --output=/absolute/path/seats.glb
##
## Contract: an identity root in CabinDatum's cabin frame, metres, +Y hatch,
## -Z nose, +X pilot. Both installed seats retain their source transforms.
## Eye stations and cushion/strap shapes remain estimated/photo-fit; only
## the installation cants have the SEDR locator recorded in CabinDatum.
## No Blender conversion, new collision, interaction or flight hardware.
##
## Native runtime remains the authoring authority. glTF has no triplanar
## material, so the interchange copy uses per-triangle dominant-axis UVs
## at the existing estimated four tiles/metre. This changes texture mapping,
## not geometry. Texture projection seams are an interchange limitation.
extends SceneTree

const CABIN = preload("res://scenes/cabin/cabin_blockout.gd")
const OUTPUT := "res://assets/models/seats.glb"
const SEATS := ["CommandPilotSeat", "PilotSeat"]
const EPS := 0.00001

var _materials: Dictionary = {}


func _initialize() -> void:
	call_deferred("_export")


func _export() -> void:
	var output := OUTPUT
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
	var scene := _build()
	if scene == null:
		quit(1)
		return
	var document := GLTFDocument.new()
	document.image_format = "PNG"
	var state := GLTFState.new()
	var error := document.append_from_scene(scene, state)
	if error == OK:
		error = DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output).get_base_dir())
	if error == OK:
		error = document.write_to_filesystem(state, output)
	if error != OK:
		push_error("Seat export failed: %s" % error_string(error))
		scene.free()
		quit(1)
		return
	var imported := GLTFState.new()
	error = document.append_from_file(output, imported)
	var restored := document.generate_scene(imported) if error == OK else null
	var valid := restored != null and _verify_round_trip(scene, restored)
	if valid:
		print("Seat export verified: %s; two seats, six meshes, five materials, embedded soft-goods textures, retained datums." % output)
	if restored != null:
		restored.free()
	scene.free()
	quit(0 if valid else 1)


func _build() -> Node3D:
	for role in ["seat_covering", "restraint_webbing"]:
		if not CabinMaterials.delivered(role):
			push_error("Missing seat map set: %s; import project assets before exporting." % role)
			return null
	# Build only the canonical seats outside the tree; do not run cabin _ready,
	# load unrelated panels or move the cabin's other presentation assemblies.
	var cabin := CABIN.new()
	cabin.datum = CabinDatum.new()
	cabin._seat_mat = CabinMaterials.get_material("seat")
	cabin._build_seats()
	var scene := Node3D.new()
	scene.name = "GeminiSeatsEstimated"
	var marker := Node3D.new()
	marker.name = "DATUM_ROOT"
	scene.add_child(marker)
	for seat_name in SEATS:
		var seat := cabin.get_node(seat_name) as Node3D
		cabin.remove_child(seat)
		scene.add_child(seat)
		# Preserve the datum transform as an empty node; QA eye spheres are
		# references, not part of the physical seat asset.
		var eye := seat.get_node("DesignEyePoint") as Node3D
		var eye_datum := Node3D.new()
		eye_datum.transform = eye.transform
		seat.remove_child(eye)
		eye.free()
		eye_datum.name = "DesignEyePoint"
		seat.add_child(eye_datum)
		for mesh_name in ["Pan", "Back", "InstalledStructure"]:
			_prepare_mesh(seat.get_node(mesh_name) as MeshInstance3D)
		# glTF exporters require globally unique names even though Godot
		# accepts duplicates below different parents. Prefix only this copy.
		for child in seat.get_children():
			child.name = seat_name + "_" + str(child.name)
	cabin.free()
	_set_owner(scene, scene)
	return scene


func _set_owner(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		_set_owner(child, owner_node)


func _prepare_mesh(instance: MeshInstance3D) -> void:
	var source := instance.mesh
	var result := ArrayMesh.new()
	var roles := ["hatch", "bezel", "seat", "seat_covering", "restraint_webbing"]
	for index in source.get_surface_count():
		var original := instance.material_override if instance.material_override != null else source.surface_get_material(index)
		var role: String = roles[index] if instance.name == "InstalledStructure" else "seat"
		if not _materials.has(role):
			var copy := original.duplicate() as StandardMaterial3D
			copy.resource_name = "estimated_" + role
			copy.uv1_triplanar = false
			copy.uv1_scale = Vector3.ONE
			_materials[role] = copy
		var material := _materials[role] as StandardMaterial3D
		var arrays := source.surface_get_arrays(index)
		if original.uv1_triplanar:
			var surface := _project_surface(arrays, original.uv1_scale)
			surface.set_material(material)
			surface.commit(result)
		else:
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			result.surface_set_material(result.get_surface_count() - 1, material)
	instance.material_override = null
	instance.mesh = result


func _project_surface(arrays: Array, tile_scale: Vector3) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if indices.is_empty():
		indices.resize(positions.size())
		for i in positions.size():
			indices[i] = i
	for triangle in range(0, indices.size(), 3):
		var a := positions[indices[triangle]]
		var b := positions[indices[triangle + 1]]
		var c := positions[indices[triangle + 2]]
		var axis := (c - a).cross(b - a).abs().max_axis_index()
		for corner in 3:
			var i := indices[triangle + corner]
			var p := positions[i] * tile_scale
			var uv := Vector2(p.x, -p.y)
			if axis == Vector3.AXIS_X:
				uv = Vector2(p.z, -p.y)
			elif axis == Vector3.AXIS_Y:
				uv = Vector2(p.x, -p.z)
			surface.set_uv(uv)
			surface.set_normal(normals[i])
			surface.add_vertex(positions[i])
	surface.generate_tangents()
	surface.index()
	return surface


func _verify_round_trip(expected: Node3D, actual: Node3D) -> bool:
	if actual.get_node_or_null("DATUM_ROOT") == null:
		push_error("Export lost DATUM_ROOT.")
		return false
	for seat_name in SEATS:
		for child_name in ["", "Pan", "Back", "InstalledStructure", "DesignEyePoint"]:
			var path: String = seat_name if child_name == "" else "%s/%s_%s" % [seat_name, seat_name, child_name]
			var source := expected.get_node_or_null(path) as Node3D
			var target := actual.get_node_or_null(path) as Node3D
			if source == null or target == null or not source.transform.is_equal_approx(target.transform):
				push_error("Export changed/lost seat datum: %s" % path)
				return false
			if source is MeshInstance3D:
				if not target is MeshInstance3D or not _verify_mesh(source.mesh, target.mesh, path):
					return false
	return true


func _verify_mesh(source: Mesh, target: Mesh, path: String) -> bool:
	if source.get_surface_count() != target.get_surface_count():
		push_error("Export changed mesh surfaces: %s" % path)
		return false
	if not source.get_aabb().is_equal_approx(target.get_aabb()):
		push_error("Export changed mesh bounds: %s" % path)
		return false
	for index in source.get_surface_count():
		var before := source.surface_get_arrays(index)
		var after := target.surface_get_arrays(index)
		# Import optimizes vertex/triangle order. Compare oriented triangle
		# multisets, allowing cyclic corner rotation but not reversed winding.
		var a := _triangle_positions(before)
		var b := _triangle_positions(after)
		if _triangle_counts(a) != _triangle_counts(b):
			push_error("Export changed triangle geometry or winding: %s" % path)
			return false
		var material := target.surface_get_material(index) as StandardMaterial3D
		var original := source.surface_get_material(index) as StandardMaterial3D
		if material == null or material.resource_name != original.resource_name:
			push_error("Export lost material: %s" % path)
			return false
		if original.albedo_texture != null:
			if material.albedo_texture == null or material.roughness_texture == null or material.normal_texture == null:
				push_error("Export lost embedded soft-goods textures: %s" % path)
				return false
	return true


func _triangle_positions(arrays: Array) -> PackedVector3Array:
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if indices.is_empty():
		return positions
	var result := PackedVector3Array()
	for index in indices:
		result.append(positions[index])
	return result


func _triangle_counts(positions: PackedVector3Array) -> Dictionary:
	var counts := {}
	for triangle in range(0, positions.size(), 3):
		var corners: Array[String] = []
		for corner in 3:
			var p := positions[triangle + corner].snapped(Vector3.ONE * EPS)
			corners.append("%.5f,%.5f,%.5f" % [p.x, p.y, p.z])
		var rotations := ["|".join(corners), "|".join([corners[1], corners[2], corners[0]]),
			"|".join([corners[2], corners[0], corners[1]])]
		rotations.sort()
		counts[rotations[0]] = int(counts.get(rotations[0], 0)) + 1
	return counts
