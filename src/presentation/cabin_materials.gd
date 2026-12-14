## Shared cabin materials (ROADMAP M5A, ART_PIPELINE.md §7 and §11). One
## instance per role so every panel plate, seat, hatch and pane shares a
## material, and one provenance record per role saying which reference
## justified the look. Every colour here is a qualitative reading of period
## photographs, so every row is [estimated]; the M3 asset pass replaces
## them with measured PBR sets and keeps the role names.
class_name CabinMaterials
extends RefCounted

## Role -> {basis, confidence}. Kept next to the materials so a colour
## change has to update its justification (test_cabin_materials.gd).
const PROVENANCE := {
	"wall": {"basis": "PBR_CABIN_PAINTED_METAL, measured off the NASM A19670209000 interior panorama (art/materials/cabin_painted_metal/MEASUREMENT.json); the estimated grey-green from S65-30548/30549 is the fallback when the delivered maps are absent", "confidence": "measured"},
	"bulkhead": {"basis": "Same delivered material as the wall; the fallback estimate is darker for the aft shadow", "confidence": "measured"},
	"panel_face": {"basis": "PBR_PANEL_FACE, measured off the NASM A19670209000 interior panorama (art/materials/panel_face/MEASUREMENT.json). This REPLACES the earlier near-black estimate, which read the plates from 1965 film frames where they sit in shadow behind bright windows and conflated the black instrument faces and switch panels with the plate itself. The measured plate is about seven times brighter: 0.550 linear against 0.075", "confidence": "measured"},
	"panel_unreachable": {"basis": "QA tint for pilot-side plates (M1_ACCEPTANCE.md); never ships", "confidence": "qa_only"},
	"seat": {"basis": "Dark grey seat structure and pan in S65-29642; dark head pads and cushion binding qualitatively fitted to NASM2022-02293/02299. Pale padding and webbing use separate delivered photo-sampled materials, with estimated roughness and relief", "confidence": "estimated"},
	"seat_covering": {"basis": "PBR_SEAT_COVERING: three recorded pixel-region means from NASM2022-02293. Photographic appearance only; roughness and texture relief remain estimated. See art/materials/seat_covering/MEASUREMENT.json", "confidence": "estimated"},
	"restraint_webbing": {"basis": "PBR_RESTRAINT_WEBBING: three recorded pixel-region means from NASM2022-02293. Photographic appearance only; roughness and texture relief remain estimated. See art/materials/restraint_webbing/MEASUREMENT.json", "confidence": "estimated"},
	"webbing": {"basis": "Grey Dacron-like restraint webbing on the ejection-seat harness in S65-29642 and the NASM Gemini XII leg-restraint object (A19680265011). Width, path and weave are estimated presentation, not a harness drawing", "confidence": "estimated"},
	"buckle": {"basis": "Small satin hardware at the lap-belt join in S65-29642 close-ups; finish is estimated, not a part number", "confidence": "estimated"},
	"hose": {"basis": "Grey-green oxygen supply hose draping the command-pilot couch in S65-29642 and the Gemini 8 seat/hose photograph at the Neil Armstrong museum. Diameter and drape are estimated presentation, not a plumbing drawing", "confidence": "estimated"},
	"cable": {"basis": "Darker comm / biomedical line running with the oxygen hose in the same seat-view photographs. Gauge and path are estimated", "confidence": "estimated"},
	"hatch": {"basis": "Hatch interior a lighter grey than the walls, with the window frame darker (S65-30548)", "confidence": "estimated"},
	"glass": {"basis": "Three panes per NASA TN D-3669. Provisional IOR 1.52 and single-pane transmission 0.92 from art/materials/window_glass/MEASUREMENT.json", "confidence": "estimated"},
	"instrument_glass": {"basis": "Thin cover glass over gauges and the FDAI. A cheap alpha plate, not the hull dielectric: instrument covers are millimetres across and must not pay refraction in VR", "confidence": "estimated"},
	"bezel": {"basis": "Satin dark-grey bezels on lamps and gauges (S65-29642 close-up)", "confidence": "estimated"},
	"lettering": {"basis": "White engraved lettering on black panels, warm under cabin lighting (SC4_PANEL_EVIDENCE.md)", "confidence": "estimated"},
	"beryllium_shingle": {"basis": "PBR_BERYLLIUM_SHINGLE (art/materials/beryllium_shingle/MEASUREMENT.json). The NASM A19670209000 object record gives the cylindrical section and skin as beryllium alloy. Owner decision 2026-09-28: the dark, oxidised finish the flown article shows, not bright metal. Base colour is the sRGB median (88 / 77 / 72) of the RCS section in NASM-GT4-OWNER-02, -04 and -07 under museum lighting; roughness 0.60 and metallic 0.40 are read from the highlights. Flat cross-rolled sheet, unbeaded, so no corrugation", "confidence": "estimated"},
	"rene41_conical": {"basis": "PBR_RENE41_CONICAL (art/materials/rene41_conical/MEASUREMENT.json). The same object record gives the conical section as Rene 41. Owner decision 2026-09-28: the dark grey-black, low-sheen oxidised finish with lighter weathering that the flown article shows, not bright metal. Base colour is the sRGB median (81 / 72 / 65) of the cone in NASM-GT4-OWNER-02, -04 and -07 under museum lighting; roughness 0.70 and metallic 0.30 are read from the highlights. Corrugated at a 38.10 mm bead pitch", "confidence": "estimated"},
	"heat_shield": {"basis": "The object record names a silicone elastomer heat shield. The flown S/C 4 shield is pale grey with dark radial char streaks (owner photo of the full disc, 2026-09-27, and NASM2022-02298); the base colour is the median of the disc in that photo (sRGB 0.52 / 0.56 / 0.60, museum lighting). No PBR target covers it yet, so this is an estimate from the photographs and not a delivered material", "confidence": "estimated"},
	"exterior_unsourced": {"basis": "The adapter has no material in the NASM A19670209000 object record. A supplied note put Rene 41 here, but borrowing the cone material would assert something no source says, so this is a deliberately neutral placeholder awaiting a source", "confidence": "estimated"},
}

