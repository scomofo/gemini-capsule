# Cockpit visual quality pass — 2026-09-15

This pass makes the existing cockpit assets read correctly from the seated
camera. It does not promote the blockout to a sourced production model.

## Changes

- Controls and lettering attach to each panel's **front datum plane**. An
  imported plate's modelling axes and its centre, 10 mm behind the front
  face, are no longer treated as cockpit attachment coordinates. Imported
  vertices and transforms, owner-approved datums, and `controls.csv` stay
  unchanged. `panel_node()` returns the attachment frame; `panel_mesh()`
  returns the authored render mesh.
- The pressure-vessel cutout shader retains the delivered cabin albedo,
  roughness and normal maps. Previously it copied the material's white
  multiplier without its albedo texture, washing out the interior. This
  uses the existing measured map set; no new material measurements or
  texture derivatives are introduced.
- Round gauges have eleven batched scale marks, three numerals and a small
  needle hub. Marks follow each instrument's existing display range and
  non-linear calibration. Power loss parks the needle without moving the
  printed scale. Typography and detail dimensions are provisional
  presentation choices, not recovered McDonnell face drawings.
- A delivered material must actually load as textures; unresolved LFS
  pointers retain the existing estimated fallback.

## Review and validation

Review the six fixed seat views and three reference viewpoints from
`tools/screenshot.tscn`, especially `forward`, `panel_close` and `right`.
Check control orientation, label occlusion, gauge contrast and wall tone.
The baseline is the `seat-views` artifact from PR #95 at `1b028fd`
([CI run](https://github.com/scomofo/gemini-capsule/actions/runs/34995019578)).

Local Godot 4.4.1 checks: 41 tests and 1,541 assertions passed across panel
mounting, material binding, cabin generation, cockpit layout and the
control library. The import regression uses deliberately rotated mesh
axes under a transformed cabin and verifies both world attachment frames
and preservation of authored geometry.

CI captures use the real Git LFS models. Screenshot generation now runs
alongside the long simulation suite, while both jobs must pass for a green
workflow. The Android SDK package correction is shared with #95 and #96.

Desktop images do not establish headset legibility or Quest frame-time
acceptance. Those gates and the manifest's maturity/status remain unchanged.
The broader seat, restraint, furniture and window work in #79 remains a
separate pass; this change does not replace the visual asset checklist.
