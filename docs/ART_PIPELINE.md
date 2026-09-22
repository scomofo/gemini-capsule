# Art Pipeline

This document is an implementation contract for geometry, materials, export, historical QA, readability, and VR performance. Asset quality is not judged only by appearance: an asset must preserve scale, datums, interaction geometry, source traceability, and frame-time budget.

## 1. Tools and formats

- Blender 4.x, one `.blend` per Blender-authored major assembly under `art/` (Git LFS):
  - `reentry_module.blend`
  - `adapter.blend`
  - `cabin_structure.blend`
  - `panels.blend`
  - `controls_library.blend`
  - `instruments_library.blend`
  - `props.blend`
- Export glTF 2.0 (`.glb`) into `assets/models/` using a versioned export preset.
- Texture delivery: PNG for source/interchange, KTX2/Basis where appropriate for runtime builds.
- Native Godot geometry may use a versioned generator in place of a Blender master. `GEO_SEATS` uses `tools/export_seat_assets.gd`, with its canonical procedural geometry, datums and provenance recorded in `art/provenance/seats.json`.
- Scale: **1 authoring unit = 1 metre**.
- Simulation/cockpit dimensions come from `reference/datum_sheet.md` and the cockpit data contract. User-approved working estimates are allowed when explicitly recorded; photo-fit dimensions retain that confidence. See `reference/OWNER_DECISION-20260922-estimated-cockpit-data.md`.

### Coordinate contract

The model-space convention must be written into the export preset and a small test asset. Blender/Godot axis conversion is allowed only at export/import. Scene scripts must not repair arbitrary per-asset rotations or scales.

Every exported major assembly must arrive in Godot with:

- scale `(1,1,1)`;
- expected forward/up orientation;
- origin at its documented datum or mounting reference;
- named datum markers preserved when required;
- no unapplied negative scale;
- no hidden centimetre/inch conversion factors.

A CI/editor validation tool should eventually reject assets that violate these rules.

## 2. Evidence and confidence

Art assets follow `docs/REFERENCE_POLICY.md`.

Each geometry decision is one of:

- **sourced/drawing** — dimensioned primary reference;
- **measured** — approved physical-object measurement/scan;
- **derived** — reproducible from sourced datums;
- **photo-fit** — photographic constraint without authoritative dimension;
- **estimated** — intentional placeholder.

Estimated or photo-fit dimensions must never silently become the master datum.

### QA display convention

A dedicated Blender/Godot QA view should distinguish confidence visually:

- sourced/drawing: normal material;
- derived: alternate neutral QA material;
- photo-fit: amber;
- estimated: red/magenta;

These materials are QA-only and never ship.

## 3. Workflow from drawings

1. Import each drawing as a locked reference object/plane.
2. Scale it using at least one authoritative dimension; use two independent dimensions when possible to detect distorted reproductions.
3. Establish the spacecraft master datum and station markers from `reference/datum_sheet.md`.
4. Model in this order:
   - pressure vessel;
   - structural frames and hatch sills;
   - windows/hatches;
   - seat rails and seats;
   - panel planes;
   - panel cutouts;
   - controls/instruments;
   - props and cosmetic detail.
5. Do not add surface detail to a region whose primary geometry is still unresolved enough to affect fit/reach.
6. Generate panel control placement from cockpit data whenever coordinates exist. Manual placement is allowed only when the row is explicitly marked provisional.
7. Run drawing-overlay and seat-view QA before promoting geometry confidence.

## 4. Panel-generation contract

Panel placement data should come from generated cockpit data (`controls.csv` / successor format) governed by `docs/COCKPIT_DATA_CONTRACT.md`.

Each placed control must preserve:

- stable control ID;
- panel ID;
- mounting coordinates and rotation;
- prefab/type;
- interaction/collision reference;
- source/confidence state.

Hand-placed production controls are technical debt unless the source data cannot yet support generated placement. Temporary hand placement must be detectable in QA or metadata.

### Lettering and dial artwork

