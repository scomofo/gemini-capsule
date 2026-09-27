## Runtime exterior geometry for the Gemini IV re-entry module and adapter.
##
## The outer mould line is not modelled here. It is read from
## `assets/data/art/gemini_oml_profile.json`, the same file the offline
## Blender build (`tools/blender/oml_profile.py`) reads, so the in-engine
## exterior and the exported GLB cannot drift apart. Every station and
## diameter in that file is transcribed from McDonnell 52-00103 Rev B, each
## point marked `drawing` (printed on the sheet) or `derived` (station
## arithmetic or a printed angle).
##
## This is the envelope only: no hatches, windows, thruster ports, shingle
## relief or retro faces. It exists so there is something dimensionally
## honest on screen before the Blender assemblies land, and so the drawing
## can be checked in the engine rather than only in a test. The rendered
## section meshes (build_node) carry normals, tangents and UVs so the
## delivered material maps land the right way round: U runs around the
## body and V along it, so the Rene 41 corrugation ridges (which run along
## +V in the map) run fore and aft, as the flown S/C 4 shingles' beads do.
##
## Meshes are built in the simulator body frame (+X nose, +Y starboard,
## +Z crew-down), in metres, with the body origin at the legacy structural
## origin, so a built mesh needs no transform to sit on the datum.
class_name GeminiExterior
extends RefCounted

const PROFILE_PATH := "res://assets/data/art/gemini_oml_profile.json"
const REENTRY_MODULE := "GEO_REENTRY_MODULE"
const ADAPTER := "GEO_ADAPTER"
const DEFAULT_SEGMENTS := 64

static var _data: Dictionary = {}


static func _profile_data() -> Dictionary:
	if not _data.is_empty():
		return _data
	var f := FileAccess.open(PROFILE_PATH, FileAccess.READ)
	if f == null:
		push_error("GeminiExterior: cannot open %s" % PROFILE_PATH)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GeminiExterior: %s is not a JSON object" % PROFILE_PATH)
		return {}
	_data = parsed
	return _data


static func assemblies() -> Array:
	var names: Array = (_profile_data().get("assemblies", {}) as Dictionary).keys()
	names.sort()
	return names


## Profile rows of an assembly as dictionaries, nose first.
static func points(assembly: String) -> Array:
	var all: Dictionary = _profile_data().get("assemblies", {})
	if not all.has(assembly):
		return []
	return (all[assembly] as Dictionary).get("points", [])


## Body X (m) of a legacy station, matching GeminiFrame.
static func station_to_body_x_m(station_in: float) -> float:
	return station_in * Units.INCH_IN_M


