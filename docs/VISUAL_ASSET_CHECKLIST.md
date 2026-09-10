# Visual asset checklist (M5A)

A working list for producing the 17 visual targets in
`assets/data/art/m5a_asset_manifest.json`. Audio targets are tracked in the
same manifest but are not listed here.

Nothing is `runtime_ready` today. Five material sets and two geometry targets
are unblocked and can be started now; the other ten wait on one of three
missing documents.

Run `python3 tools/validate_asset_pipeline.py` after every manifest edit. It
is the gate, not this file.

## How a target advances

`blocked_source` → `ready_for_authoring` → `authoring` → `runtime_ready` → `release_ready`

The promotion rules the validator actually enforces:

- **To `ready_for_authoring`**: every `source_id` on the target must have a
  materialized `reference/<ID>/SOURCE.txt`. That is the whole gate.
- **To `runtime_ready` (PBR set)**: `MEASUREMENT.json` exists, its `asset_id`
  matches, it declares a `method` and a non-empty `samples` list, all three
  maps (`base_color`, `roughness`, `normal`) exist in both `master_maps` and
  `runtime_maps`, and every delivered map shares one pixel size.
- **To `runtime_ready` (soft goods)**: the owning geometry *and* every
  material dependency must already be `runtime_ready`.
- **Blender export**: `tools/blender/export_m5a_glb.py` rejects a scene whose
  unit scale is not 1.0 (1 unit = 1 metre), any object with unapplied scale or
  a negative transform determinant, and any `DATUM_*` marker that is not an
  Empty. Objects prefixed `QA_` or `REF_` are excluded from export.

A measurement is not a guess with a number on it. `method` should say how the
value was obtained, and `samples` should carry the readings it came from.

`tools/measure_material.py` writes that record for you. Open the source image
in an editor, eyedropper a few regions, and hand it the readings:

```
python3 tools/measure_material.py \
  --asset-id PBR_BERYLLIUM_SHINGLE \
  --source-id NASM --source-file reference/NASM/NASM2022-02293.jpg \
  --sample 'name=shingle_lit;srgb=178,180,172;px=1204x388;n=2500' \
  --sample 'name=shingle_shadow;srgb=96,98,95;px=880x612;n=1600' \
  --roughness 0.42 --roughness-method 'specular lobe width, visual match'
```

It converts sRGB to linear properly, averages, reports the spread across your
samples, records the SHA-256 of the exact file you sampled, and writes the
PROVENANCE.json beside it. It refuses to run on a Git LFS pointer, so a
checkout without `git lfs pull` cannot produce a measurement of pointer text.
It does not open the image itself: you are already looking at it, and several
sources are restricted.

## Source packages

| Source ID | State | Unblocks |
|---|---|---|
| NASA-IMG | ingested | appearance constraints across most sets |
| NASM | ingested, **restricted** | material identity, interior panorama |
| SEDR-DWG | ingested | drawings; exterior and window geometry |
| **SEAT** | **missing** | 2 PBR sets, both soft goods, the seat geometry |
| **FAM-PANEL** | **missing** | panels, controls library, instruments library |
| **FAM** | **missing** | cabin structure, props |

Acquiring those three documents is the single highest-leverage action on this
list: they gate 10 of the 17 visual targets.

**Rights note.** NASM material may be used fully inside this private project,
including authoring textures and geometry from the panorama. Anything authored
from it is recorded in the derived-asset table in `reference/RESTRICTED.md`.
A measurement with a recorded capture method is a fact and carries nothing.

## Start now

Three material sets are unblocked. Each needs a measurement record before it
can go `runtime_ready`; no numeric PBR value is declared anywhere yet.

### PBR_CABIN_PAINTED_METAL
- [ ] Eyedropper several regions from the ingested photo set and the panorama
- [ ] `tools/measure_material.py --asset-id PBR_CABIN_PAINTED_METAL ...` writes MEASUREMENT.json and PROVENANCE.json
- [ ] Author `base_color`, `roughness`, `normal` masters at one shared pixel size
- [ ] Deliver the three runtime maps to `assets/textures/materials/cabin_painted_metal/`
- [ ] If authored from the panorama, add a row to the derived-asset table
- [ ] Promote to `runtime_ready`; validator green

### PBR_PANEL_FACE
- [ ] Same six steps under `art/materials/panel_face/`
- [ ] Keep the line art out of it: panel figures constrain identity and layout, not paint, gloss or wear
- [ ] Replace the near-black satin placeholder in `src/presentation/cabin_materials.gd` once delivered

### PBR_WINDOW_GLASS
- [ ] Same six steps under `art/materials/window_glass/`
- [ ] Sources are the drawings plus the photo set
- [ ] Keep it cheap: no refraction that destabilises VR frame time
- [ ] Replace the fresnel-rim placeholder once delivered