## Roles whose look now comes from a delivered M5A material rather than from
## a colour read off a photograph. The directory is the runtime map set; the
## values behind it are in art/materials/<dir>/MEASUREMENT.json.
##
## Applying a map set REPLACES the estimate, it does not tint it: Godot
## multiplies albedo_color by albedo_texture, so the placeholder colour is set
## to white first. Leaving it would darken a measured albedo by the very
## estimate the measurement was meant to retire.
const DELIVERED := {
	"wall": "cabin_painted_metal",
	"bulkhead": "cabin_painted_metal",
	"panel_face": "panel_face",
	"beryllium_shingle": "beryllium_shingle",
	"rene41_conical": "rene41_conical",
	"seat_covering": "seat_covering",
	"restraint_webbing": "restraint_webbing",
}
const MAP_ROOT := "res://assets/textures/materials/"
const WINDOW_SHADER := "res://src/presentation/shaders/gemini_window_glass.gdshader"

static var _cache: Dictionary = {}


## True when the delivered maps for a role are present and loadable. They are
## Git LFS objects, so a checkout without them leaves pointer files: the
## material then keeps its estimated colour rather than failing to build.
static func delivered(role: String) -> bool:
	if not DELIVERED.has(role):
		return false
	var dir: String = MAP_ROOT + str(DELIVERED[role]) + "/"
	for map_name in ["base_color", "roughness", "normal"]:
		if not ResourceLoader.exists(dir + map_name + ".png"):
			return false
		if not load(dir + map_name + ".png") is Texture2D:
			return false
	return true


static func _apply_delivered(m: StandardMaterial3D, role: String) -> bool:
	if not delivered(role):
		return false
	var dir: String = MAP_ROOT + str(DELIVERED[role]) + "/"
	var albedo := load(dir + "base_color.png") as Texture2D
	var rough := load(dir + "roughness.png") as Texture2D
	var normal := load(dir + "normal.png") as Texture2D
	if albedo == null or rough == null or normal == null:
		return false
	m.albedo_color = Color.WHITE          # see DELIVERED: texture, not tint
	m.albedo_texture = albedo
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 1.0                     # scalar multiplies the map
	m.roughness_texture = rough
	m.normal_enabled = true
	m.normal_texture = normal
	# Differentiate fine finishes without altering the photo-sampled albedo.
	# Relief amplitudes and cloth tile proportions remain visual estimates.
	match role:
		"panel_face":
			m.normal_scale = 0.25
		"wall", "bulkhead":
			m.normal_scale = 0.55
		"restraint_webbing":
			m.normal_scale = 1.2
	if role in ["seat_covering", "restraint_webbing"]:
		# The existing profile/ribbon meshes have no authored UVs. Seat-local
		# triplanar projection gives them real variation without changing fit.
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(12, 6, 12) if role == "restraint_webbing" else Vector3(4, 4, 4)
	return true