## (body_x_m, radius_m) pairs, nose first.
static func profile_body_m(assembly: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for row in points(assembly):
		var station := float(row["station_in"])
		var diameter := float(row["diameter_in"])
		out.append(Vector2(station_to_body_x_m(station), diameter * Units.INCH_IN_M * 0.5))
	return out


## Cone half-angle in degrees between two profile rows, measured from the
## axis: 0 for a cylinder, 90 for a flat face.
static func half_angle_deg(a: Dictionary, b: Dictionary) -> float:
	var run: float = absf(float(a["station_in"]) - float(b["station_in"]))
	var rise: float = absf(float(b["diameter_in"]) - float(a["diameter_in"])) * 0.5
	if is_zero_approx(run):
		return 90.0
	return rad_to_deg(atan2(rise, run))


## Station (in) of a named datum marker, or NAN if the assembly has no such
## marker. DATUM_ROOT is the body origin and is not stored in the file.
static func datum_station_in(assembly: String, marker: String) -> float:
	if marker == "DATUM_ROOT":
		return 0.0
	var all: Dictionary = _profile_data().get("assemblies", {})
	if not all.has(assembly):
		return NAN
	var markers: Dictionary = (all[assembly] as Dictionary).get("datum_markers", {})
	return float(markers.get(marker, NAN))


## Revolve an assembly's profile about the body X axis.
##
## Points on the axis collapse to a single vertex, so the nose tip and the
## heat-shield apex close with triangles. Open ends, which the adapter has at
## both ends, are capped with a flat fan when `cap_ends` is true; the cap is a
## modelling convenience and adds no station or diameter of its own.
static func build_mesh(assembly: String, segments: int = DEFAULT_SEGMENTS) -> ArrayMesh:
	var profile := profile_body_m(assembly)
	if profile.size() < 2 or segments < 3:
		return null
	return _revolve_profile(profile, segments)


static func _revolve_profile(profile: Array[Vector2], segments: int) -> ArrayMesh:
	if profile.size() < 2 or segments < 3:
		return null
	var cap_ends := true
	var verts := PackedVector3Array()
	var rings: Array[PackedInt32Array] = []
	for point in profile:
		var ring := PackedInt32Array()
		if point.y <= 0.0:
			verts.append(Vector3(point.x, 0.0, 0.0))
			ring.append(verts.size() - 1)
		else:
			for step in segments:
				var theta := TAU * float(step) / float(segments)
				verts.append(Vector3(point.x, point.y * cos(theta), point.y * sin(theta)))
				ring.append(verts.size() - 1)
		rings.append(ring)

	var indices := PackedInt32Array()
	for band in rings.size() - 1:
		var fwd := rings[band]
		var aft := rings[band + 1]
		if fwd.size() == 1 and aft.size() == 1:
			continue
		if fwd.size() == 1:
			for step in segments:
				_tri(indices, fwd[0], aft[step], aft[(step + 1) % segments])
			continue
		if aft.size() == 1:
			for step in segments:
				_tri(indices, aft[0], fwd[(step + 1) % segments], fwd[step])
			continue
		for step in segments:
			var nxt := (step + 1) % segments
			_tri(indices, fwd[step], aft[step], aft[nxt])
			_tri(indices, fwd[step], aft[nxt], fwd[nxt])

	if cap_ends:
		for entry in [[rings[0], true], [rings[rings.size() - 1], false]]:
			var ring: PackedInt32Array = entry[0]
			if ring.size() == 1:
				continue
			verts.append(Vector3(verts[ring[0]].x, 0.0, 0.0))
			var centre := verts.size() - 1
			for step in segments:
				var nxt := (step + 1) % segments
				if bool(entry[1]):
					_tri(indices, centre, ring[step], ring[nxt])
				else:
					_tri(indices, centre, ring[nxt], ring[step])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _tri(indices: PackedInt32Array, a: int, b: int, c: int) -> void:
	indices.append(a)
	indices.append(b)
	indices.append(c)


## Station ranges that carry one material each.
##
## The re-entry module is three materials, not one. The NASM A19670209000
## object record gives the cylindrical section as beryllium alloy, the conical
## section as Rene 41 and the heat shield as a silicone elastomer, so painting
## the whole assembly in a single material would contradict the record the
## geometry is built from.
##
## The adapter is deliberately unsourced. A supplied note put Rene 41 there,
## but the object record does not cover the adapter, so it gets a material
## that says it is unsourced rather than borrowing the cone's.
const SECTIONS := [
	{
		"name": "RCS_BERYLLIUM", "assembly": REENTRY_MODULE,
		"from_in": 238.97, "to_in": 173.97, "role": "beryllium_shingle",
	},
	{
		"name": "CONE_RENE41", "assembly": REENTRY_MODULE,
		"from_in": 173.97, "to_in": 103.44, "role": "rene41_conical",
	},
	{
		"name": "HEAT_SHIELD", "assembly": REENTRY_MODULE,
		"from_in": 103.44, "to_in": 100.577, "role": "heat_shield",
	},
	{
		"name": "ADAPTER", "assembly": ADAPTER,
		"from_in": 103.44, "to_in": 13.44, "role": "exterior_unsourced",
	},
]


## Revolve only the profile points within a station range, inclusive.
static func build_section_mesh(assembly: String, from_in: float, to_in: float,
		segments: int = DEFAULT_SEGMENTS) -> ArrayMesh:
	var kept: Array[Vector2] = []
	for row in points(assembly):
		var station := float(row["station_in"])
		if station <= from_in + 1e-9 and station >= to_in - 1e-9:
			var diameter := float(row["diameter_in"])
			kept.append(Vector2(station_to_body_x_m(station), diameter * Units.INCH_IN_M * 0.5))
	if kept.size() < 2:
		return null
	return _revolve_textured(kept, segments)


## Metres of material map per UV unit; the delivered maps tile 1 m square.
const UV_TILE_M := 1.0


## A revolved section for rendering: every profile band gets its own ring
## pair (flat along the profile, smooth around it), a seam column
## duplicated at 360 degrees, analytic outward normals and tangents.
## U = angle x the section's mean radius, so a line of constant U is a
## meridian and map ridges along V follow the body's generatrix; V is the
## slant distance along the profile from the section's forward end. Open
## ends are capped with a flat fan, as in _revolve_profile().
static func _revolve_textured(profile: Array[Vector2], segments: int) -> ArrayMesh:
	var mean_r := 0.0
	for p in profile:
		mean_r += p.y
	mean_r /= float(profile.size())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	var slant := 0.0
	for band in profile.size() - 1:
		var a := profile[band]
		var b := profile[band + 1]
		var length := a.distance_to(b)
		if length <= 0.0:
			continue
		# Outward meridian normal of the band: (dr, -dx) / length.
		var n := Vector2(b.y - a.y, -(b.x - a.x)) / length
		var base := count
		for ring in [a, b]:
			var v: float = (slant + (0.0 if ring == a else length)) / UV_TILE_M
			for step in segments + 1:
				var theta := TAU * float(step) / float(segments)
				st.set_normal(Vector3(n.x, n.y * cos(theta), n.y * sin(theta)).normalized())
				st.set_uv(Vector2(theta * mean_r / UV_TILE_M, v))
				st.add_vertex(Vector3(ring.x, ring.y * cos(theta), ring.y * sin(theta)))
				count += 1
		for step in segments:
			var f0 := base + step
			var f1 := base + step + 1
			var a0 := base + segments + 1 + step
			var a1 := a0 + 1
			# A ring on the axis collapses one triangle of each quad.
			if b.y > 0.0:
				st.add_index(f0); st.add_index(a0); st.add_index(a1)
			if a.y > 0.0:
				st.add_index(f0); st.add_index(a1); st.add_index(f1)
		slant += length
	for entry in [[profile[0], 1.0], [profile[profile.size() - 1], -1.0]]:
		var end: Vector2 = entry[0]
		if end.y <= 0.0:
			continue
		var facing: float = entry[1]
		var centre := count
		st.set_normal(Vector3(facing, 0.0, 0.0))
		st.set_uv(Vector2.ZERO)
		st.add_vertex(Vector3(end.x, 0.0, 0.0))
		count += 1
		for step in segments + 1:
			var theta := TAU * float(step) / float(segments)
			st.set_normal(Vector3(facing, 0.0, 0.0))
			st.set_uv(Vector2(cos(theta), sin(theta)) * end.y / UV_TILE_M)
			st.add_vertex(Vector3(end.x, end.y * cos(theta), end.y * sin(theta)))
			count += 1
		for step in segments:
			if facing > 0.0:
				st.add_index(centre); st.add_index(centre + 1 + step); st.add_index(centre + 2 + step)
			else:
				st.add_index(centre); st.add_index(centre + 2 + step); st.add_index(centre + 1 + step)
	st.generate_tangents()
	return st.commit()


## Both assemblies as MeshInstance3D children of one node, on the datum, split
## into material sections. Each section carries the material its role names;
## where the delivered maps are absent the material falls back to its
## estimated colour, so this never fails to build.
static func build_node(segments: int = DEFAULT_SEGMENTS) -> Node3D:
	var root := Node3D.new()
	root.name = "GeminiExterior"
	for section in SECTIONS:
		var mesh := build_section_mesh(
			str(section["assembly"]), float(section["from_in"]), float(section["to_in"]), segments)
		if mesh == null:
			continue
		var instance := MeshInstance3D.new()
		instance.name = str(section["name"])
		instance.mesh = mesh
		instance.material_override = CabinMaterials.get_material(str(section["role"]))
		root.add_child(instance)
	return root
