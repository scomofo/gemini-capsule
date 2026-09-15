## Native photo-fit fascia, NASM A19670209000 and SEDR 300 Fig. 3-5 sheet 3.
## Topology is source supported; dimensions/profile vertices are provisional.
## These profiles replace the older uniform rectangular GLB scaffold at runtime.
class_name CabinPanelStructure
extends RefCounted

const DEPTH := 0.055


static func outline(p: Dictionary) -> PackedVector2Array:
	var half: Vector2 = p["size"] / 2.0
	match str(p["name"]):
		"LeftInstrumentPanel", "RightInstrumentPanel":
			var points := PackedVector2Array([
				Vector2(-0.22, -0.20), Vector2(0.164, -0.20),
				Vector2(0.298, 0.30), Vector2(0.248, 0.30),
				Vector2(0.08, 0.22), Vector2(-0.10, 0.18),
				Vector2(-0.19, 0.16), Vector2(-0.22, 0.10)])
			if p["name"] == "RightInstrumentPanel":
				for i in range(points.size()):
					points[i].x = -points[i].x
				points.reverse()
			return points
		"CentreInstrumentPanel":
			return PackedVector2Array([Vector2(-0.18, -0.23), Vector2(0.18, -0.23),
				Vector2(0.18, 0.50), Vector2(0.165, 0.535), Vector2(0.12, 0.55),
				Vector2(-0.12, 0.55), Vector2(-0.165, 0.535), Vector2(-0.18, 0.50)])
		"Pedestal":
			return PackedVector2Array([Vector2(-half.x * 0.8, -half.y),
				Vector2(half.x * 0.8, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)])
	return PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(half.x, half.y), Vector2(-half.x, half.y)])


static func contains(p: Dictionary, point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, outline(p))


static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Godot's visible winding is clockwise. Supply flat normals explicitly.
	var normal := (c - a).cross(b - a).normalized()
	for v in [a, b, c]:
		st.set_normal(normal)
		st.set_uv(Vector2(v.x, v.y) * 2.0)
		st.add_vertex(v)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangle(st, a, b, c)
	_triangle(st, a, c, d)


static func plate_mesh(p: Dictionary) -> ArrayMesh:
	var poly := outline(p)
	var indices := Geometry2D.triangulate_polygon(poly)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, indices.size(), 3):
		var a := poly[indices[i]]
		var b := poly[indices[i + 1]]
		var c := poly[indices[i + 2]]
		_triangle(st, Vector3(a.x, a.y, 0), Vector3(c.x, c.y, 0), Vector3(b.x, b.y, 0))
		_triangle(st, Vector3(a.x, a.y, -DEPTH), Vector3(b.x, b.y, -DEPTH), Vector3(c.x, c.y, -DEPTH))
	for i in range(poly.size()):
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		_quad(st, Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0),
			Vector3(b.x, b.y, -DEPTH), Vector3(a.x, a.y, -DEPTH))
	st.index()
	return st.commit()


static func _mesh(parent: Node3D, mesh_name: String, mesh: Mesh, xf: Transform3D, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = mesh_name
	node.mesh = mesh
	node.transform = xf
	node.material_override = material
	parent.add_child(node)
	return node


static func _box(parent: Node3D, mesh_name: String, size: Vector3, pos: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent, mesh_name, mesh, Transform3D(Basis.IDENTITY, pos), material)


static func _bridge(parent: Node3D, mesh_name: String, front_a: Vector3, front_b: Vector3, width_a: float, width_b: float, material: Material) -> void:
	# Centre tower / pedestal / roof joints are actual surfaces, not floating trim.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := front_a + Vector3(-width_a, 0, 0)
	var b := front_a + Vector3(width_a, 0, 0)
	var c := front_b + Vector3(width_b, 0, 0)
	var d := front_b + Vector3(-width_b, 0, 0)
	_quad(st, a, d, c, b)
	_quad(st, a, b, c, d)
	_mesh(parent, mesh_name, st.commit(), Transform3D.IDENTITY, material)


static func build(cabin: Node3D, datum: CabinDatum) -> void:
	var root := Node3D.new()
	root.name = "PanelStructure"
	cabin.add_child(root)
	var metal := CabinMaterials.get_material("panel_face")
	var dark := CabinMaterials.get_material("seat")
	var hatch := CabinMaterials.get_material("hatch")
	var by_name := {}
	for p in datum.panels:
		by_name[p["name"]] = p
		var mount: Transform3D = CabinDatum.panel_transform(p)
		# A deep flange ties each instrument wing to the forward structure.
		# The thin top lip follows the source silhouette and stays outside controls.
		if p["name"] in ["LeftInstrumentPanel", "RightInstrumentPanel", "CentreInstrumentPanel"]:
			var profile := outline(p)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(profile.size()):
				var a := profile[i]
				var b := profile[(i + 1) % profile.size()]
				_quad(st, Vector3(a.x, a.y, -0.008), Vector3(b.x, b.y, -0.008),
					Vector3(b.x, b.y, -0.12), Vector3(a.x, a.y, -0.12))
			_mesh(root, str(p["name"]) + "Carrier", st.commit(), mount, hatch)
	var centre: Transform3D = CabinDatum.panel_transform(by_name["CentreInstrumentPanel"])
	var overhead: Transform3D = CabinDatum.panel_transform(by_name["OverheadPanel"])
	var pedestal: Transform3D = CabinDatum.panel_transform(by_name["Pedestal"])
	_bridge(root, "TowerToOverhead", centre * Vector3(0, 0.55, -0.002),
		overhead * Vector3(0, -0.17, -0.002), 0.12, 0.18, metal)
	_bridge(root, "TowerToPedestal", centre * Vector3(0, -0.23, -0.002),
		pedestal * Vector3(0, 0.17, -0.002), 0.18, 0.15, metal)
	# Spine between the two hatch apertures, visible above and behind the tower.
	_box(root, "HatchCentreSpine", Vector3(0.11, 0.07, 0.85), Vector3(0, 0.70, 0.20), hatch)
	# Narrow central console and side walls descend from the pedestal between
	# the legs. Their approximate dimensions are NOT a seat-clearance survey.
	# The console roof must stay below the landing-button faces on the low
	# end of the sloped pedestal; a knee-height box encloses those controls.
	_box(root, "CentreConsole", Vector3(0.20, 0.16, 0.62), Vector3(0, -0.61, -0.03), metal)
	for side in [-1.0, 1.0]:
		var suffix := "L" if side < 0 else "R"
		_box(root, "ConsoleRail" + suffix, Vector3(0.025, 0.025, 0.62), Vector3(side * 0.11, -0.515, -0.03), dark)
		# Low foot-well floor and outboard return close the space beneath each
		# wing without putting a false flat bulkhead across the crew's leg space.
		_box(root, "FootWellFloor" + suffix, Vector3(0.43, 0.035, 0.48), Vector3(side * 0.39, -0.51, -0.59), dark)
		_box(root, "FootWellOuter" + suffix, Vector3(0.045, 0.22, 0.48), Vector3(side * 0.63, -0.385, -0.59), hatch)
		# The two named switch/CB regions are adjoining subdivisions of ONE
		# side bank (FAM sheet 4), not disconnected plates under the centre.
		_box(root, "SideBankBacking" + suffix, Vector3(0.045, 0.49, 0.52), Vector3(side * 0.7275, 0.065, 0.05), hatch)
