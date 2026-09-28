# GEO_PANELS authoring

## Sources and current editable geometry

The 2026-09-11 owner decisions record the original working installation.
FAM-PANEL Fig. 3-5 sheets 3–4 (SEDR 300 Vol. I printed pp. 3-23 / 3-24)
support identity and topology. NASM interior photographs and the repository's
single panorama cube face support the later qualitative layout and equipment
fits; they do not supply metric installation coordinates or a solved camera.

The current installation is in `src/cabin/cabin_datum.gd`, with traceability
and confidence tags in `reference/datum_sheet.md`. The new panel contours
are native geometry in `src/cabin/cabin_panel_structure.gd`. Retained owner
dimensions remain owner working values; changed panel poses and contour
vertices are provisional estimates. The Blender datum table mirrors the
current installation. The delivered `art/panels.blend` and
`assets/models/panels.glb` are rectangular scaffolds built from that table
(regenerated 2026-09-28: ten plates at the current datum poses, wing roll
±11.4° included), and the runtime still replaces their shapes with the native
profiles.

The detailed source use, equipment limits and validation are recorded in:

- [Panorama layout pass](PANORAMA_LAYOUT_PASS.md)
- [Centre/right equipment pass](SC4_EQUIPMENT_DETAIL_PASS.md)
- [Overhead, side banks and lettering](SC4_BANK_DETAIL_PASS.md)
- [Hatch frame, upper header and seated visibility](HATCH_FRAME_VISIBILITY_PASS.md)
- [Instrument rims and hardware finish](SC4_HARDWARE_FINISH_PASS.md)
- [Seat padding, harnesses and inspection views](SC4_SEAT_FINISH_PASS.md)
- [Asset provenance](../art/provenance/panels.json)

## Historical GLB check and acceptance scope

The owner checked the legacy GLB installation seated from the command-pilot
eye on **2026-09-12**, with the centre plate near Godot Z = −0.72 m.
That GLB-only installation event supported the existing `runtime_ready`
manifest state. The event is retained in the provenance as a historical
check; its recorded centre position is not a replacement for the current
datum.

The manifest remains `runtime_ready` and maturity remains `blockout`.
The later native contours, changed installation, equipment and lettering
have no inherited headset acceptance from that event. This reconciliation
adds no acceptance promotion. Automated checks and desktop renders do not
establish historical dimensional accuracy, suited reach, headset readability
or Quest performance. No FAM overlay calibration or `source-modelled`
claim is made.

## Godot runtime

In the normal runtime path, `scenes/cabin/cabin_blockout.gd` first attempts
to instance `res://assets/models/panels.glb`. The resource must load as a
`PackedScene` and contain a named mesh for every `CabinDatum.panels` entry.
When it succeeds, the builder replaces each plate's mesh and installation
transform with `CabinPanelStructure.plate_mesh()` and
`CabinDatum.panel_transform()`. The legacy GLB's rectangular shapes and
old poses therefore do not define the visible current plates.

If the resource is missing, cannot load as a `PackedScene`, or lacks the
required panel meshes, the builder generates those same native profiles
directly. The fallback does not emit the old uniform `BoxMesh` plates.

An explicitly supplied `panels_scene` is an authoring/QA override: it retains
its own authored geometry and axes. Both imported and fallback paths keep
the named plate meshes, apply `CabinMaterials` `panel_face` /
`panel_unreachable`, and provide `panel_node(name)` attachment frames.
Those frames use the datum front plane, with local X/Y as panel coordinates
and +Z facing the crew.

The native equipment builders listed in the provenance supply the later
centre, right, overhead and side-bank visual detail. They do not turn passive
hardware into simulation controls. The right FDAI is a parked visual
placeholder and the ADDRESS/MESSAGE readouts are blank. The operational CSV
inventory and its bindings remain separate from these decorative meshes.

## Create or refresh the Blender scaffold

From the repo root, Blender 4.x:

```bash
blender --background --python tools/blender/build_panels.py
blender -b art/panels.blend --python tools/blender/export_m5a_glb.py -- \
  --asset-id GEO_PANELS
python3 tools/validate_asset_pipeline.py
```

`build_panels.py` writes twelve rectangular plates + `DATUM_ROOT` +
`QA_EYE_CMD` using `tools/blender/panels_datum.py`. It does not bake the
native contours or equipment and does not place switches. Scale is 1 m.
Plate names match `CabinDatum.panels`. A stacked-at-origin world box
(±0.28 m) is a failed build; refuse it. Keep `art/panels.blend` on Git LFS.

A refreshed scaffold is not a completed native-geometry authoring export.
The existing `GEO_CONTROLS_LIBRARY` remains blocked; passive equipment
detail does not promote that inventory or establish complete historical
control coverage.

## FAM overlay authoring

In `art/panels.blend`, use Image Empties named `REF_FAM_FIG35_S3` (sheet 3)
and `REF_FAM_FIG35_S4` (sheet 4), parented under `DATUM_ROOT`, at opacity
about 0.35. Scale the figure so panel labels roughly sit on the working
plates; do not treat that alignment as a metric survey or silently replace
the documented datums. No completed or calibrated overlay is claimed.

The source package lives under `reference/FAM-PANEL/`; do not commit a
cropped derivative without its own SOURCE.txt block. Optional
`DATUM_<control_id>` empties may record cutout guesses, but they do not
establish measured cutout locations.

## Remaining limits

Installation dimensions, profile depths, cutout locations and much of the
equipment inventory remain provisional or incomplete. Generic instrument
prefabs remain visual/functional proxies. The available reference does not
establish a replacement trapezoid window pane, a pressure-vessel inner mould
line or a flight-article hatch mechanism. Report 8635 is not claimed as
authority for this geometry.

- Do not model operational toggles in the scaffold blend.
- Do not raise `CabinDatum.reach` to hide a miss.
- Do not stamp `[drawing]` on estimated installation values.
- Do not treat FAM line art as millimetres or material/PBR evidence.
- Do not read `runtime_ready` as historical accuracy, overlay validation,
  source-modelled geometry or acceptance of the later native installation.
