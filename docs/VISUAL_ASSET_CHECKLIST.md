# Visual asset checklist (M5A)

A working list for producing the 16 visual targets in
`assets/data/art/m5a_asset_manifest.json`. Audio targets are tracked in the
same manifest but are not listed here.

Nothing is `runtime_ready` today. Three material sets can be started now,
two geometry targets can be promoted immediately, and everything else waits
on one of three documents or one scoping decision.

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
list: they gate 9 of the 16 targets.

**Rights note.** NASM material may be used fully inside this private project,
including authoring textures and geometry from the panorama. Anything authored
from it is recorded in the derived-asset table in `reference/RESTRICTED.md`.
A measurement with a recorded capture method is a fact and carries nothing.

## Start now

Three material sets are unblocked. Each needs a measurement record before it
can go `runtime_ready`; no numeric PBR value is declared anywhere yet.

### PBR_CABIN_PAINTED_METAL
- [ ] Measure base colour, roughness and metallic response from the ingested photo set and the panorama
- [ ] Write `art/materials/cabin_painted_metal/MEASUREMENT.json` with `method` and `samples`
- [ ] Write `art/materials/cabin_painted_metal/PROVENANCE.json`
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

### Promote two geometry targets
Both cite only SEDR-DWG, which is ingested, so they already satisfy the
promotion gate and are sitting at `blocked_source` for no reason.

- [ ] `GEO_REENTRY_MODULE` → `ready_for_authoring`
- [ ] `GEO_ADAPTER` → `ready_for_authoring`

Checked: with both promoted the validator reports no error against either
target, so this is a one-line edit each, not hidden work.

## Blocked on one decision

### PBR_BARE_ALUMINUM
The museum object record lists the skin as beryllium and nickel alloy and the
conical section as Rene 41. The set is named for a material the spacecraft
does not use.

- [ ] Decide: rescope to the real skin material, split into two sets, or drop it
- [ ] Rename the target and its paths to match
- [ ] Then treat it as a normal material set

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
