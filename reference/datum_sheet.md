# Datum sheet

Master dimensions for the Gemini spacecraft. All modelling and scene
placement derives from these values. Units: metres internally; inches shown
as given in the source. Station numbers (Sta.) are inches along the
spacecraft X axis as used in the McDonnell drawings.

Confidence: `[measured]` from a museum object, `[drawing]` from a
dimensioned drawing, `[derived]` computed from other rows, `[owner]`
working datum from a recorded owner decision, `[estimated]` placeholder
to be replaced.

## Overall

| Item | Value | Source | Confidence |
|---|---|---|---|
| Re-entry module length (nose to heat shield) | 3.35 m (132 in) | GSFC-NEWS | [drawing] |
| Heat shield diameter | 2.286 m (90 in) | FAM; corroborated 52-00103 Rev B sheet 1 (90.00 DIA at Z103.44) | [drawing] |
| Spacecraft overall length with adapter | 5.79 m (228 in) | GSFC-NEWS | [drawing] |
| Adapter max diameter | 3.05 m (120 in) | GSFC-NEWS; corroborated 52-00103 Rev B sheet 1 (120.00 DIA) | [drawing] |
| Cabin pressure vessel, working aft-envelope diameter | 2.228 m = 2 × `CabinDatum.aft_radius`; model envelope, not free cabin clear width (was 2.00 m before the 2026-09-24 OML fit) | SEDR 300 Fig. 2-4 OML less the 1 cm estimated inset (see "SEDR 300 Fig. 2-4 stations") | [derived] from [drawing] + [estimated] |
| Body origin (simulator) = legacy Gemini structural origin, 13.44 in aft of the LV/spacecraft mating plane; axes legacy +Z → body +X (nose), +X → +Y (starboard), +Y → −Z (crew-down) | `GeminiFrame` | NESC-IB-22-05 App. B; convention corroborated by 52-00103 Rev B, which prints Z13.44 at the booster-separation end of the adapter | [drawing] |
| Re-entry module overall, museum object (post-flight configuration, R&R section absent) | 228.6 × 251.5 cm (90 × 99 in), 1369.9 kg (3020 lb) | NASM A19670209000 object record | [measured] |
| RCS (cylindrical) section, museum object, approx. | 64.8 × 100.3 cm (25½ × 39½ in) | NASM A19670209000 object record | [measured] |
| Material identity, museum object | structure: titanium; cylindrical section: beryllium alloy; conical section: Rene 41; heat shield: silicone elastomer; skin: beryllium, nickel alloy | NASM A19670209000 object record | [measured] |

The NASM width (228.6 cm = 90.00 in) independently matches the 52-00103
Rev B heat-shield base diameter; the 251.5 cm height is the displayed
post-flight module (the R&R section was jettisoned before recovery), so it
is not comparable to the in-flight 135.53 in envelope. The materials list
supersedes the "bare aluminium" assumption previously attached to the M5A
PBR set of that name. That set was rescoped 2026-09-10 into
`PBR_BERYLLIUM_SHINGLE` (cylindrical section and skin) and
`PBR_RENE41_CONICAL` (conical section), matching the two distinct exterior
materials the record names; the spacecraft has no bare-aluminium exterior.
See `assets/data/art/m5a_asset_manifest.json`.

### 52-00103 Rev B transcription (gross envelope)

Transcribed 2026-09-10 from the ingested scan
(`reference/incoming/sc4/cabin/52-00103_rev_b.pdf`, sha256
`c4a64318…f760`; row-level transcription:
`reference/incoming/sc4/cabin_geometry_transcription_template.csv`).
The sheet is an external arrangement: every value below is on the outer
mould line; it carries no interior/crew-station dimensions. Units are
inches in the legacy McDonnell Z-station convention (stations decrease
from nose to tail; Y0.00 is the spacecraft centreline), consistent with
the body-origin row above. Confidence `[drawing]` = printed on the
sheet; `[derived]` = station arithmetic.

| Item | Value | Confidence |
|---|---|---|
| Nose tip station | Z238.97 | [drawing] |
| Rendezvous radar ground plane station (flag E) | Z238.780 | [drawing] |
| R&R section stations (upper-view ladder) | Z233.97 / Z201.47 / Z173.97 | [drawing] |
| R&R / recovery section separation line station | Z191.97 | [drawing] |
| Heat shield base station (also retro-section aft end) | Z103.44 | [drawing] |
| Heat shield detail stations | Z102.147 / Z101.975 | [drawing] |
| Adapter aft station (line of booster separation) | Z13.44 | [drawing] |
| Segment lengths, Z233.97→Z201.47→Z173.97→Z103.44 | 32.50 / 27.50 / 70.53 in | [drawing] |
| Launch adapter length, Z103.44→Z13.44 | 90.00 in | [drawing] |
| Abort stabilization and retro section length (fwd of Z103.44; fwd end derived Z68.44) | 35.00 in | [drawing] |
| Booster-separation detail at Z13.44 | 1.94 in | [drawing] |
| R&R section diameters | 38.66 / 30.685 DIA | [drawing] |
| Heat shield base diameter at Z103.44 (repeated 90.00 DIA REF) | 90.00 in | [drawing] |
| Adapter forward diameter at Z103.44 (repeated 88.30 DIA REF) | 88.30 in | [drawing] |
| Adapter max (aft) diameter | 120.00 in | [drawing] |
| Heat shield edge diameter at the detail stations | 89.898 in | [drawing] |
| R&R/recovery side-profile radius (144 R. REF) | 144.0 in | [drawing] |
| R&R conical taper half-angle | 7° | [drawing] |
| Heat shield cone half-angle | 2° | [drawing] |
| Heat shield base wider than adjoining adapter (90.00 − 88.30) | 1.70 in | [derived] |
| R&R section length (Z238.97 − Z191.97) | 47.00 in | [derived] |
| Re-entry module envelope, nose to heat shield base (Z238.97 − Z103.44) | 135.53 in | [derived] |
| Spacecraft overall length, nose to adapter aft (Z238.97 − Z13.44) | 225.53 in | [derived] |

