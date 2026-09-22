# Owner decision 2026-09-22 — estimated cockpit working data

The owner instructed: “Use estimates to complete req data,” following the
priority 5 discussion of seat/material assets, cockpit sounds and historical
recordings. This authorizes explicitly estimated values for working cockpit
assets where measured installation or material data are missing. It does not
make those values historical measurements or establish recording alignment.

The values below retain the current implementation. No cabin dimensions,
installation transforms, source-backed seat angles or material parameters are
changed by this record. `src/cabin/cabin_datum.gd` remains the runtime geometry
authority; this decision records its present working basis rather than creating
a second configurable snapshot.

## Confidence and frame

`[owner]` means an existing recorded working decision; `[estimated]` means a
photo-fit or presentation choice; `[drawing]` identifies the two sourced
whole-seat angles. `[derived]` denotes arithmetic or a default state and does
not increase the confidence of its inputs. No statistical error bounds are
assigned because the repository has no survey from which to derive them.

Positions and dimensions below are metres. Angles are degrees. Cabin +X points
toward the right-hand pilot, +Y toward the hatches and −Z toward the nose. The
origin lies on the spacecraft longitudinal axis at the command eye station.
Seat-local positions rotate with the installed seat. Design eye and the working
seat structural reference point remain coincident; this is a modelling choice,
not a sourced ejection-rail pivot.

## CabinDatum working fields

| Field | Value | Confidence and basis |
| --- | --- | --- |
| `aft_radius` | 1.00 m | [estimated], gross-envelope allowance for structure/insulation |
| `forward_radius` | 0.65 m | [estimated], cabin/cutaway proportions |
| `aft_z` | +0.70 m | [estimated], aft cabin-envelope station |
| `forward_z` | −1.00 m | [estimated], forward cabin-envelope station |
| `seat_spacing` | 0.84 m | [owner], 2026-09-11 crew-station decision |
| `eye_point_cmd` | (−0.42, +0.20, 0) m | [owner], same decision; working seat reference point |
| `shoulder_offset` | (+0.10, −0.22, +0.18) m, seat-local | [estimated], reach-test pivot offset |
| `reach` | 0.95 m | [owner], 2026-09-12 fit to the accepted panels; not independent suited-crew reach evidence |
| `seat_back_angle_deg` | 12° | [owner], local back-mesh rotation; separate from whole-seat cant |
| `seat_outboard_cant_deg` | 12° | [drawing], SEDR 300 Vol. I §III, Crew Seating, p. 3-3 |
| `seat_forward_cant_deg` | 8° | [drawing], same manual locator |
| `seat_pan` | (0.48, 0.10, 0.50) m: width, thickness, depth | [owner], 2026-09-11 crew-station decision |
| `seat_pan_centre` | (0, −0.45, +0.10) m, seat-local | [owner], same decision |
| `seat_back` | (0.48, 0.75, 0.08) m: width, height, thickness | [owner], same decision |
| `seat_back_centre` | (0, −0.10, +0.36) m, seat-local | [owner], same decision |
| `hatch_size` | (0.70, 1.20) m: across, along | [owner], same decision; working opening envelope |
| `hatch_centre_cmd` | (−0.42, +0.72, −0.05) m | [owner], same decision |
| `hatch_tilt_deg` | 20° | [owner], same decision |
| `hatch_open_deg` | 0° initially | [derived], closed state; not an installation measurement |
| `window_size` | (0.28, 0.22) m | [owner], working rectangular opening envelope |
| `window_offset_along` | −0.30 m along the hatch | [owner], toward the nose from hatch centre |
| `panels` | Twelve working plates, table below | [estimated], retained owner values plus documented photo-fit changes |

The modelled vessel length is `aft_z − forward_z = 1.70 m`. The working
aft-envelope diameter is `2 × aft_radius = 2.00 m`, derived from an estimated
radius. This fills the former “max internal width TBD” working-data gap. It is
the diameter of the modelled circular envelope at the aft station, not the free
clear width between installed seats, equipment, insulation or structure.

The sourced seat cant is applied through `seat_installation_basis()`. The
interpretation of rotation axes and the unsourced pivot remain documented in
`gemini_cabin_geometry_sources.json`; the two sourced-angle fields do
not validate the other fields.

## Current panel array

Every centre/extent/orientation below is retained as a working estimate. Some
numbers originate in the 2026-09-11 owner decisions; current silhouettes and
side-bank placements reflect the later panorama fit. The overhead position
includes the subsequent hatch-visibility adjustment. This table represents the
actual current `CabinDatum.panels` array, including the centre tower's 1.10 m
validation envelope; a shaped mesh need not fill its rectangular envelope.

