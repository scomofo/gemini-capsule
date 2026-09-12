# GEO_PANELS authoring

Working install planes are the 2026-09-11 owner decisions. FAM-PANEL
Fig. 3-5 sheets 3–4 (SEDR 300 Vol. I printed pp. 3-23 / 3-24) is identity
and topology only.

## Create the first blend

From the repo root, Blender 4.x:

```bash
blender --background --python tools/blender/build_panels.py
blender -b art/panels.blend --python tools/blender/export_m5a_glb.py -- \
  --asset-id GEO_PANELS
python3 tools/validate_asset_pipeline.py
```

`build_panels.py` writes twelve plates + `DATUM_ROOT` + `QA_EYE_CMD`.
It does not place switches. Scale is 1 m. Plate names match
`CabinDatum.panels`.

## After the first export

1. Keep `art/panels.blend` on Git LFS.
2. Import FAM Fig. 3-5 as `REF_FAM_FIG35_S3` / `_S4`. Do not move owner
   centres to match the figure.
3. Add `DATUM_<control_id>` empties at cutout guesses if useful. Generated
   controls still live in `GEO_CONTROLS_LIBRARY` (blocked).
4. Promote the manifest row `ready_for_authoring` → `authoring` only once
   `art/panels.blend` and `art/provenance/panels.json` are both in tree.
5. `runtime_ready` needs `assets/models/panels.glb` and still is not a
   historical-accuracy claim.

## Godot

`cabin_blockout.gd` still emits `BoxMesh` plates. Instance
`res://assets/models/panels.glb` only after the export exists; keep the
generated boxes as fallback until that file is in tree.

## Do not

- Model toggles in this blend
- Raise `CabinDatum.reach` to hide a miss
- Stamp `[drawing]` on these numbers
- Treat FAM line art as millimetres
