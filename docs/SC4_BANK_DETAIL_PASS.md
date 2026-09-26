# SC-4 overhead, side banks and lettering — 2026-09-15

This continues the source-guided interior work with the overhead and side
switch/circuit-breaker banks from SEDR 300 Fig. 3-5 sheet 4, S/C 4, printed
p. 3-24. The repository image is
`reference/incoming/sc4/cabin/panels/SEDR300_VOL1_FIG3-5_SHEET4_SC4_P3-24.png`.
Sheet 3 supplies the integral sequence-light legend arrangement. The NASM
interior reference corroborates dark print on pale fascia and light markings
on dark instrument faces.

## Equipment and source limits

| Region | New visible detail | Limits |
|---|---|---|
| Overhead | Seven hardware rows, 64 lever heads and the DC-DC CONV bar-knob selector (live since 2026-09-25; earlier drawn as a guarded device); two retaining rails with three tabs each; five tethered handles | Counts and orientation are read from the illustration, not a verified electrical schedule. Upper three legend rows are inverted relative to the lower four. The unknown fifth handle caption is omitted. |
| Left side bank | Twelve passive caps in unoccupied circuit rows, bordered groups, rails and screws; framing around existing arming/squib switches | The nine existing untraced breakers keep their original identities. They are not relabelled as the drawing's AUDIO/ANTENNA group. |
| Right side bank | Twenty-three passive caps, source-supported group headings, retainers and fasteners | The live main-battery, squib-battery and bus-tie controls are retained without passive duplicates. FUEL CELL is a source panel label, not a newly implemented fuel-cell system. |
| Water-management panel | Three valve-handle silhouettes, subdivided face and supported legends | Parked display geometry only; no plumbing or valve-state simulation. |

The overhead's portrait illustration is compressed into the **unchanged
360 × 340 mm working datum**. Side banks also retain their existing planes,
sizes and control placements. Counts on the side panels, cap spacing,
depths, hardware poses and all metric dimensions remain provisional visual
fits. Small unresolved legends and breaker amperages are not invented.

The passive overhead detail sits 15.5 mm lower within that same panel plane
to clear the existing centre spine. The actual entire-mesh separating gap is
1.390 mm; a regression requires more than 1 mm between every equipment
triangle and the spine. This is a fit correction, not a sourced installation
dimension. Caption baselines clear the group dividers and tether stems.

All new bank hardware has `visual_only` metadata, no input collisions and
no bus bindings. It does not advance inventory completeness, source maturity
or asset-manifest acceptance. The entire `controls.csv` file is unchanged
from the preceding equipment pass, including all 88 rows and their behavior.

`CabinSideEquipment` contains 11,917 triangles in one mesh with four material
surfaces, including its 37 printed group captions. `CabinOverheadEquipment`
contains 12,910 triangles in one mesh with three surfaces. Static text is
merged into those batches. Hidden backs and extrusion walls of overhead
glyphs are omitted; front contours and letter holes are retained. These are
geometry budgets, not a measured Quest frame-rate result.

## Lettering correction

Previously, external captions used ivory letters with a heavy dark outline
on pale metal. Instrument-power presentation then overwrote their colour
with ivory even if the caption builder supplied dark ink. This made the
letters look hollow and blurred at small screen sizes.

Panel captions now use dark ink on pale plates and light ink on the dark
fallback/QA plates. They have no outline, retain normal depth testing and
receive scene lighting. Instrument-power changes preserve this printed-ink
role while still controlling the panel floods and existing display-lighting
behavior. Light instrument-face markings are not globally recoloured.

Captions retain their inventory wording and physical default size. Words
wrap using actual font measurements and nearby control spacing. Gauge
captions clear the rim; pushbutton captions use the actual bezel half-height
plus a 2 mm gap. The manual-retro caption now clears both its own bezel and
the following JETT RETRO cap. Clock/numeric text keeps its physical size with
increased font raster resolution and no heavy outline.

Sequence telelight switches and the BTRY PWR indicator now carry their actual
inventory legends on the cap. Each uses one fitted label, with words stacked
as in sheet 3. Switch lettering moves with the cap depression. It uses light
ink on a dark face and dark ink during amber/green cues, including lamp test.
Commands, indication state, emissions and test-channel semantics are unchanged.
The old external switch captions are removed to avoid duplicate legends.

## Verification

Godot 4.4.1: **80 focused tests / 2,496 assertions pass** across 15 scripts.
All 14 focused Python datum/provenance/source checks also pass.

Automated checks cover all 86 operational control sightlines through the
complete cabin; the same two development-only helpers retain their documented
pre-existing seat occlusion. Every new bank vertex fits its installed panel
outline, and the new passive hardware has no input targets.

A separate actual-glyph audit checks all 74 external captions against panel
contours, one another and 181 visible functional meshes. It reports no
contour spills, caption overlaps or overlaps with neighbouring hardware.
Focused regressions cover measured legend bounds, cap movement, cue/test
contrast, preservation of printed ink through instrument-power changes and
the manual-retro/JETT RETRO clearance.

Sixteen desktop captures include both side banks and an overhead inspection
view. The side-bank grouping and printed-ink change were reviewed in those
captures; foreground structure hides parts of the lower side switch strips
in the close inspection views. The fixed inner hatch frames heavily obscure
the overhead from the centre inspection camera and seated views; this pass
does not resolve that viewing clearance. An isolated overhead asset render
verifies its surface details, not its installed visibility. The
operational-control sightline checks above do
not establish visibility of the new passive overhead bank.

Existing seated flight cameras and lighting are unchanged. Historical
installation accuracy, suited reach, headset readability and Quest performance
still need their separate acceptance checks; desktop geometry and font bounds
do not establish those results.

## Follow-on hatch and header fit

The later [hatch-frame visibility pass](HATCH_FRAME_VISIBILITY_PASS.md)
replaces the uniform deep inner returns, adjusts the overhead installation
and forms a supported environmental header beneath the rim. It resolves the
installed-bank obstruction described above. The 15.5 mm detail-local offset
is retained, but the earlier 1.390 mm spine gap and camera observations are
historical results for the preceding mount. The follow-on record gives the
current whole-assembly clearance and both-seat visibility checks.
