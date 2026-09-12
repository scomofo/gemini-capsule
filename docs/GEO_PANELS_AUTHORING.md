# GEO_PANELS authoring

Working install planes are the 2026-09-11 owner decisions. FAM-PANEL
Fig. 3-5 sheets 3–4 (SEDR 300 Vol. I printed pp. 3-23 / 3-24) is identity
and topology only.

## Create or refresh the blend

From the repo root, Blender 4.x:

```bash
blender --background --python tools/blender/build_panels.py
blender -b art/panels.blend --python tools/blender/export_m5a_glb.py -- \
  --asset-id GEO_PANELS
python3 tools/validate_asset_pipeline.py
```

`build_panels.py` writes twelve plates + `DATUM_ROOT` + `QA_EYE_CMD`.
It does not place switches. Scale is 1 m. Plate names match
`CabinDatum.panels`. A stacked-at-origin world box (±0.28 m) is a failed
build; refuse it.

## After the first export

1. Keep `art/panels.blend` on Git LFS.
2. Import FAM Fig. 3-5 as `REF_FAM_FIG35_S3` / `_S4`. Do not move owner
   centres to match the figure.
3. Add `DATUM_<control_id>` empties at cutout guesses if useful. Generated
   controls still live in `GEO_CONTROLS_LIBRARY` (blocked).
4. Manifest row is `authoring` while blend + provenance exist.
5. `runtime_ready` needs the GLB seated in Godot with the BoxMesh fallback
   gone, and still is not a historical-accuracy claim.

## Godot

`cabin_blockout.gd` instances `res://assets/models/panels.glb` when that
file loads as a PackedScene and every `CabinDatum.panels` name is present.
Otherwise it emits `BoxMesh` plates. Either path keeps `panel_node(name)`
and applies `CabinMaterials` `panel_face` / `panel_unreachable`.

After `git lfs pull`, look from the command-pilot eye. Centre plate should
sit near Godot Z = −0.72 m. If the GLB is rotated or doubled, fix the
instance, not the datum.

## FAM overlay (authoring hour two)

In `art/panels.blend`, Image Empty named `REF_FAM_FIG35_S3` (sheet 3) and
`REF_FAM_FIG35_S4` (sheet 4). Parent under `DATUM_ROOT`. Opacity ~0.35.
Scale the figure so panel *labels* roughly sit on the owner plates; do not
translate the plates to the figure. Source file lives under
`reference/FAM-PANEL/` — do not commit a cropped derivative without its
own SOURCE.txt block.

## Do not

- Model toggles in this blend
- Raise `CabinDatum.reach` to hide a miss
- Stamp `[drawing]` on these numbers
- Treat FAM line art as millimetres
- Promote to `runtime_ready` until the headset check