static func get_material(role: String) -> Material:
	if _cache.has(role):
		return _cache[role]
	var m := _make(role)
	_cache[role] = m
	return m


static func roles() -> Array:
	return PROVENANCE.keys()


static func _std(albedo: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = roughness
	m.metallic = metallic
	return m


static func _make(role: String) -> Material:
	var m := _built(role)
	if m is StandardMaterial3D and DELIVERED.has(role):
		_apply_delivered(m, role)
	return m


static func _built(role: String) -> Material:
	match role:
		"wall":
			return _std(Color(0.40, 0.44, 0.40), 0.9)
		"bulkhead":
			var m := _std(Color(0.32, 0.35, 0.32), 0.92)
			m.cull_mode = BaseMaterial3D.CULL_FRONT   # seen from inside
			return m
		"panel_face":
			return _std(Color(0.075, 0.075, 0.08), 0.55, 0.15)
		"panel_unreachable":
			return _std(Color(0.16, 0.12, 0.12), 0.55, 0.15)
		"seat":
			return _std(Color(0.22, 0.22, 0.24), 0.95)
		"seat_covering":
			return _std(Color(0.51, 0.49, 0.43), 0.98)
		"restraint_webbing":
			return _std(Color(0.34, 0.35, 0.32), 1.0)
		"webbing":
			return _std(Color(0.40, 0.38, 0.33), 0.88)
		"buckle":
			return _std(Color(0.55, 0.54, 0.50), 0.38, 0.55)
		"hose":
			return _std(Color(0.34, 0.36, 0.30), 0.72)
		"cable":
			return _std(Color(0.12, 0.12, 0.13), 0.65)
		"hatch":
			return _std(Color(0.46, 0.48, 0.46), 0.8)
		"bezel":
			return _std(Color(0.18, 0.18, 0.2), 0.45, 0.4)
		"instrument_glass":
			return _instrument_glass()
		"beryllium_shingle":
			# Dark oxidised flown finish [estimated], sRGB median 88 / 77 / 72
			# of NASM-GT4-OWNER-02/-04/-07 (was declared bright metal, 0.468
			# linear, metallic 1.0). Fallback only; the delivered maps carry it.
			return _std(Color8(88, 77, 72), 0.60, 0.40)
		"rene41_conical":
			# Dark grey-black oxidised Rene 41 [estimated], sRGB median
			# 81 / 72 / 65 of the same photos (was 0.597 linear, metallic 1.0).
			return _std(Color8(81, 72, 65), 0.70, 0.30)
		"heat_shield":
			# Pale grey ablator with char streaks: matte, non-metallic. Median of
			# the flown shield in the owner's full-disc photo (was a dark 0.16
			# guess that neither photograph supports).
			return _std(Color(0.52, 0.56, 0.60), 0.85)
		"exterior_unsourced":
			# Neutral on purpose. Not a guess at the adapter's real finish.
			return _std(Color(0.35, 0.35, 0.36), 0.6, 0.2)
		"glass":
			return _window_material()
	return _std(Color(1, 0, 1), 1.0)   # unknown role: magenta, obvious in a capture


static func _instrument_glass() -> StandardMaterial3D:
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.17, 0.20, 0.22, 0.06)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.05
	g.metallic = 0.0
	g.metallic_specular = 0.7
	g.cull_mode = BaseMaterial3D.CULL_BACK
	return g


static func _window_material() -> Material:
	var sh := load(WINDOW_SHADER) as Shader
	if sh == null:
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(0.55, 0.72, 0.80, 0.18)
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.roughness = 0.05
		g.metallic = 0.0
		g.metallic_specular = 0.8
		g.rim_enabled = true
		g.rim = 0.7
		g.rim_tint = 0.2
		g.cull_mode = BaseMaterial3D.CULL_BACK
		return g
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("ior", 1.52)
	sm.set_shader_parameter("surface_roughness", 0.01)
	sm.set_shader_parameter("transmission", 0.92)
	sm.set_shader_parameter("plasma_amount", 0.0)
	return sm


## Lettering colour for panel labels.
static func lettering_colour() -> Color:
	return Color(0.96, 0.94, 0.88)
