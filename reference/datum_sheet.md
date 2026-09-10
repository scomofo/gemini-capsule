# Datum sheet

Master dimensions for the Gemini spacecraft. All modelling and scene
placement derives from these values. Units: metres internally; inches shown
as given in the source. Station numbers (Sta.) are inches along the
spacecraft X axis as used in the McDonnell drawings.

Confidence: `[measured]` from a museum object, `[drawing]` from a
dimensioned drawing, `[derived]` computed from other rows, `[estimated]`
placeholder to be replaced.

## Overall

| Item | Value | Source | Confidence |
|---|---|---|---|
| Re-entry module length (nose to heat shield) | 3.35 m (132 in) | GSFC-NEWS | [drawing] |
| Heat shield diameter | 2.286 m (90 in) | FAM | [drawing] |
| Spacecraft overall length with adapter | 5.79 m (228 in) | GSFC-NEWS | [drawing] |
| Adapter max diameter | 3.05 m (120 in) | GSFC-NEWS | [drawing] |
| Cabin pressure vessel, max internal width | TBD | SEDR-DWG | [estimated] |
| Body origin (simulator) = legacy Gemini structural origin, 13.44 in aft of the LV/spacecraft mating plane; axes legacy +Z → body +X (nose), +X → +Y (starboard), +Y → −Z (crew-down) | `GeminiFrame` | NESC-IB-22-05 App. B | [drawing] |

## Crew station

| Item | Value | Source | Confidence |
|---|---|---|---|
| Design eye point, command pilot, relative to seat reference | TBD | SEDR-DWG; Report 8635 fulltext still required | [estimated] |
| Seat back angle | TBD | SEAT; Report 8635 fulltext still required | [estimated] |
| Seat installation cant, whole seat: spine axis 12° outboard, 8° forward (toward the nose) | 12° / 8° | SEDR300-VOL1 §III Cabin Interior Arrangement, Crew Seating, p. 3-3 | [drawing] |
| Distance eye point to centre panel plane | TBD | SEDR-DWG; Report 8635 fulltext still required | [estimated] |
| Centre panel tilt from vertical | TBD | FAM-PANEL Fig. 3-5 sheet 3/5 (S/C 4), p. 3-23 for panel identity/layout; dimensioned installation source still required | [estimated] |
| Left/right panel tilt and toe-in | TBD | FAM-PANEL Fig. 3-5 sheets 3-4/5 (S/C 4), pp. 3-23–3-24 for panel identity/layout; dimensioned installation source still required | [estimated] |
| Hatch window, clear opening | TBD | SEDR-DWG; Report 8635 fulltext if dimensioned | [estimated] |

The SC-4-specific panel artwork is now pinned to SEDR 300 Volume I Figure 3-5:
PDF page 65 / printed p. 3-23 is sheet 3 of 5 for S/C 4, and PDF page 66 /
printed p. 3-24 is sheet 4 of 5 for S/C 4. Those sheets establish panel
configuration, identity and control topology, not metric installation geometry;
therefore no crew-station confidence tag is upgraded by this source pass. The
source fingerprint, staged figure-page paths, Report 8635 search state, and
row-by-row support boundary are recorded in
`reference/incoming/sc4/crew_station_panel_sources.json`.

Placeholder used in code until filled: `design_eye_height = 1.05 m` above
the cabin floor anchor (`scenes/player/*.gd`).

The seat cant is applied by `CabinDatum.seat_installation_basis()` about
the seat reference point, which is still the estimated design eye point.
The manual gives the two angles but not their pivot, so the cant row is
sourced while the seat position stays `[estimated]`. The axis reading
(outboard = about the longitudinal axis, forward = about the lateral axis,
head end moving) is the project's interpretation of the manual's wording
and is recorded in `reference/gemini_cabin_geometry_sources.json`.

## Mass properties (Gemini IV)

The values below come from the Gemini IV Mission Report, MSC-G-R-65-3,
§3.3 (spacecraft weight and balance) unless otherwise noted. SI values are
conversions of the report's imperial values. The report coordinate frame is
mapped into the simulator body frame by `GeminiFrame` (body origin row
above; `tests/unit/test_gemini_frame.gd`), and
`assets/data/spacecraft/mass_properties.json` carries the report rows as
reference conditions in their original units.

| Item | Value | Source | Confidence |
|---|---|---|---|
| Launch gross spacecraft mass | 3,573.88 kg (7,879.05 lb) | MR §3.3 | [derived] |
| Retrograde-condition mass | 2,464.11 kg (5,432.44 lb) | MR §3.3 | [derived] |
| Re-entry mass at 0.05 g | 2,143.55 kg (4,725.71 lb) | MR §3.3 | [derived] |
| Main-parachute-deployment mass | 2,002.75 kg (4,415.30 lb) | MR §3.3 | [derived] |
| Actual vertical CG offset during re-entry | 39.624 mm (1.56 in) | MR §5.1 | [derived] |
| Intended preflight CG offset | 37.084 mm (1.46 in) | MR §5.1 | [derived] |
| Trim angle of attack during maximum heating | ~10° | MR §5.1 | [measured] |

