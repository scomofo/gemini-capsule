## Appearance only, [estimated]. The standalone cabin and the moving controls
## use the same meshes. Neither preview creates a touch shape or a grab target.
@tool
extends RefCounted

const GRIP_Z := 0.13
const GRIP_Y := 0.10
const SIDES := 20


## NASM2022-02293, centre pedestal at the right edge of the open hatch:
## a flared black grip, scalloped forward edge, parallel bright ribs and a
## rounded transverse rest. Colours, profiles and dimensions are estimates.
static func attitude(base: Node3D, stick: Node3D) -> void:
	# Mesh +Y follows stick +Z. Mesh -Z faces the instrument panel.
	var axis := Basis(Vector3.RIGHT, PI / 2.0)
	var boot := _profile([
		Vector4(0, 31, 34, 34), Vector4(3, 32, 35, 35), Vector4(6, 31, 34, 34),
		Vector4(10, 26, 29, 29), Vector4(17, 25, 28, 28), Vector4(20, 23, 26, 26)])
	_piece(base, "Boot", boot, "hatch", Transform3D(axis, Vector3.ZERO))
	var shaft := _profile([
		Vector4(11, 17, 20, 20), Vector4(21, 19, 22, 22), Vector4(25, 19, 22, 22),
		Vector4(30, 17, 20, 20), Vector4(58, 13, 17, 16), Vector4(86, 14, 18, 17)])
	_piece(stick, "Shaft", shaft, "bezel", Transform3D(axis, Vector3.ZERO))
	var grip := _profile([
		Vector4(-45, 18, 24, 22), Vector4(-42, 19, 24, 22), Vector4(-38, 17, 21, 19),
		Vector4(-31, 16, 16, 17), Vector4(-24, 16, 17, 17), Vector4(-20, 16, 20, 17),
		Vector4(-16, 16, 18, 17), Vector4(-9, 16, 15, 17), Vector4(-3, 16, 17, 17),
		Vector4(1, 16, 20, 17), Vector4(5, 16, 18, 17), Vector4(12, 16, 15, 17),
		Vector4(19, 16, 17, 17), Vector4(24, 17, 21, 18), Vector4(29, 18, 22, 19),
		Vector4(33, 17, 20, 18), Vector4(35, 15, 18, 16)])
	var handle := _piece(stick, "Grip", grip, "bezel", Transform3D(axis, Vector3(0, 0, GRIP_Z)))

	# Batch the transverse rest, rounded cap and narrow side ribs together.
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cap := SphereMesh.new()
	cap.radius = 0.020
	cap.height = 0.013
	cap.radial_segments = 20
	cap.rings = 8
	trim.append_from(cap, 0, Transform3D(Basis.IDENTITY, Vector3(0, 0.035, 0)))
	var rest := CapsuleMesh.new()
	rest.radius = 0.006
	rest.height = 0.061
	rest.radial_segments = 12
	rest.rings = 4
	trim.append_from(rest, 0, Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0, 0.039, -0.009)))
	var rib := CylinderMesh.new()
	rib.top_radius = 0.00065
	rib.bottom_radius = 0.00065
	rib.height = 0.057
	rib.radial_segments = 6
	for side in [-1.0, 1.0]:
		for i in range(-2, 3):
			trim.append_from(rib, 0, Transform3D(Basis.IDENTITY, Vector3(side * 0.016, -0.005, i * 0.003)))
	_piece(handle, "Trim", trim.commit(), "buckle", Transform3D.IDENTITY)


## Only the T shape is supported (VR_INTERACTION §3). Retain the estimated
## span and section of the live bar. Let the stem slide into its base.
static func maneuver(base: Node3D, handle: Node3D) -> void:
	var foot := CylinderMesh.new()
	foot.top_radius = 0.024
	foot.bottom_radius = 0.026
	foot.height = 0.02
	foot.radial_segments = 20
	_piece(base, "Base", foot, "hatch", Transform3D(Basis.IDENTITY, Vector3(0, 0.01, 0)))
	var stem := CylinderMesh.new()
	stem.top_radius = 0.007
	stem.bottom_radius = 0.007
	stem.height = GRIP_Y
	stem.radial_segments = 16
	_piece(handle, "Stem", stem, "hatch", Transform3D(Basis.IDENTITY, Vector3(0, GRIP_Y * 0.5, 0)))
	var bar := CapsuleMesh.new()
	bar.radius = 0.012
	bar.height = 0.09
	bar.radial_segments = 16
	bar.rings = 5
	_piece(handle, "Bar", bar, "seat", Transform3D(Basis(Vector3.BACK, PI / 2.0), Vector3(0, GRIP_Y, 0)))


## Rounded rectangular sections. Each row gives height, half-width, forward
## depth and aft depth in mm. Only the fingers' side needs scalloping.
static func _profile(rows: Array[Vector4]) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows:
		for i in SIDES:
			var p := Vector2.from_angle(i * TAU / SIDES)
			p /= pow(pow(p.x, 4.0) + pow(p.y, 4.0), 0.25)
			var depth := row.z if p.y < 0 else row.w
			surface.add_vertex(Vector3(p.x * row.y, row.x, p.y * depth) * 0.001)
	for j in rows.size() - 1:
		for i in SIDES:
			var a := j * SIDES + i
			var b := j * SIDES + (i + 1) % SIDES
			for index in [a, b, b + SIDES, a, b + SIDES, a + SIDES]:
				surface.add_index(index)
	var top := (rows.size() - 1) * SIDES
	for i in range(1, SIDES - 1):
		for index in [0, i + 1, i, top, top + i, top + i + 1]:
			surface.add_index(index)
	surface.generate_normals()
	return surface.commit()


static func _piece(parent: Node3D, part: String, mesh: Mesh, role: String, xf: Transform3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = part
	instance.mesh = mesh
	instance.material_override = CabinMaterials.get_material(role)
	instance.transform = xf
	parent.add_child(instance)
	return instance
