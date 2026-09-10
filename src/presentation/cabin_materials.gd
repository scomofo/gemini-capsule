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
	"wall": {"basis": "Grey-green interior finish read from S65-30548/30549 in-flight photographs and the S65-29642 prelaunch view; museum restorations are lighter", "confidence": "estimated"},
	"bulkhead": {"basis": "Same finish as the wall, darker in the aft shadow", "confidence": "estimated"},
	"panel_face": {"basis": "Near-black matte instrument panels in every SC-4 cabin photograph (S65-29642, fisheye S65-29650)", "confidence": "estimated"},
	"panel_unreachable": {"basis": "QA tint for pilot-side plates (M1_ACCEPTANCE.md); never ships", "confidence": "qa_only"},
	"seat": {"basis": "Dark grey seat structure and pan in S65-29642; cushions and harness are soft goods not yet modelled", "confidence": "estimated"},
	"hatch": {"basis": "Hatch interior a lighter grey than the walls, with the window frame darker (S65-30548)", "confidence": "estimated"},
	"glass": {"basis": "Multi-pane window read as faintly blue-green with strong edge reflection in EVA photographs (S65-30431 series); no refraction (ART_PIPELINE §7)", "confidence": "estimated"},
	"bezel": {"basis": "Satin dark-grey bezels on lamps and gauges (S65-29642 close-up)", "confidence": "estimated"},
	"lettering": {"basis": "White engraved lettering on black panels, warm under cabin lighting (SC4_PANEL_EVIDENCE.md)", "confidence": "estimated"},
}

static var _cache: Dictionary = {}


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
		"hatch":
			return _std(Color(0.46, 0.48, 0.46), 0.8)
		"bezel":
			return _std(Color(0.18, 0.18, 0.2), 0.45, 0.4)
		"glass":
			var g := StandardMaterial3D.new()
			g.albedo_color = Color(0.55, 0.72, 0.80, 0.18)
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.roughness = 0.05
			g.metallic = 0.0
			g.specular = 0.8
			g.rim_enabled = true      # cheap fresnel: brighter edges, clear centre
			g.rim = 0.7
			g.rim_tint = 0.2
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
			return g
	return _std(Color(1, 0, 1), 1.0)   # unknown role: magenta, obvious in a capture


## Lettering colour for panel labels.
static func lettering_colour() -> Color:
	return Color(0.96, 0.94, 0.88)
