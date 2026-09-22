# Estimated cockpit working-data delivery

September 22, 2026. The owner authorized estimates to complete required working
data. This closes the priority 5 seat/soft-goods delivery and procedural sound
data gaps at estimated confidence. Historical dimensional calibration, physical
recording acquisition and headset acceptance retain their own evidence gates.

## Delivered data and assets

| Area | Delivery | Confidence |
| --- | --- | --- |
| Cabin and crew dimensions | All 22 current `CabinDatum` fields and 12 panel definitions documented in the owner estimate record; missing aft-envelope width resolved as 2 × 1.00 = 2.00 m | Existing owner estimates/photo fits; not unobstructed crew clearance |
| Seat installation | Existing 0.84 m spacing, eye stations and seat component dimensions retained | Estimated, except sourced 12° outboard / 8° forward cants |
| Seat assembly | `assets/models/seats.glb`, both installed seats, six meshes, 6,240 triangles, five materials and six embedded texture images | Reproducible working geometry, blockout maturity |
| Cushions and restraints | Crowned cushions, head pads, four continuous ribbons per seat and adjusters; covering/webbing material dependencies delivered | Photo-fit shapes; 40/45 mm strap widths and material response estimated |
| Cockpit sound | All 13 audio registry keys have explicit `fallback_recipe` data consumed by `AudioDirector` | Procedural estimates; twelve physical recordings remain source-pending |

The estimate record is
[`OWNER_DECISION-20260922-estimated-cockpit-data.md`](../reference/OWNER_DECISION-20260922-estimated-cockpit-data.md).
It records metres/degrees, frame, basis and supersession. `CabinDatum` remains
the runtime source of dimensions. The 0.95 m reach derives from the existing
panel placement and cannot independently validate suited reach.

## Reproducible seat delivery

`GEO_SEATS` uses `godot_geometry` with a versioned generator, provenance, metre
scale, required datum markers and an actual GLB. Soft-goods dependency checks
accept both Blender and native Godot geometry; Blender rows still require their
masters. `GEO_SEATS`, `SOFT_SEAT_CUSHIONS` and `SOFT_RESTRAINTS` are now
`runtime_ready`, with maturity retained at `blockout`.

```sh
godot --headless --xr-mode off --path . -s tools/export_seat_assets.gd
```

The native scene continues generating seats from current datums and materials.
The export provides reusable interchange geometry. Its identity root is the
cabin frame, with `DATUM_ROOT` and both design-eye empty nodes. Child names have
seat prefixes to satisfy glTF name uniqueness.

Godot triplanar material blending has no glTF equivalent. The export uses
dominant-axis per-triangle UV projection at the same estimated four tiles per
metre; projection seams and normal-map appearance may differ. This mapping does
not change the authored geometry. No rendered comparison is recorded.

The GLB is a reproducible ordinary Git blob (447,004 bytes) under a narrow
`.gitattributes` exception. Its source imagery, shapes and embedded materials
retain the existing NASM private-project restriction.

## Estimated sound data

The registry records explicit seconds, Hz and linear-amplitude recipe fields,
with `procedural_estimate` origin and provenance. One-shot generation consumes
duration, tone, noise and decay. Continuous layers consume hum harmonics, noise
and breathing modulation. Invalid or missing recipes retain safe working
defaults. Existing recipe values are preserved. A shared-clock defect is also
corrected: each ambient player now owns its generated-frame clock, so filling
other layers no longer skips fan phase or accelerates breathing modulation.

`AUDIO_SAMPLED_LIBRARY` remains acquisition-blocked: recipes complete the working
sound specification but are not microphone recordings. Historical CAPCOM cue
bytes, words, offsets and reviewed alignment are unchanged.

## Validation and remaining acceptance

- Two independent headless exports passed reimport checks and produced identical
  SHA-256 `75990e5e87809ecfcf4d3af774880f6a93ee16d8ada454bdaff8d61d3ac687b9`.
  Checks preserve installed transforms, eye datums, bounds, oriented triangle
  geometry and embedded texture presence. The GLB has no external resource URIs.
- Seventeen isolated Python checks pass for native/Blender geometry requirements,
  schema 2 recipe completeness and recorded-source separation. The production
  registry and all newly promoted seat/soft-goods rows validate. The full
  repository asset check still reports eleven pre-existing errors from
  unhydrated exterior and CAPCOM LFS payloads in this checkout.
- Seventeen Godot seat/material/datum checks pass (459 assertions). Thirty-nine
  audio/presentation/checkpoint checks pass (788 assertions), including generated
  PCM, recipe recovery, independent ambient clocks, uninterrupted versus chunked
  hum equality and archival transport.
- Historical overlays, independent suited-reach evidence, rendered material
  comparison and headset acceptance are not supplied by these checks.

Other cabin/control/instrument/prop authoring deliverables still need their own
assets. More authentic cockpit recordings and aligned archival passes remain
optional fidelity work for the estimated working build. Source-calibrated or
release-ready claims still require the corresponding evidence.