### GEO_REENTRY_MODULE and GEO_ADAPTER
Both cite only SEDR-DWG, which is ingested, so both satisfied the promotion
gate already and were sitting at `blocked_source` for no reason. Promoted
2026-09-10; the validator reports no error against either.

- [ ] Model to datum: `DATUM_ROOT` Empty, metric units at scale 1.0, transforms applied
- [ ] Export through `tools/blender/export_m5a_glb.py`
- [ ] ~100k tri budget for the exterior
- [ ] Overlay-validate against the 52-00103 envelope transcription

### PBR_BERYLLIUM_SHINGLE and PBR_RENE41_CONICAL
Rescoped 2026-09-10 from `PBR_BARE_ALUMINUM`, which was named for a material
the spacecraft does not use. The museum record lists the cylindrical section
and skin as beryllium and nickel alloy, and the conical section as Rene 41, so
they are two exterior materials and are tracked separately. Both cite the
ingested photo and museum packages, so both are unblocked.

- [ ] `PBR_BERYLLIUM_SHINGLE` → the six steps, under `art/materials/beryllium_shingle/`
- [ ] `PBR_RENE41_CONICAL` → the six steps, under `art/materials/rene41_conical/`
- [ ] Expect them to read differently: shingled beryllium against a smoother
      nickel-steel cone, both weathered by re-entry in the recovered article

## Blocked on acquiring SEAT

Weber ejection-seat documentation. Unblocks four targets and one geometry.

- [ ] Acquire and ingest via `tools/ingest_reference.py`
- [ ] `PBR_SEAT_COVERING` → author, measure, deliver
- [ ] `PBR_RESTRAINT_WEBBING` → author, measure, deliver
- [ ] `GEO_SEATS` → model to datum, export, overlay-validate
- [ ] `SOFT_SEAT_CUSHIONS` → needs `GEO_SEATS` **and** `PBR_SEAT_COVERING` runtime_ready first
- [ ] `SOFT_RESTRAINTS` → needs `GEO_SEATS` **and** `PBR_RESTRAINT_WEBBING` runtime_ready first

Soft goods are last in that chain by construction; the validator refuses them
before their owner and materials land. Their shape stays provisional and must
not be baked into master datums.

## Blocked on acquiring FAM-PANEL

SEDR 300 displays-and-controls figures. Currently staged under
`reference/incoming/` pending rights review, which is not a citable package.

- [ ] Resolve rights, then ingest properly so `reference/FAM-PANEL/SOURCE.txt` exists
- [ ] `GEO_PANELS` → model, ~400k tri budget shared with controls
- [ ] `GEO_CONTROLS_LIBRARY` → model repeated prefabs once, instance them
- [ ] `GEO_INSTRUMENTS_LIBRARY` → needles and mechanical parts as real geometry, not texture

Panel *placement* is a separate blocker: the figures give identity and
topology, not installation coordinates. Metric panel planes still wait on
Report 8635 or an equivalent dimensioned drawing, so model the panels to
their own geometry and expect to reposition them.

## Blocked on acquiring FAM

SEDR 300 familiarization manual.

- [ ] Acquire and ingest
- [ ] `GEO_CABIN_STRUCTURE` → ~150k tri budget
- [ ] `GEO_PROPS` → also cites the photo set

## Observed gap, not yet a target

The museum record names four exterior and structural materials: beryllium
alloy on the cylindrical section, Rene 41 on the cone, titanium structure, and
a **silicone-elastomer heat shield**. The first two are now tracked. The heat
shield is a large, visually distinctive surface with no material target at
all, and it is the one surface a player sees on the recovered article and
during re-entry.

- [ ] Decide whether the heat shield needs its own PBR set, or is carried by
      the re-entry visual effects already in `cabin_presentation.gd`

## Budgets and validation

Planning budgets from ART_PIPELINE §8, not hard limits:

| Asset | LOD0 |
|---|---:|
| Cabin structure | ~150k tris |
| Panels and controls | ~400k tris |
| Seats and crew-adjacent hardware | ~120k tris |
| Exterior spacecraft | ~100k tris |

Every geometry target additionally needs, before `runtime_ready`:

- [ ] A `DATUM_ROOT` Empty at the documented origin
- [ ] Scene units metric at scale 1.0, all transforms applied
- [ ] Provenance recorded under `art/provenance/`
- [ ] Maturity advanced through `datum-aligned` → `source-modelled` → `overlay-validated`
- [ ] Seat-view render compared against the ingested photographs
- [ ] Frame time checked on the headset, not just in CI

The CI seat-view artifact makes the visual result reviewable on every pull
request, so land geometry in small pieces and look at the render.