The 1.70 in heat-shield/adapter step verifies on the drawing itself the
observation previously held only from the archive index
(`cabin_geometry_intake.json`, `known_index_observation`).

### 52-00005 (1962 baseline) station cross-checks

Transcribed 2026-09-10 from the six ingested zone photographs
(`reference/incoming/sc4/cabin/52-00005/IMG_4781–4791.jpeg`; hashes in
`cabin_geometry_intake.json`). The sheet shows paraglider, landing-gear
and unused docking provisions: it is an early baseline, **not** SC-4
as-flown authority, and none of the values below may promote runtime
geometry without effectivity reconciliation.

| Item | Value | Confidence |
|---|---|---|
| Crew-station axis datum markers | X0.00 / Y0.00 (left profile view looks outboard from the X-X plane) | [drawing] |
| Nose station | Z239.00 (cf. Rev B Z238.97; Δ 0.03 in) | [drawing] |
| Outer mould line station near heat shield base (“OUTER M.L. @ Z 104.50”) | Z104.50 (cf. Rev B Z103.44; Δ 1.06 in, definition/drift unresolved) | [drawing] |
| Abort & retrograde separation joint (shaped charge) station | Z66.74 (cf. Rev B retro fwd end derived Z68.44) | [drawing] |
| RCS fit printed label | “REACTION CONTROL SYSTEM ROCKET (16 25# EACH)” — early configuration, superseded (NESC App. B governs runtime RCS) | [drawing] |
| Re-entry module envelope, baseline (Z239.00 − Z104.50) | 134.50 in | [derived] |

No numeric seat, design-eye, hatch, window or panel dimensions are
legible in any photographed zone at the available reproduction. Working
crew-station rows are `[owner]` per the 2026-09-11 owner decisions; 8635
still supersedes them.

### SEDR 300 Fig. 2-4 stations (registration of the cabin frame)

**Source and measurement.** SEDR 300 Vol. I Fig. 2-4, "Stations Diagram"
(PDF page 23, p. 2-6), is a left-side profile with leader lines to the Z
stations. It is a diagram, not a scale drawing:
- the leaders scatter up to about 2 in about a straight line;
- Z103.44 and Z108.00 point at almost the same corner;
- the vertical scale is about 6 % smaller than the station scale.

Measured 2026-09-24 by `tools/measure_sedr_stations.py`:
- stations are fitted on the cabin-region leaders;
- radii are calibrated on the 90.00 in heat shield.

**Uncertainty:** about ±2 in (5 cm) along the axis and ±3 cm in radius.

**What the figure gives the crew station.** It locates no panel. It gives two
things:
- the window station;
- the conical outer mould line (OML), which bounds everything inside the
  spacecraft.

The pressure vessel wall sits inboard of the OML by structure, insulation
and, at the sides, the equipment bays. None of those offsets is sourced.

| Item | Value | Confidence |
|---|---|---|
| Cone aft end (dashed leader to the cone's aft corner) | Z108.00 | [drawing] |
| Aft / forward equipment-bay door joint and forward edge | Z132.50 / Z160.20 | [drawing] |
| Hatch window (leader into the window outline) | Z149.15 | [drawing] |
| Other stations on the figure (adapter, retro section, R&R) | Z13.44, Z16.37, Z66.74, Z70.00, Z94.40, Z103.44, Z173.97, Z191.97, Z201.47, Z233.97, Z239.28 | [drawing] |
| OML radius on the cabin cone | 1.107 m at Z110, less 0.00951 m per inch forward (half-angle 20.5°); 1.13 m at Z108.00, 0.49 m at Z173.97 | [derived] |
| Eye station (`CabinStations.EYE_STATION_IN`) | Z135.8 ±2 in: aft bulkhead (`aft_z`) at Z108.00 gives Z135.56; window reference at Z149.15 gives Z136.08 | [derived] from [owner]/[estimated] placements |

**Registration.** The two registrations are independent, because they use
different model rows. They agree to 0.5 in (1.3 cm). This is the first
check that ties the owner's working cabin frame to a drawn station. It holds
only as far as those two model rows do.

**Panels against the OML.** `tests/unit/test_cabin_station_grid.gd` gates
every panel face against the OML. All faces are inside it. The closest
corners are:
- the wings' outboard corners, 2.5–4 cm inside (the lower outboard corners
  were 1.5–3 cm inside before the 2026-09-27 wing correction; see
  "Instrument wing height" below);
- the side circuit-breaker panels' corners, 4.0–5.9 cm inside (3.4–4 cm
  after the 2026-09-27 move forward, before the wing correction; see
  "Side panel position" below);