Panel lettering and instrument scales should be vector-generated where feasible so text matches the cockpit spec and remains legible at VR resolution.

A text change should flow from spec/data -> generated art, not require manual repainting in multiple textures.

## 5. Geometry QA

### Drawing-overlay gate

For confidence-A/dimensioned geometry, generate an orthographic render aligned to the source drawing and a difference/measurement overlay.

Record:

- drawing/source locator;
- camera/orthographic setup;
- model revision;
- measured maximum deviation;
- known exceptions.

Roadmap target: <1 cm for confidence-A panel/control geometry unless a stricter source dimension applies.

### Seat-view / photographic gate

Photographs do not override drawings but are valuable for detecting wrong orientation, spacing, occlusion, and camera/eye-point errors.

For a known or reconstructed seat-view:

- place camera at the design-eye datum;
- match focal/FOV assumptions as closely as defensible;
- compare window edges, panel boundaries, seat/hatch silhouettes and major controls;
- document mismatches instead of tuning the design-eye point to make an incorrect cabin look correct.

### Reach gate

Before detail lock, all intended command-pilot controls must be checked against the VR reach harness. A visually accurate control that is unreachable because of an incorrect panel datum is a geometry failure, not an interaction workaround.

Far-field interaction is accessibility/robustness support; it must not be used to hide a failed physical-reach acceptance gate.

## 6. Interaction geometry

Render meshes and interaction meshes have different jobs.

Every interactable asset must define or generate:

- simple collision/touch volume;
- pivot/axis for moving elements;
- detent positions or travel limits where relevant;
- grab/contact region;
- optional guard/lock collision elements;
- mounting datum.

Avoid using dense render meshes as physics/touch collision in the cockpit.

Interaction geometry must be tested at actual 1:1 scale. Enlarging invisible hit boxes may be used sparingly for robustness, but any enlargement beyond the visible physical affordance should be documented and verified not to cause accidental neighbouring-control activation.

## 7. Materials and visual fidelity

- PBR metal/roughness workflow.
- Cabin interior colour must be verified against period imagery where possible; museum displays may be faded/restored.
- Panel lettering should preserve original capitalization, spacing and hierarchy from the source.
- Instrument needles and mechanical parts should use geometry where depth/parallax matters in VR.
- Windows use physically plausible layered treatment without expensive refraction that destabilizes VR performance.
- Exterior finishes reflect the reference mission/configuration, not a generic Gemini composite.

### Material provenance

A colour/material choice based on a photo is still evidence. Record which period photo/reference justified it, especially when museum restoration differs.

Until measured PBR sets exist, `src/presentation/cabin_materials.gd` holds the placeholder materials by role with a `PROVENANCE` record each; `tests/unit/test_cabin_materials.gd` refuses a role without one. The asset pass keeps the role names and replaces the values.

## 8. LOD and scene budgets

Triangle counts are planning budgets, not the final performance criterion.

| Asset | LOD0 planning budget | Notes |
|---|---:|---|
| Cabin structure | ~150k tris | visible structural interior |
| Panels + controls | ~400k tris | optimize repeated prefab instances |
| Seats/crew-adjacent hardware | ~120k tris | preserve near-field silhouette |
| Exterior spacecraft | ~100k tris | higher priority in external view than cockpit view |
| Earth | geometry-light | shader/texture cost matters more than triangles |

PC VR planning target:

- <=1.5 M visible triangles in representative cockpit scenes;
- <=150 draw calls after batching/instancing target;
- <=4 GB runtime VRAM target for v1.0 PC profile.

Standalone profile is a separate build target and should not silently degrade PC cockpit fidelity.

## 9. Frame-time budgets

The actual gate is sustained frame time on target hardware, not polygon count.

For 90 Hz PC VR, total frame budget is ~11.1 ms. The project should maintain a budget table from representative captures rather than assigning all 11.1 ms to art.

Initial art/render planning allocation:

