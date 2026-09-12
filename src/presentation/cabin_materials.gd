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
	"seat": {"basis": "Dark grey seat structure and pan in S65-29642; the covering is the separate seat_cushion role", "confidence": "estimated"},
	"seat_cushion": {"basis": "Dark olive-grey fabric covering on the seat pan and back in S65-29642 / S65-30548. Thickness and seam layout are estimated presentation, not a soft-goods drawing", "confidence": "estimated"},
	"webbing": {"basis": "Grey Dacron-like restraint webbing on the ejection-seat harness in S65-29642 and the NASM Gemini XII leg-restraint object (A19680265011). Width, path and weave are estimated presentation, not a harness drawing", "confidence": "estimated"},
	"buckle": {"basis": "Small satin hardware at the lap-belt join in S65-29642 close-ups; finish is estimated, not a part number", "confidence": "estimated"},
	"hose": {"basis": "Grey-green oxygen supply hose draping the command-pilot couch in S65-29642 and the Gemini 8 seat/hose photograph at the Neil Armstrong museum. Diameter and drape are estimated presentation, not a plumbing drawing", "confidence": "estimated"},
	"cable": {"basis": "Darker comm / biomedical line running with the oxygen hose in the same seat-view photographs. Gauge and path are estimated", "confidence": "estimated"},
	"hatch": {"basis": "Hatch interior a lighter grey than the walls, with the window frame darker (S65-30548)", "confidence": "estimated"},
	"glass": {"basis": "Declared dielectric window (IOR 1.52, transmission 0.92) in art/materials/window_glass/MEASUREMENT.json; runtime is src/presentation/shaders/gemini_window_glass.gdshader rather than a three-map PBR set", "confidence": "measured"},
	"instrument_glass": {"basis": "Thin cover glass over gauges and the FDAI. A cheap alpha plate, not the hull dielectric: instrument covers are millimetres across and must not pay refraction in VR", "confidence": "estimated"},
	"bezel": {"basis": "Satin dark-grey bezels on lamps and gauges (S65-29642 close-up)", "confidence": "estimated"},
	"lettering": {"basis": "White engraved lettering on black panels, warm under cabin lighting (SC4_PANEL_EVIDENCE.md)", "confidence": "estimated"},
	"beryllium_shingle": {"basis": "PBR_BERYLLIUM_SHINGLE, declared from material identity (art/materials/beryllium_shingle/MEASUREMENT.json). The NASM A19670209000 object record gives the cylindrical section and skin as beryllium alloy. Flat cross-rolled sheet, unbeaded, so no corrugation", "confidence": "measured"},
	"rene41_conical": {"basis": "PBR_RENE41_CONICAL, declared from material identity (art/materials/rene41_conical/MEASUREMENT.json). The same object record gives the conical section as Rene 41. Corrugated at a 38.10 mm bead pitch", "confidence": "measured"},
	"heat_shield": {"basis": "The object record names a silicone elastomer heat shield, charred and streaked in NASM2022-02298. No PBR target covers it yet, so this is an estimate from that photograph and not a delivered material", "confidence": "estimated"},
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
	m.roughness = 1.0                     # scalar multiplies the map
	m.roughness_texture = rough
	m.normal_enabled = true
	m.normal_texture = normal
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
		"seat_cushion":
			return _std(Color(0.28, 0.26, 0.22), 0.97)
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
			# Fallback only; the delivered maps carry the declared 0.468 albedo.
			return _std(Color(0.468, 0.468, 0.468), 0.30, 1.0)
		"rene41_conical":
			return _std(Color(0.597, 0.597, 0.597), 0.45, 1.0)
		"heat_shield":
			# Charred ablator: dark, matte, non-metallic.
			return _std(Color(0.16, 0.16, 0.17), 0.85)
		"exterior_unsourced":
			# Neutral on purpose. Not a guess at the adapter's real finish.
			return _std(Color(0.35, 0.35, 0.36), 0.6, 0.2)
		"glass":
			return _window_material()
	return _std(Color(1, 0, 1), 1.0)   # unknown role: magenta, obvious in a capture


static func _instrument_glass() -> StandardMaterial3D:
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.78, 0.84, 0.88, 0.10)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.05
	g.metallic = 0.0
	g.specular = 0.7
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	return g


static func _window_material() -> Material:
	var sh := load(WINDOW_SHADER) as Shader
	if sh == null:
		var g := StandardMaterial3D.new()
		g.albedo_color = Color(0.55, 0.72, 0.80, 0.18)
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.roughness = 0.05
		g.metallic = 0.0
		g.specular = 0.8
		g.rim_enabled = true
		g.rim = 0.7
		g.rim_tint = 0.2
		g.cull_mode = BaseMaterial3D.CULL_DISABLED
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