- both of those are within the registration uncertainty, so these panels
  sit against the skin;
- the other panels have 7 cm or more.

The test is an outer bound, not a fit check. Real clearance to the pressure
vessel wall is smaller by the unsourced wall-to-skin offset.

**Vessel cone fitted to the OML (applied 2026-09-24, owner request).**
Before this pass the model's cone was too shallow:
- it ran 1.00 m to 0.65 m radius over 1.70 m, a half-angle of 11.6°;
- forward of about Z137 it lay outside the drawn OML, by 0.11 m at the
  instrument panels and 0.16 m at the forward end.

`CabinDatum` now follows the OML's 20.5° cone 1 cm inside it:
- from the cone's aft end to the cabin section's forward end;
- radius 1.114 m at `aft_z` and 0.489 m at `forward_z` −0.97.

The 1 cm inset is the one unsourced number. It is the smallest that keeps the
wings and side banks inside the vessel. The real wall-to-skin offset
(structure, insulation, the side equipment bays) is larger. A sourced offset
would move those panels inboard.

`test_cabin_station_grid` gates the fit.

### Recorded envelope conflicts (unresolved)

- Re-entry module length: GSFC-NEWS 132 in vs 135.53 in from 52-00103
  Rev B station arithmetic (1962 baseline arithmetic: 134.50 in). Both
  values are kept; resolution needs the drawn feature definitions (what
  the 132 in spans) or an SC-4-effective dimensioned source.
- Spacecraft overall length with adapter: GSFC-NEWS 228 in vs 225.53 in
  from 52-00103 Rev B station arithmetic (Z238.97 − Z13.44).

## Crew station

