## GEMINI_COORDINATE_MAPPING.md implementation gate: legacy Gemini axes to the
## simulator body frame, and one mission-report row through the conversion.
extends GutTest


func test_basis_mapping() -> void:
	# legacy +Z (forward) -> body +X; legacy +X (starboard) -> body +Y;
	# legacy +Y (zenith, crew heads) -> body -Z (crew-down is +Z).
	var inch := Units.INCH_IN_M
	assert_eq(GeminiFrame.legacy_in_to_body_m(Vector3(0, 0, 1)), Vector3(inch, 0, 0))
	assert_eq(GeminiFrame.legacy_in_to_body_m(Vector3(1, 0, 0)), Vector3(0, inch, 0))
	assert_eq(GeminiFrame.legacy_in_to_body_m(Vector3(0, 1, 0)), Vector3(0, 0, -inch))


func test_round_trip() -> void:
	var l := Vector3(-1.29, -1.43, 105.32)
	var back := GeminiFrame.body_m_to_legacy_in(GeminiFrame.legacy_in_to_body_m(l))
	assert_almost_eq(back.x, l.x, 1e-9)
	assert_almost_eq(back.y, l.y, 1e-9)
	assert_almost_eq(back.z, l.z, 1e-9)


func test_gemini_iv_reentry_row() -> void:
	# MR §3.3 re-entry (0.05 g): X +0.02, Y -1.58, Z 135.21 in.
	var b := GeminiFrame.legacy_in_to_body_m(Vector3(0.02, -1.58, 135.21))
	assert_almost_eq(b.x, 3.434334, 1e-6)
	assert_almost_eq(b.y, 0.000508, 1e-6)
	assert_almost_eq(b.z, 0.040132, 1e-6)
	assert_gt(b.z, 0.0, "re-entry CG offset is toward the crew's feet")


func test_mass_properties_reference_conditions() -> void:
	var m := MassProperties.load_default()
	for name in ["launch", "retro", "reentry"]:
		var c: Dictionary = m.data["configurations"][name]
		var ref: Dictionary = c["reference"]
		var got := m.compute(name, ref["propellant_kg"])
		assert_almost_eq(got["mass"], Units.lbm_to_kg(float(ref["mass_lb"])), 1e-6, name)
		var cg_ref := GeminiFrame.legacy_in_to_body_m(Vector3(ref["cg_legacy_in"][0], ref["cg_legacy_in"][1], ref["cg_legacy_in"][2]))
		assert_almost_eq((got["cg"] - cg_ref).length(), 0.0, 1e-6, name + " CG at the reference condition")
	# The mating plane lies aft of every CG and the nose forward of it.
	var mating := GeminiFrame.station_in_to_body_x_m(GeminiFrame.MATING_PLANE_LEGACY_Z_IN)
	assert_lt(mating, m.compute("launch", {})["cg"].x)


func test_report_rows_kept_verbatim_with_lateral_sign_reversed() -> void:
	# MR §3.3 weight-and-balance X is positive to port (mass_properties.json
	# _lateral_note: MR §5.1.4 negative roll = TCAs 4+8 = NESC left-roll pair,
	# and Table 5.1-VIII needs the launch CG starboard). The verbatim row is
	# kept; the NESC-legacy row reverses only X.
	var m := MassProperties.load_default()
	assert_eq(m.data["_provenance"]["report_lateral_axis"], "port_positive")
	for name in ["launch", "orbit", "retro", "reentry"]:
		var ref: Dictionary = m.data["configurations"][name]["reference"]
		var rep: Array = ref["cg_report_in"]
		var leg: Array = ref["cg_legacy_in"]
		assert_almost_eq(float(leg[0]), -float(rep[0]), 1e-9, name + " lateral sign reversed")
		assert_almost_eq(float(leg[1]), float(rep[1]), 1e-9, name + " vertical unchanged")
		assert_almost_eq(float(leg[2]), float(rep[2]), 1e-9, name + " station unchanged")
	var launch := m.compute("launch", m.data["configurations"]["launch"]["reference"]["propellant_kg"])
	assert_gt(launch["cg"].y, 0.0, "launch CG lies starboard (+Y)")