Reported spacecraft CG coordinates from MR §3.3 (legacy axes, inches, with the weight-and-balance lateral X read port-positive per GEMINI_COORDINATE_MAPPING.md; used
at runtime through `GeminiFrame`):

| Condition | X (in) | Y (in) | Z (in) |
|---|---:|---:|---:|
| Launch, gross | -1.29 | -1.43 | 105.32 |
| Retrograde | +0.05 | -1.65 | 129.49 |
| Re-entry (0.05 g) | +0.02 | -1.58 | 135.21 |
| Main parachute deployment | +0.02 | -1.74 | 129.94 |

**Gemini IV historical re-entry note:** the mission report describes a
zero-lift re-entry trajectory with manual guidance because the onboard
computer could not be used for re-entry. The simulator may model nominal
Gemini lifting guidance as a spacecraft capability, but the Gemini IV
historical mission/procedure path should reproduce the flown manual/
zero-lift strategy rather than silently substituting the nominal automatic
profile.

## Orbit (Gemini IV, insertion)

| Item | Value | Source | Confidence |
|---|---|---|---|
| Perigee / apogee | 162 × 282 km | MR | [drawing] |
| Inclination | 32.53° | MR | [drawing] |
| Liftoff | 1965-06-03 15:15:59 UTC | MR | [drawing] |

## Cabin blockout v0 (all `[estimated]`)

The values in `src/cabin/cabin_datum.gd` are placeholders chosen to be
consistent with the overall dimensions above and with cabin photographs.
They exist so the reach test and the interaction work can proceed; each row
must be replaced from SEDR-DWG / FAM-PANEL and its tag updated.

| Item | v0 value | Basis |
|---|---|---|
| Pressure vessel inner radius, aft / forward | 1.00 m / 0.65 m | Heat-shield OML 1.143 m less structure and insulation; forward bulkhead diameter from cutaway proportions |
| Vessel length modelled | 1.70 m (aft_z +0.70 to forward_z −1.00 from the eye station) | Cabin section proportion of the 3.35 m re-entry module |
| Seat spacing | 0.84 m | Shoulder-to-shoulder seating in photographs |
| Design eye point (cmd pilot) | (−0.42, +0.20, 0) in the cabin frame | Seat spacing; head above the spacecraft axis |
| Reach radius from shoulder | 0.85 m | 5th–95th percentile 1960s male reach with lean, suited |
| Hatch | 0.70 × 1.20 m, tilted 20° | Photographs of the open hatch relative to the seated crew |
| Window | 0.28 × 0.22 m | Photographs; the real window was a trapezoid |
| Panel planes | see `panels` in the datum | Panel diagram proportions in FAM-PANEL; distance set so all command-pilot panels satisfy the reach test |

## Cabin datum traceability

Every exported field of `CabinDatum` (`src/cabin/cabin_datum.gd`) must
appear here with its confidence tag; `tests/unit/test_cabin_datum_traceability.gd`
fails when a field is added to the datum without a row. The M1C accept
criterion "every M1 geometry value used by the scene is traceable to
`datum_sheet.md`" is this table.

| Field | Row above | Confidence |
|---|---|---|
| `aft_radius` | Pressure vessel inner radius, aft | [estimated] |
| `forward_radius` | Pressure vessel inner radius, forward | [estimated] |
| `aft_z` | Vessel length modelled | [estimated] |
| `forward_z` | Vessel length modelled | [estimated] |
| `seat_spacing` | Seat spacing | [estimated] |
| `eye_point_cmd` | Design eye point (cmd pilot) | [estimated] |
| `shoulder_offset` | Reach radius from shoulder | [estimated] |
| `reach` | Reach radius from shoulder | [estimated] |
| `seat_back_angle_deg` | Seat back angle | [estimated] |
| `seat_outboard_cant_deg` | Seat installation cant | [drawing] |
| `seat_forward_cant_deg` | Seat installation cant | [drawing] |
| `seat_pan` | Seat spacing (pan width from seat pitch) | [estimated] |
| `seat_pan_centre` | Design eye point (cmd pilot) | [estimated] |
| `seat_back` | Seat back angle | [estimated] |
| `seat_back_centre` | Seat back angle | [estimated] |
| `hatch_size` | Hatch | [estimated] |
| `hatch_centre_cmd` | Hatch | [estimated] |
| `hatch_tilt_deg` | Hatch | [estimated] |
| `hatch_open_deg` | Hatch (0 = closed; state, not a dimension) | [derived] |
| `window_size` | Window | [estimated] |
| `window_offset_along` | Window | [estimated] |
| `panels` | Panel planes | [estimated] |
