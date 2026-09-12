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

## Presentation stand-ins (estimated, not M5A rows)

These live in `scenes/cabin/cabin_blockout.gd` so the seat-view is not empty
while FAM / FAM-PANEL / SEAT authoring is blocked. They do **not** promote
`GEO_PROPS`, `GEO_SEATS`, or any PBR row. Sizes are estimated presentation.

Seat-adjacent (done on PR #79):

- [x] Panel lips and 8 mm lettering
- [x] Gauge ticks / glass / numerals; FDAI case furniture
- [x] Seat cushions, webbing, buckle, stirrups
- [x] Headrest, armrests, arm-restraint loop
- [x] O2 hose + comm line + coupler
- [x] Attitude pistol grips
- [x] Centerline stowage bay + straps
- [x] Flood cans L/R + overhead
- [x] Hatch window frame + fastener ring
- [x] Maneuver T-handle
- [x] Outboard map cases
- [x] Periscope shroud
- [x] Pedestal flight-plan clip
- [x] Event-timer case / knobs
- [x] Overhead rear-view slab
- [x] Cabin props: food box, waste can, water gun, mic boom, helmet bag, camera can

Still not a stand-in and still blocked on the real pipeline:

- `GEO_CABIN_STRUCTURE`, `GEO_PANELS`, `GEO_CONTROLS_LIBRARY`, `GEO_INSTRUMENTS_LIBRARY`, `GEO_PROPS`
- `GEO_SEATS` / `SOFT_*` (need Blender + measured PBR)
- Heat-shield PBR decision