| Item | Value | Source | Confidence |
|---|---|---|---|
| Design eye point, command pilot | (−0.42, +0.20, 0) m; SRP := same point | OWNER_DECISION-20260911-crew-station-remainder | [owner] |
| Seat back angle | 12° (runtime `seat_back_angle_deg`: backrest rotation from the seat-local spine). Separately, TN D-4031 p. 18 "Body Slump Tests" and Fig. 32 give the backrest **34° back from the thrust/vehicle axis** (the tower's 20° is rig geometry); value high confidence, datum reading medium-high, not closed. The two angles differ: setting this field to 34 would be a category error. Representing 34° means re-pitching the whole seat (12°/8° cants retained). **Applied 2026-09-29 by owner decision** as `seat_back_from_thrust_deg` (34°) and a derived 52° recline of the seat body about the design eye (`CabinDatum.seat_recline_deg()`: 90 − 34 − 12 + 8); the pan and backrest keep their seat-local dimensions and offsets, the torso length was then set to the D1 eye-to-pan ≈ 0.78 m (pan centre y −0.77, back 0.95 m tall from the same top edge), because the shorter torso put the reclined pan in the sightline to the pedestal and side-console controls. At that depth the 12° cant swings the lower seat inboard into the centre console, so pan and back are 0.42 m wide (0.48 m before), an estimate that leaves about 2.6 cm of overlap; `test_seat_repitch` caps it at 3 cm. See the register D2/D3 | OWNER_DECISION-20260911-crew-station-remainder; TN D-4031 via `reference/incoming/sc4/cabin/REQUIRED_DIMENSIONS_REGISTER_v2.md` | [owner] |
| Seat installation cant, whole seat: spine axis 12° outboard, 8° forward (toward the nose) | 12° / 8° | SEDR300-VOL1 §III Cabin Interior Arrangement, Crew Seating, p. 3-3 | [drawing] |
| Distance eye point to centre panel plane | centre plate at z = −0.7176 m (28.25 in), tilt 16° | OWNER_DECISION-20260911-panel-planes | [owner] |
| Centre panel tilt from vertical | 16° | OWNER_DECISION-20260911-panel-planes | [owner] |
| Left/right panel tilt and toe-in | 16° / 0° on the instrument plates | OWNER_DECISION-20260911-panel-planes | [owner] |
| Hatch clear opening | 0.70 × 1.20 m, tilt 20°, centre (−0.42, 0.72, −0.05) | OWNER_DECISION-20260911-crew-station-remainder | [owner] |
| Window clear opening | 0.356 × 0.203 m (across × along the hatch) = the inner panes' 14 × 8 in major/minor axes; the 14 in axis runs inboard-outboard. Offset −0.30 m along hatch retained `[owner]`. Shape: "approximately elliptical"; the runtime outline (`CabinWindowOutline`) is a truncated ellipse (semi-major 0.6 of the length, straight blunt end, 0.02 m corner radius) fitted to the TN D-5471 schlieren photographs, `[estimated]` within the `[drawing]` extent. Which end is narrow (`window_narrow_end_inboard`, default inboard) is `[owner]`: no source shows it. Tilt: TN D-3669's "top tilted approximately 35° toward the astronaut" is the Ames report's "35° incidence angle at which an astronaut looks out the window", a viewing angle rather than a pane-in-hatch rotation, so the pane stays in the hatch plane. In the model the eye-to-window-centre ray meets the pane at about 18° incidence; that gap bears on the `[owner]` eye, hatch tilt and window offset and is left to the D1 work | NASA TN D-3669 (NTRS 19660028852), "Window description" and Fig. 1; orientation corroborated by NASA Ames (Oct 1968) edge-constraints report; `reference/incoming/sc4/cabin/hatch-window/`; register D7 | [drawing] |

The seat cant is applied by `CabinDatum.seat_installation_basis()` about
the owner design-eye / SRP. The manual gives the two angles but not their
pivot. The axis reading (outboard = about the longitudinal axis, forward =
about the lateral axis, head end moving) is the project's interpretation of
the manual's wording and is recorded in `reference/gemini_cabin_geometry_sources.json`.

`design_eye_height = 1.05 m` above the cabin floor anchor in `scenes/player/*.gd`
is a separate player-rig number and is not this datum field.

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

## Cabin blockout

Working numbers live in `src/cabin/cabin_datum.gd`. Vessel radii, vessel
length and shoulder offset stay `[estimated]`. Eye, seat, hatch and the
window offset remain `[owner]` per the 2026-09-11 decisions; the window
extent is `[drawing]` from NASA TN D-3669 (2026-09-24), its outline shape
`[estimated]` and its narrow-end side `[owner]`; reach is `[owner]` per
the 2026-09-12 decision documented below. The panel layout now
includes explicitly `[estimated]` photo fits from the 2026-09-15 pass below.

The [2026-09-22 estimated cockpit working-data decision](OWNER_DECISION-20260922-estimated-cockpit-data.md)
records the owner's authorization to complete missing working data with estimates,
lists every current datum field and panel, and preserves their existing confidence.
Its 2.00 m aft-envelope diameter is arithmetic from the estimated radius, not a
measurement of usable cabin width. Source-backed installation calibration remains
separate from this estimated asset-delivery basis.

| Item | value | Basis |
|---|---|---|
| Pressure vessel inner radius, aft / forward | 1.114 m / 0.489 m (was 1.00 / 0.65) | SEDR 300 Fig. 2-4 OML cone (20.5° half-angle) at Z108.24 / Z173.99, 1 cm inside it (`CabinStations.VESSEL_OML_INSET`, unsourced) |
| Vessel length modelled | 1.67 m (aft_z +0.70 at Z108.24 to forward_z −0.97 at Z173.99, the cabin section's forward end Z173.97; was −1.00) | SEDR 300 Fig. 2-4 stations, registered via `CabinStations.EYE_STATION_IN` |
| Seat spacing | 0.84 m | OWNER_DECISION-20260911-crew-station-remainder |
| Design eye point (cmd pilot) | (−0.42, +0.20, 0) in the cabin frame | OWNER_DECISION-20260911-crew-station-remainder |
| Reach radius from shoulder | 0.95 m | Owner decision 2026-09-12, raised from 0.85 m to accommodate the owner panel planes. No longer an independent anthropometric figure — see the note below. Derived fixed-shoulder bound 0.68–0.89 m (5th–95th percentile), so 0.95 m implies 0.06–0.27 m of shoulder travel: `docs/D8_REACH_DERIVATION.md` |
| Hatch | 0.70 × 1.20 m, tilted 20° | OWNER_DECISION-20260911-crew-station-remainder |
| Window | 0.356 × 0.203 m (14 × 8 in inner pane, across × along) | NASA TN D-3669 "Window description" (was 0.28 × 0.22 m [owner]) |
| Panel planes | see `panels` in the datum | 2026-09-15 provisional NASM/FAM layout correction; retained values originated in #85 |

Historical owner panel-plane working datum (2026-09-11), `[owner]`.
Retained here as the previous state, not the current runtime table:

| Plate | Centre (m) | inch decode | tilt | size (m) |
|---|---|---|---|---|
| LeftInstrumentPanel | (−0.3302, 0.0406, −0.6858) | −13.00, +1.60, −27.00 | 16° | 0.36 × 0.40 |
| LeftSwitchPanel | (−0.1905, −0.2286, −0.6350) | −7.50, −9.00, −25.00 | 16° | 0.18 × 0.34 |
| CentreInstrumentPanel | (0, 0.0254, −0.7176) | 0, +1.00, −28.25 | 16° | 0.36 × 0.46 |
| RightSwitchPanel | (0.1905, −0.2286, −0.6350) | +7.50, −9.00, −25.00 | 16° | 0.18 × 0.34 |
| RightInstrumentPanel | (0.3302, 0.0406, −0.6858) | +13.00, +1.60, −27.00 | 16° | 0.36 × 0.40 |
| OverheadPanel | (0, 0.4572, −0.3556) | 0, +18.00, −14.00 | 68.5° | 0.56 × 0.28 |
| Pedestal | (0, −0.3810, −0.3810) | 0, −15.00, −15.00 | −52° | 0.30 × 0.34 |

### Panorama layout correction, 2026-09-15

The owner asked to correct the interior layout against the repository panorama.
The previous forward plates overlapped by 29.8 mm and obscured the centre
sequence strip. NASM `NASM2022-02298.jpg` and the recorded panorama face show
a tall centre equipment bank with lower flanking instrument regions, joined
to the pedestal. SEDR 300 Fig. 3-5 sheet 3, p. 3-23, confirms those silhouettes
and their control groups; sheet 4, p. 3-24, places the switch/battery banks
at the sides. Neither source provides a new metric installation survey.

| Current working region | Centre (m) | Tilt / toe / roll | Extent (m) | Confidence |
|---|---|---|---|---|
| Left instrument wing | (−0.3626, 0.1820, −0.6436); was (−0.3725, 0.1696, −0.6472) at roll +15°, and before that (−0.3725, 0.035, −0.6858) | 16° / 0° / +11.4° (was +15°) | 0.60 × 0.60 envelope; sheet 3 drawn border | extent: sheet 3; height: sheet 3, Fig. 3-1, NASM panorama (2026-09-27, ±0.02 m); roll: Fig. 3-1, sheet 3 (2026-09-28); fore/aft [estimated] |
| Right instrument wing | (+0.3626, 0.1820, −0.6436); was (+0.3725, 0.1696, −0.6472) at roll −15°, and before that (+0.3725, 0.035, −0.6858) | 16° / 0° / −11.4° (was −15°) | 0.60 × 0.60 envelope; sheet 3 drawn border | extent: sheet 3; height: sheet 3, Fig. 3-1, NASM panorama (2026-09-27, ±0.02 m); roll: Fig. 3-1, sheet 3 (2026-09-28); fore/aft [estimated] |
| Centre panel | (0, 0.0254, −0.7176) retained | 16° / 0° / 0° retained | 0.295 × 0.473; x ±0.1475, local y +0.023 to +0.496 | width: register D5; height: sheet 3 aspect |
| Pedestal | (0, −0.0197, −0.6254) | −52° / 0° / 0° retained | 0.294 → 0.188 × 0.218 | extent: sheet 3; position [estimated] |
| Left / right switch/CB panel (one plate each, arming/battery row included) | (±0.63, 0.060, −0.4564); was (±0.63, 0.020, −0.495), and before that (±0.70, 0.100, 0.05) | 0° / ±69.5° / 0° (was ±90°) | 0.331 × 0.221 aft, tapering to 0.194 forward | extent: sheet 4 (2026-09-26 re-fit); position: Fig. 3-1 / 3-7 and S/C 4 photos relative to the modelled wings (2026-09-27), moved with the wing correction (2026-09-27), still [estimated] |
| Water-management panel | (0.70, −0.05, 0.43) | 0° / −90° / 0° | 0.116 × 0.116 | extent: sheet 4; position [estimated] |
| Overhead bank | (0, 0.5262, −0.2400) | 68.5° / 0° / 0° | 0.261 × 0.404, drawn border | extent: sheet 4; position [estimated] |

**Centre panel extent, 2026-09-24.** The centre panel is 0.295 m wide (the
register's two-method D5 value, ±0.025 m) and 0.473 m tall (±0.040 m): SEDR
300 Fig. 3-5 sheet 3 draws it as an orthographic front view whose outer border
is 904 × 1450 px at 300 dpi (`tools/measure_sedr_centre_panel.py`), and that
aspect ratio sets the height. The absolute sheet scale is not used; its
toggle-nut anchor spreads 0.22–0.30. The face was previously 0.36 × 0.726 m.
Its top stays under the hatch header; `CabinPanelStructure.centre_face()` maps
the earlier face layout and the centre controls onto the new extent, with
hardware kept at its real size. Sheet 3 draws the pedestal hanging from the
centre panel's lower edge, so the pedestal moved rigidly from
(0, −0.381, −0.381) to meet it, and both instrument wings moved 32.5 mm
inboard to meet the narrower panel. Positions and angles stay `[estimated]`:
the sheets do not encode them.

**Panel extents measured on sheets 3–4, 2026-09-24.** `tools/measure_sedr_panels.py`
records the corners it read and redraws them on the sheets (`--overlay`). The
scale is the centre panel's 0.295 m over 904 px (0.3263 mm/px). Toggle nuts
read about 45 px across flats on both sheets, so the two sheets share that
scale to about 3%, and 45 px × 0.3263 mm = 14.7 mm matches a 9/16 in
(14.29 mm) to MIL (15.1–15.4 mm) panel nut. Extents are ±~2.5 cm, like the
centre-panel width they are scaled from.

| Panel | Sheet extent (m) | Model before | Applied |
|---|---|---|---|
| Pedestal, upper (RADAR to the landing buttons) | 0.295 → 0.188 wide × 0.218 | 0.30 → 0.24 × 0.34 | yes: 0.294 → 0.188 × 0.218, controls mapped by `CabinPanelStructure.pedestal_face()`, top edge still meets the centre panel |
| Pedestal, lower (SUIT FLOW, REPRESS) | 0.185 → 0.126 × 0.110 | not modelled | yes: passive `PedestalLowerPanel` plate below it |
| Water management | 0.116 × 0.115 | 0.25 × 0.25 | yes: 0.116 × 0.116, detail scaled |
| Overhead switch/CB bank | 0.261 → 0.217 × 0.295, plus a ~0.10 pull-handle strip | 0.36 × 0.34 | yes: the whole sheet 4 drawing at the sheet scale, 0.261 × 0.404 including the handle strip, outline from the drawn border (`CabinOverheadEquipment.outline()`) |
| Command pilot wing | 0.374 wide at the bottom, 0.439 at the ABORT housing; 0.341 inboard, 0.204 outboard | ~0.38 / 0.52 wide; 0.50 inboard, ~0.30–0.36 outboard | yes: drawn border, drawn items at their sheet positions (below) |
| Second astronaut's wing | 0.367 wide at the bottom; 0.343 inboard, 0.183 outboard (drawn at ~11.4°) | mirror of the command wing | yes: its own drawn border and positions |
| Left switch/CB panel | re-read 2026-09-26: 0.332 along the rows × 0.222 aft, 0.192 forward (drawn rotated, not in perspective; the first reading, 0.364 / 0.324 × 0.201 / 0.235, missed the frame corners) | 0.48 × (0.16 + 0.30), two plates | yes (2026-09-26): one plate, 0.331 × 0.221 → 0.194 (`CabinPanelStructure.side_outline()`), arming row on it 37.6 mm below the CB rows |
| Right switch/CB panel | 0.331 × 0.220 aft, 0.195 forward | 0.48 × (0.16 + 0.30), two plates | yes (2026-09-26): the left outline mirrored, battery row on it 41.3 mm below the CB rows |

**Side switch/CB panels, 2026-09-26.** Each side panel's drawn frame was
re-read at 600 dpi and carried into the plate frame through the lever centres
(fit scale 0.3266 / 0.3275 mm per px against 0.3263; residual 0.1 mm). Sheet
4 draws the arming (left) and battery (right) row inside the same frame, and
S65-18695 shows MAIN and SQUIB BATTERIES on the same face as ATT IND and AC
POWER, so `LeftSwitchPanel` / `RightSwitchPanel` merged into the CB plates.
The plate keeps the old CB plate's controls where they were (the frame centre
sits at (2.6, −60.5) mm left and (0.9, −61.0) mm right in the old CB frame;
datum centre y 0.160 → 0.100 m, controls move ≤ 2.6 mm in the cabin). A
sidewall sill (`SideBankSillL/R`) 20 mm proud of the outline replaces the
0.49 × 0.52 m `SideBankBacking` box. See `docs/SC4_SOURCE_CHECKLIST.md`,
"Side panel plate re-fit".

**Side panel position, 2026-09-27.** The side switch/CB plates moved from
(±0.70, 0.100, 0.050) at toe ±90° to (±0.63, 0.020, −0.495) at toe ±69.5°,
about 0.55 m forward and 0.08 m down. Four sources, all read against the
modelled instrument wings, put the plate's forward end just aft of the wing's
outboard edge, level with it:

- SEDR 300 Fig. 3-1 (p. 3-2), upper view, looking forward. It draws each side
  panel directly outboard of its wing's outboard edge and at the same height.
  The view is close to an orthographic view along the axis. At the centre
  panel's 0.295 m width (1.372 mm per 300 dpi px) the side panel is drawn
  0.19–0.21 m tall, its true height. The upper and lower views share one
  outer circle, whose radius (0.83 m) is the OML at about Z139. The panels
  therefore lie forward of that cut. The panel's face is drawn with a
  0.15–0.2 m projected width, so it is not parallel to the axis.
- SEDR 300 Fig. 3-7 sheet 1 (S/C 7, p. 3-28). The left panel sits on the
  sidewall immediately aft of the command pilot's panel, with a vent strip
  between them. The utility receptacle is at its aft end, as the text says,
  and the left fairing pouch is below it.
- NASM photo of S/C 4 through the left hatch (`nasm_owner/9.jpg`). The right
  panel's forward end adjoins the right wing's outboard gauges, above a
  stowage pouch. A 0.5 m gap would appear as more than one plate length.
- NASM fisheye (SI2006-6407). The right panel is beside the suited pilot's
  knee, just aft of and below the right instrument panel.

The forward end is at z −0.65 (wing outboard edge at about −0.70, minus a
0.02–0.07 m gap), ±0.05 m. The centre height is 0.02 ±0.05 m: Fig. 3-1 read
against the centre panel's lower and upper edges gives +0.06 / +0.03, and
against the wing's outboard vertex −0.04. At that station the OML is 0.62–0.70 m
in radius, so the plate cannot stay at |x| 0.70. It lies along the 20.5° cone
instead: its normal is the wall's inward normal (toe ±69.5°), and its face
corners are 3.4–4.0 cm inside the OML. Positions are relative to the wings,
which are themselves `[estimated]`. Fig. 3-1 does not agree with the
modelled wing roll, so the height carries that spread. See
`docs/SC4_SOURCE_CHECKLIST.md`, "Side panel position".

That height spread was the wing error below. After the wing correction the
plates moved to (±0.63, 0.060, −0.4564).

**Instrument wing height, 2026-09-27.** Both wings moved up 0.140 m along
their own face, from (∓0.3725, 0.0350, −0.6858) to (∓0.3725, 0.1696,
−0.6472), ±0.02 m. Tilt 16°, roll ±15° and the outline are unchanged.

- **The error.** The wing outline is anchored at its inboard-bottom corner
  (wing-local ±0.164, −0.20). That corner met the bottom of the old
  0.726 m centre face. The 2026-09-24 centre-panel pass cut the face to
  0.473 m under the hatch header, which raised its bottom edge. The wings
  moved inboard but not up, which left the corner 0.156 m (along the face)
  below the centre panel's bottom edge.
- **SEDR 300 Fig. 3-5 sheet 3 (p. 3-23).** The model's own wing frames,
  mapped back to the page, put both anchors at page y 1950. The centre
  panel's bottom edge is at y 1932 and the corner, read directly, at
  y ≈ 1970. So the corner is 6–12 mm below the edge. The model already takes
  the wing outlines, the drawn control positions and the page rotation (roll)
  from this sheet.
- **SEDR 300 Fig. 3-1 (p. 3-2).** Read at 1.372 mm/px against the centre
  panel, the inboard-bottom corners are 0.025 m below its bottom edge and the
  outboard-bottom corners 0.093–0.10 m below. The model had 0.158 and 0.250.
  The figure's widths agree with the model to 1.5 cm.
- **NASM panorama (flown S/C 4).** Linear fits of centre-panel and right-wing
  features against sheet 3 agree with the sheet's placement to about ±0.02 m
  next to the joint: the 1A–2C row is level with the foot of the PROP gauge,
  and the DC AMPS / VOLTS dials with the TM toggles. With the old offset, the
  1A row would sit at the TM toggles.
- **Not measurable for this:** the NASM stills (the owner's hatch views 9 and
  17, and 02293 / 02298 / 02299), the fisheye SI2006-6407, and the S65
  seat-view overlays. The fisheye is qualitatively consistent.

Result: the corner is now 16 mm below the centre panel's bottom edge, between
sheet 3 and Fig. 3-1.

- **Fore/aft.** No source measures it. The move is along the face, so the
  wing keeps its modelled 2.8 cm stand-off in front of the centre panel
  plane. A pure vertical move would have put the left wing's outboard vertex
  against the vessel wall.
- **Roll.** Fig. 3-1 draws both wing bottoms at about 11°, and sheet 3 draws
  the second astronaut's wing at 11.4°. Both are left at ±15°, which is within
  the height uncertainty (about 0.02 m at the right outboard corner) and is an
  owner decision. Changed to ±11.4° on 2026-09-28; see "Instrument wing
  roll" below.

The side plates moved with the wings:

- **z.** Both plates moved +0.0386 m, so the forward end stays 5 cm aft of
  the wing's outermost point.
- **y.** Fig. 3-1 now reads 0.03–0.10 m, whether registered against the
  centre panel or against the corrected wing's outboard edge. The plates
  are at 0.060 ±0.03 m.
- **Not the full wing delta.** The plate height had come mostly from the
  centre-panel registrations. Adding the wings' full +0.135 m would have put
  the plate 0.1 m above where Fig. 3-1 draws it.

See `docs/SC4_SOURCE_CHECKLIST.md`, "Instrument wing height".

**Instrument wing roll, 2026-09-28 (owner decision).** Both wings are rolled
±11.4° in their face plane (was ±15°).

- **Sources.** SEDR 300 Fig. 3-1 (p. 3-2), a near-orthographic view along the
  axis, draws both wing bottoms at 10.7–11.1°. Projected through the 16° face
  tilt that is 11.1–11.5° in the face plane (tan θ = tan θ′ / cos 16°). Sheet 3
  draws the second astronaut's wing at 11.4°; only its command wing is drawn at
  15°, and a page rotation is not a dimension. 11.4° is the middle of the
  Fig. 3-1 range and matches sheet 3's pilot wing.
- **Pivot.** Each wing turns about its inboard-bottom corner (wing-local
  (±0.164, −0.20)), which keeps that corner 16 mm below the centre panel's
  bottom edge and the face's 2.8 cm stand-off. The centres move from
  (∓0.3725, 0.1696, −0.6472) to (∓0.3626, 0.1820, −0.6436). Tilt, toe and the
  outline are unchanged; mounted instruments are wing-local and follow.
- **Inboard edge.** It now runs within 1° of parallel to the centre panel's
  sides (it leaned about 4° outboard); its top moves 21 mm inboard and still
  clears the centre panel edge by 20 mm in x.
- **Outboard edge and side plates.** The outermost vertex moves 7 mm inboard,
  25 mm up and 7 mm aft. The side plates stay at (±0.63, 0.060, −0.4564): their
  forward end is 4.6 cm aft of that vertex (was 5.3 cm), inside the ±5 cm
  placement, so they are not moved; y 0.060 is kept (owner).

See `docs/SC4_SOURCE_CHECKLIST.md`, "Instrument wing roll".

**Wings, 2026-09-24.** Sheet 3 draws each wing rotated on the page (command
wing ~15°, second astronaut's ~11.4°). `CabinPanelStructure` reads each in a
frame rotated back by that angle, converts frame pixels at the sheet scale,
and anchors them at the wing's inboard-bottom corner (±0.164, −0.20 m local,
unchanged). The outline is the drawn border. Controls with a drawn
counterpart sit at its drawn position: DROGUE EMERG, the 40K/10.6K lamps,
ALT, the DESCENT dial (PITCH RATE proxy), the blank round instrument
(GET clock), the FDAI, the event timer with its STBY/STOP button and UP/DN
switch, the LONGITUDINAL ACCEL dial (G-load), the 1A–2C stack row, the
SECT PWR/CNTL switches, the DC AMPS/VOLTS dials and the meter selector. The
three ΔV numerics are proxies 50 mm wide; they are centred on the drawn IVI at
a 51 mm pitch instead of the drawn ~40 mm window pitch. The timer set/start/
reset helpers, which have no drawn control, sit on the drawn blank plate
below the timer. The right-wing FDAI, clock, selector box, computer and
keypad housings are centred on their drawn positions (the keypad 5 px low,
its fitted housing being 12 mm taller than drawn).

The side switch/circuit-breaker panels on sheet 4 are the only perspective
views on either sheet; their edge lengths are not an extent.

The overhead bank's later hatch-visibility fit moves its previous panorama
centre (0, 0.6150, −0.3556) by approximately 125 mm along the cabin-facing
panel normal and 75 mm along panel-local +Y. Rounded to the current datum,
the cabin displacement is Y −0.0888 m and Z +0.1156 m (aft, toward the crew).
Its 68.5° tilt is retained; its extent is now the sheet 4 drawing at the sheet scale (0.261 × 0.404 m, 2026-09-24; was 0.36 × 0.34 m). The placement is an [estimated]
installation adjustment, not a new owner measurement or sourced dimension;
the historical owner row (0, 0.4572, −0.3556) above remains unchanged. See
[the hatch-frame visibility pass](../docs/HATCH_FRAME_VISIBILITY_PASS.md)
for the geometry rationale and validation limits.

Other mount centres remain at their previous working values. `size` is a
validation envelope, not a claim that the face is rectangular. Native profiles
in `CabinPanelStructure` define the actual surface. The composition is
`Ry(toe) * Rx(tilt) * Rz(roll)`; custom dictionaries without roll use zero.
See `docs/PANORAMA_LAYOUT_PASS.md` for source locators, geometry limits and
seat/hatch photo-fit offsets. This supersedes the earlier instruction to keep
the provisional panel rectangles unchanged; it does not promote them to
drawing-backed geometry. The sourced seat installation cant remains intact.

The side banks sit above the seat guards rather than behind them. Their
20 mm inboard / 100 mm upward adjustment and the water panel's 80 mm aft
offset resolve occlusion/overlap in this provisional envelope; they are not
new source measurements. The complete side-bank plate volumes stay inside
the present cone, but this is not a manufacturing or suited-clearance check.

`test_reachable_panels_within_reach` went red when the centre plate moved
~4.6 in farther from the eye station: CentreInstrumentPanel measured 0.895 m
from the shoulder and LeftInstrumentPanel 0.863 m, against a 0.85 m reach.

This sheet previously said "Do not raise `reach` to hide that." On
2026-09-12 the owner decided to raise it anyway, to 0.95 m. The instruction
is recorded here rather than deleted, because the reason behind it still
stands and the cost is real:

0.85 m was an independent estimate ("5th–95th percentile 1960s male reach
with lean, suited"). While it was independent, the reach test asked a
genuine question — do the owner panel planes fall inside a reach envelope
derived from somewhere else? 0.95 m is derived from those same planes, so
the test can no longer answer that. It now catches only a future plane
placed farther out than the ones already accepted.

What would restore it: an anthropometric citation for seated functional
reach, suited, from the shoulder pivot. With that, `reach` becomes
independent again and the panel planes face a real gate. Until then the
figure is `[owner]` with a citation outstanding, and the reach test should
not be cited as evidence that the panels are reachable.

## Cabin datum traceability

Every exported field of `CabinDatum` (`src/cabin/cabin_datum.gd`) must
appear here with its confidence tag; `tests/unit/test_cabin_datum_traceability.gd`
fails when a field is added to the datum without a row. The M1C accept
criterion "every M1 geometry value used by the scene is traceable to
`datum_sheet.md`" is this table.

| Field | Row above | Confidence |
|---|---|---|
| `aft_radius` | Pressure vessel inner radius, aft | [derived] |
| `forward_radius` | Pressure vessel inner radius, forward | [derived] |
| `aft_z` | Vessel length modelled | [estimated] |
| `forward_z` | Vessel length modelled | [derived] |
| `seat_spacing` | Seat spacing | [owner] |
| `eye_point_cmd` | Design eye point (cmd pilot) | [owner] |
| `shoulder_offset` | Reach radius from shoulder | [estimated] |
| `hand_controller_mount` | Attitude hand controller on the centre console (NASA-HIST-DIAG layout only, no dimension) | [estimated] |
| `maneuver_controller_mount` | Maneuver T-handle at the command station, left hand (COCKPIT_SPEC L_MANEUVER_CTL; no position sourced) | [estimated] |
| `hatch_handle_offset` | Command pilot's hatch actuator handle, offset from the left hatch centre in the hatch frame (no position sourced; placed within reach) | [estimated] |
| `reach` | Reach radius from shoulder | [owner] |
| `seat_back_angle_deg` | Seat back angle | [owner] |
| `seat_back_from_thrust_deg` | Seat back angle from the thrust axis (TN D-4031 p. 18, Fig. 32; the recline of the seat body about the eye) | [owner] |
| `seat_outboard_cant_deg` | Seat installation cant | [drawing] |
| `seat_forward_cant_deg` | Seat installation cant | [drawing] |
| `seat_pan` | Seat spacing (pan width from seat pitch) | [owner] |
| `seat_pan_centre` | Design eye point (cmd pilot) | [owner] |
| `seat_back` | Seat back angle | [owner] |
| `seat_back_centre` | Seat back angle | [owner] |
| `hatch_size` | Hatch | [owner] |
| `hatch_centre_cmd` | Hatch | [owner] |
| `hatch_tilt_deg` | Hatch | [owner] |
| `hatch_open_deg` | Hatch (0 = closed; state, not a dimension) | [derived] |
| `window_size` | Window | [drawing] |
| `window_offset_along` | Window | [owner] |
| `window_narrow_end_inboard` | Window | [owner] |
| `panels` | Panorama layout correction, 2026-09-15 | [estimated] |