| Category | Planning target |
|---|---:|
| CPU scene/render submission attributable to cockpit/world | <=3.0 ms |
| GPU opaque + lighting + shadows | <=5.0 ms |
| GPU transparent/post/window effects | <=1.5 ms |
| Contingency/system/UI/compositor margin | remaining budget |

These are starting budgets, not promises about a particular GPU. Update them from profiler captures.

### Performance acceptance scenes

Maintain at least these repeatable profiles:

1. **Cockpit daylight** — sun through windows, full panels visible.
2. **Cockpit night** — panel lighting/emissives, Earth/night background.
3. **High-rate attitude** — world moving rapidly through windows.
4. **Re-entry visual stress** — plasma/atmosphere effects at planned fidelity.
5. **External view** — full spacecraft + Earth.

For each release candidate, capture average and worst-frame CPU/GPU times on the nominated mid-range PC VR test machine.

## 10. VR readability

Historical scale remains 1:1, but the rendered result must remain readable at headset resolution.

Validate at design-eye distance:

- primary labels recognizable where the real crew would read them;
- needles/flags visually distinguishable;
- illuminated legends do not bloom into unreadability;
- adjacent controls remain visually separable;
- thin geometry does not shimmer excessively under head movement.

Do not solve readability by arbitrarily enlarging historically dimensioned controls. Prefer texture quality, anisotropy, MSAA/render resolution, contrast and material adjustments first.

## 11. Texture and memory discipline

Texture resolution is chosen from projected texel density and importance, not a blanket 4K rule.

Track:

- source resolution;
- runtime compression format;
- mipmaps;
- normal-map encoding;
- material instance count;
- approximate runtime memory.

Repeated controls should share materials/textures whenever practical. Atlas only when it does not make generated labels or variant updates brittle.

## 12. Naming and export conventions

Recommended stable prefixes:

- `DATUM_` — exported mounting/reference markers;
- `COL_` — collision/interaction helpers if exported;
- `VIS_` — optional explicit visual meshes;
- `SOCKET_` — attachment points;
- `QA_` / `REF_` — authoring-only and excluded from runtime export.

Asset names should be stable enough that generated scenes/tests can refer to intended mounting points without depending on Blender's accidental object numbering.

## 13. Audio asset notes

Audio production is primarily M5A, but spatial mounting points belong to the art/scene pipeline.

Planned classes:

- switch/breaker/button mechanical sounds;
- hatch/seat hardware;
- OAMS/RCS structural thumps;
- ascent/re-entry/chute/splashdown;
- communications.

Avoid attaching sound behaviour directly to one-off art meshes; controls should trigger audio through their reusable prefab/system contract.

## 14. Provenance deliverable

Every major asset directory contains `PROVENANCE.md` (or machine-readable successor) with:

```text
asset_id:
configuration/mission:
source_ids + locators:
dimensions used:
confidence/validation state:
manual estimates:
artist/model revision:
overlay QA result:
seat-view QA result:
known deviations:
```

If a later source invalidates a datum, provenance should make it possible to identify which assets depend on that datum.

## 15. Asset maturity states

Use these states consistently:

- **blockout** — approximate envelope, no historical accuracy claim;
- **datum-aligned** — anchored to current master datums;
- **source-modelled** — major geometry built from cited evidence;
- **overlay-validated** — drawing comparison passes its tolerance;
- **VR-validated** — reach/readability/interaction scale checked in headset;
- **release-ready** — visual, provenance and performance gates pass.

An asset can regress to an earlier state if its source datum changes.

## 16. PR acceptance checklist for art changes

An art PR should state:

- asset/configuration affected;
- source IDs and locators;
- which dimensions are sourced vs estimated;
- maturity state before/after;
- overlay QA result where applicable;
- VR reach/readability impact;
- triangle/draw-call/material deltas for meaningful changes;
- profiler result if the change affects a representative stress scene;
- whether collision/interactor geometry changed;
- known deviations and follow-up debt.

A screenshot alone is not sufficient validation for dimensioned cockpit work.
