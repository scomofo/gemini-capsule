# Panorama-guided cabin layout pass — 2026-09-15

The later [hatch-frame visibility pass](HATCH_FRAME_VISIBILITY_PASS.md)
supersedes this pass's uniform 105 mm frame section and overhead mounting
centre. It retains the aperture/window geometry and adds a formed upper
centre header. The dimensions and captures below record the earlier pass.

The later [seat finish pass](SC4_SEAT_FINISH_PASS.md) develops the padding,
harnesses and small hardware while retaining the seat installation. It also
replaces the obstructed seats-and-sills inspection camera.

The 2026-09-26 side-plate re-fit (`SC4_SOURCE_CHECKLIST.md`, "Side panel
plate re-fit") merges the left/right switch plates below into the side CB
plates, one plate per side at sheet 4's drawn frame, and replaces the side
bank backing box with a sill that follows that outline.

The later [cockpit functionality pass](COCKPIT_FUNCTIONALITY_PASS.md) replaces
16 passive overhead heads with live OAMS breakers and adds SEP SPCFT. Its
106-entry inventory, including the subsequent mechanical O2 RECOCK control,
supersedes the original 88-entry counts recorded below.

The previous finish pass improved materials and control attachment, but left
an incorrect cabin arrangement: overlapping rectangular forward plates,
two extra switch plates beneath them, no tall centre equipment bank, box
seats and shallow hatch borders. This pass changes that structure.

## References actually inspected

| Reference | What it supports | Limit |
|---|---|---|
| NASM `NASM-A19670209000-PANO.jpg`, 3400 × 3400 | Tall centre face beside the right forward instrument region; edge returns, rectangular instrument packages and opening rim | This file contains one stitched cube face. It is not a complete equirectangular panorama. The blue mask does not establish a glazing boundary or colour. |
| NASM `NASM2022-02298.jpg` | Wider relationship of centre tower, flanking panels and sloped pedestal | Museum camera pose is unsolved; no metric calibration. |
| NASM `NASM2022-02293.jpg` and `02299.jpg` | Twin seat shells, shoulders/headrests, cushions, harnesses, deep hatch sills and narrow centre console | Soft-goods shape and structural depth are qualitative fits. |
| SEDR 300 Fig. 3-5 sheet 3, S/C 4, p. 3-23 | Connected centre/wing/pedestal topology, wing silhouettes and instrument groups | Illustrated arrangement, not a dimensioned installation drawing. |
| SEDR 300 Fig. 3-5 sheet 4, S/C 4, p. 3-24 | Side switch/CB banks, overhead bank and water-management panel | Does not supply the new installation coordinates. |

The panorama and stills were materialized from the repository's LFS objects
and checked against their committed SHA-256 and size, as were both SC-4
figure sheets. The panorama digest is
`f3805440b62601e2fbfc47846f1bc6e4f51126c0f7a5f2b1ad0eebd8d890fe57`.
The associated XML uses `c%c` cube-face tile addressing. No 2:1 panorama
projection, image-derived metric scale or solved camera is claimed.

## Geometry and placement

- A tall shaped centre tower joins the pedestal and overhead bank.
- The instrument wings have shaped upper shoulders, outboard roll and deep
  carriers. Their inboard edges leave the sequence strip exposed.
- The left/right switch plates are now lower subdivisions of the side CB
  banks, with continuous backing, rather than floating below the centre.
- A narrow console and foot wells give the lower cabin its seat/leg-space
  structure. A centre spine sits between the hatch apertures.
- Seat shells have broad shoulders, headrests, pan guards, rails, cushions
  and harness webbing. The existing whole-seat installation cant is kept.
- Hatch openings have fixed deep frames, return flanges, seals and gussets;
  window lips follow the existing aperture and move with the hatch.
- 76 of the existing 88 control rows have corrected placements. IDs,
  channels, modes, types and source/confidence/status fields are preserved.
  See `SC4_PANORAMA_CONTROL_PLACEMENT.md` for the row-group/source mapping.

`CabinPanelStructure` is the editable native source for the new contours.
It replaces the older rectangular shapes of the delivered `panels.glb`
when that scaffold loads, and supplies the same geometry when it does not.
This avoids moving controls while leaving stale imported plates behind.
Explicit injected authoring/QA scenes retain their own geometry and axes.
The Blender datum table mirrors the current installation values, but the
old GLB and `.blend` are not represented as a completed new authored asset.

## Provisional dimensions

The current panel coordinates and rotations are in `reference/datum_sheet.md`.
Profile vertices in `CabinPanelStructure` are `[estimated]`, including the
55 mm face returns, deeper carriers and console/foot-well extents. They
are editable construction assumptions, not spacecraft manufacturing data.

Seat detail follows the existing pan/back datum and contains 350 triangles
per seat in five shared material surfaces. Cushion and webbing colours are
qualitative estimates from the NASM stills. Hatch frames use provisional
50 mm width, 105 mm depth and 105 mm corner radius. Narrow seal colour and
gusset positions are also estimated. The two builders record offsets next
to their geometry; they do not change the sourced 12° outboard / 8° forward
seat installation cant, the eye station or the existing window dimensions.

## Remaining limits

This is still blockout/provisional geometry. The centre environmental and
communications inventory, much of the pilot's instrument inventory and
the overhead/CB inventory remain incomplete. Many existing instrument
prefabs are generic shape/scale proxies. The pressure vessel is still a
simple conical envelope; the photos do not solve its inner mould line.
The hatch/window outline, seat placement and reach are not a new survey.
The fixed hatch frame adds interior structure; a complete pressure-vessel
hatch cutout and flight article latch/hinge mechanism remain future work.

Automated placement, visibility, binding and geometry checks plus desktop
renders support this review. They do not establish historical dimensional
accuracy, suited reach, headset readability or Quest performance acceptance.
No source maturity, asset-manifest acceptance state or historical coverage
is advanced by this pass.

## Validation

- Godot 4.4.1: **62 focused tests / 2,060 assertions pass** across cabin,
  datum traceability, imported attachment frames, materials, cockpit layout,
  control library, sequence behaviour and the new panorama regressions.
- The visibility probe checks actual transformed mesh triangles and solid
  box containment across the complete cabin for all 86 operational control
  faces. The two unchanged development helpers retain documented pre-existing
  seat occlusion. All ten sequence controls receive a separate regression.
  A fixture of the
  former overlapping plate confirms that the probe detects the original bug.
- All 88 control centres lie on their actual rendered front surfaces.
- Python datum parity checks include tilt, toe and the new wing roll.
  The local full Python suite has one asset-manifest failure caused by
  remaining LFS pointers in unrelated audio, exterior models and authoring
  maps; the other 164 tests pass. CI materializes the complete payload set.
- The synthetic M3C rectangle fixture follows the new 600 × 600 mm validation
  envelope and still recovers −12/+7/−4/+9 mm offsets. It measures calibration
  arithmetic only, not the new silhouette, and remains acceptance-ineligible.
- The six seated flight captures retain their existing camera and lighting.
  Two estimated exterior reference poses move clear of the newly modelled
  centre structure. Two additional `inspection_*` views use explicitly
  neutral lighting to review the assembly and seats/sills; they do not
  substitute for the flight-lighting views.

## Follow-on equipment pass

`SC4_EQUIPMENT_DETAIL_PASS.md` records the subsequent centre/right equipment
models, live quantity-face presentation and recessed hatch seal. It supersedes
the absence of those visual groups noted above; missing simulation behavior,
provisional geometry and historical coverage limits remain explicit.
