# Art Pipeline

## 1. Tools and formats

- Blender 4.x, one `.blend` per major assembly under `art/` (LFS):
  `reentry_module.blend`, `adapter.blend`, `cabin_structure.blend`,
  `panels.blend`, `seats.blend`, `controls_library.blend`,
  `instruments_library.blend`, `props.blend`.
- Export **glTF 2.0 (.glb)** into `assets/models/` with a documented
  export preset (Y-up, +Z forward in Blender = −Z forward in Godot via the
  exporter; apply transforms; tangents on).
- Textures: PNG or KTX2 (Basis) for standalone builds; 4K for the main
  panel sets, 2K for structure, 1K for props.
- Scale: 1 Blender unit = 1 m. All drawings are in inches; a scene-wide
  "reference" collection holds the imported drawings scaled correctly.

## 2. Workflow from drawings

1. Import each drawing (inboard profile, panel layout, section views) as an
   image empty in Blender, scale it using two known dimensions, and lock it
   in a `REF_` collection.
2. Model the **datum**: a set of empties at every station number listed in
   `reference/datum_sheet.md`. These are exported as nodes so the Godot
   scene can place sub-assemblies by station.
3. Model in this order: pressure vessel → frames and hatch sills → windows
   and hatches → seat rails and seats → panel planes → panel cutouts →
   controls → props.
4. Panels: model the plate with all cutouts; place controls using
   `tools/place_controls.py` (Blender script) reading `controls.csv`
   with per-control `panel, x_mm, y_mm, rotation` values. Manual
   placement is only for items lacking coordinates (confidence C/D),
   and those get flagged with a red material in the QA view.
5. QA overlay: `tools/overlay_render.py` renders orthographic views of the
   model at the same scale as each drawing and produces a difference
   image; discrepancies over 1 cm are logged.

## 3. Materials

- PBR metal/rough. Cabin interior: the Gemini cabin was largely
  grey-green (a characteristic mid-grey with green tint) and black
  panels with white engraved lettering. Verify against colour photos
  (NASA-IMG S65-xxxx) rather than museum exhibits, which have faded.
- Panel lettering: vector-engraved text, baked to a normal + albedo layer
  from an SVG generated from `controls.csv` labels (`tools/panel_labels.py`)
  so that labels are legible at VR resolution and match the spec exactly.
- Instruments: needles and dials as geometry; dial faces as texture with
  vector-generated scale markings.
- Windows: three panes, correct thickness, slight tint, a subtle
  refraction shader on the outer pane; inside-face reflections of the
  lit panels visible at night.
- Exterior: the Rene 41 shingles (dark oxidised bluish-grey) on the
  re-entry module, the white-painted adapter with black stripes as flown
  on the reference mission, the ablative heat shield.

## 4. Level of detail and budget

| Asset | Triangles (approx.) | Notes |
|---|---|---|
| Cabin structure | 150k | Visible frames and interior skin only |
| All panels with controls | 400k | Switches ~200 tris each at LOD0, breakers ~100 |
| Seats and crew (empty suits optional) | 120k | |
| Exterior | 100k | Seen mainly through windows and in external view |
| Earth | 50k + LOD | Shader-heavy rather than geometry-heavy |

PC VR target: ≤ 1.5 M tris on screen, ≤ 150 draw calls after batching,
≤ 4 GB VRAM. Standalone target: half that, with LOD1 panels.

## 5. Audio

- Foley: individual switch and breaker samples (record real aviation
  toggles/breakers), hatch handle, seat creaks.
- Thrusters: OAMS/RCS pulses as short transients with cabin resonance
  (they were felt and heard as thumps).
- Ascent: Titan II hypergolic ignition rumble, staging bang, the
  characteristic "pogo" oscillation is optional/cosmetic.
- Re-entry: airflow build-up, chute deployment shocks, splashdown.
- Comms: CAPCOM audio from TRANS, either synthesised or read by a voice
  actor; radio bandpass filter and squelch.

## 6. Provenance

Every asset directory contains `PROVENANCE.md` listing the reference IDs
it was built from and any dimensions that were estimated.