| Plate | Centre (m) | Extent (m) | Tilt / toe / roll (°) | Command-pilot reach flag |
| --- | --- | --- | --- | --- |
| LeftInstrumentPanel | (−0.4050, +0.0350, −0.6858) | 0.60 × 0.60 | 16 / 0 / +15 | true |
| LeftSwitchPanel | (−0.7000, −0.0750, +0.0500) | 0.48 × 0.16 | 0 / +90 / 0 | true |
| CentreInstrumentPanel | (0, +0.0254, −0.7176) | 0.36 × 1.10 | 16 / 0 / 0 | true |
| RightSwitchPanel | (+0.7000, −0.0750, +0.0500) | 0.48 × 0.16 | 0 / −90 / 0 | false |
| RightInstrumentPanel | (+0.4050, +0.0350, −0.6858) | 0.60 × 0.60 | 16 / 0 / −15 | false |
| OverheadPanel | (0, +0.5262, −0.2400) | 0.36 × 0.34 | 68.5 / 0 / 0 | true |
| Pedestal | (0, −0.3810, −0.3810) | 0.30 × 0.34 | −52 / 0 / 0 | true |
| LeftConsole | (−0.56, −0.30, −0.05) | 0.36 × 0.18 | −30 / +55 / 0 | true |
| RightConsole | (+0.56, −0.30, −0.05) | 0.36 × 0.18 | −30 / −55 / 0 | false |
| LeftCircuitBreakerPanel | (−0.7000, +0.1600, +0.0500) | 0.48 × 0.30 | 0 / +90 / 0 | true |
| RightCircuitBreakerPanel | (+0.7000, +0.1600, +0.0500) | 0.48 × 0.30 | 0 / −90 / 0 | false |
| WaterManagementPanel | (+0.70, −0.05, +0.43) | 0.25 × 0.25 | 0 / −90 / 0 | false |

`panel_transform()` composes `Ry(toe) * Rx(tilt) * Rz(roll)`, with omitted roll
equal to zero. Reach flags identify intended access from the command seat; they
are not clearance or anthropometric acceptance results. The current 0.95 m
reach radius was chosen to accommodate the panels, so testing against it checks
regressions within the accepted working layout.

## Seat soft goods and material estimates

`src/cabin/cabin_seat_structure.gd` is the authority for the procedural seat
detail. Its guard, cushion and slack restraint shapes were fitted to
NASM2022-02293 and NASM2022-02299. These photographs constrain visible appearance
and topology; they do not supply metric installation measurements.

| Working feature | Value | Confidence / dependency |
| --- | --- | --- |
| Back cushion thickness | 0.030 m | [estimated], fitted to the retained seat back |
| Pan cushion thickness | 0.028 m | [estimated], fitted to the retained seat pan |
| Cushion crown | `min(depth × 0.28, 0.008 m)` | [estimated], shape choice within the existing cushion envelope |
| Shoulder-webbing width | 0.040 m | [estimated], two slack straps following the current photo-fit routes |
| Lap-webbing width | 0.045 m | [estimated], two lap lengths following the current photo-fit routes |
| Webbing mesh thickness | 0.0024 m | [estimated], ribbon faces at ±0.0012 m; not a measured textile thickness |
| Shoulder adjuster footprint / depth | 0.048 × 0.034 m / 0.003 m | [estimated], simple open frame and crossbar |
| Lap adjuster footprint / depth | 0.064 × 0.051 m / 0.010 m | [estimated], retained buckle footprint; no release mechanism inferred |
| Shoulder landing clearance adjustment | +0.002 m | [estimated], local fit above the pan cushion; not a mounting dimension |
| Seat covering base colour, linear RGB | (0.337616, 0.298903, 0.262586) | [estimated], mean of three recorded NASM2022-02293 photographic sample regions |
| Restraint webbing base colour, linear RGB | (0.311438, 0.302918, 0.316338) | [estimated], mean of three separate recorded regions from the same photograph |
| Seat covering roughness | 0.94 | [estimated], artistic matte appearance; not measured BRDF |
| Restraint webbing roughness | 0.98 | [estimated], same limitation |
| Covering and webbing metallic | 0 | [estimated], nonmetallic appearance |
| Local triplanar projection tile | 0.25 m | [estimated], visual texture scale; not physical weave pitch |
| Authoring texture size | 256 × 256 pixels | Delivery choice, not material accuracy |

Both materials' sample crops, photo checksum,
roughness methods and texture-authoring parameters remain in their existing
`art/materials/*/MEASUREMENT.json` and `PROVENANCE.json` records. Those records,
the texture maps and `CabinMaterials` are dependencies of the seat assembly.
No extra weave, quilting, occupied-crew harness pose, latch state or ejection
mechanism is inferred here. Existing NASM private-use restrictions still apply.

## Supersession and limits

This decision supersedes treating absent exact dimensions as a blocker to an
explicitly estimated working cockpit. It preserves the 2026-09-11 owner values,
the 2026-09-12 reach decision, later documented photo fits and all existing
confidence tags. It does not replace source records, resolve external-envelope
length conflicts or promote geometry to historical calibration.

Readable, SC-4-applicable installation evidence should replace a conflicting
working estimate feature by feature, with the datum mapping and affected
geometry/material dependencies rechecked. Future photo-fit changes must update
the runtime datum and its traceability record together. Asset delivery readiness
and estimated historical confidence remain separate: this decision supplies
working data, not rendered, headset, physical-material or suited-reach acceptance.

Cockpit sound parameters may likewise be marked as estimated authored sound;
that authorization does not make synthesis a recording. Historical dialogue and
alignment still require actual source bytes and verified anchors.
