# SC-4 seat padding and harness finish — 2026-09-15

This pass develops the seats installed by the
[panorama layout pass](PANORAMA_LAYOUT_PASS.md). It follows the
[instrument and hardware finish](SC4_HARDWARE_FINISH_PASS.md) without
changing panel, hatch, seat or design-eye installation coordinates.

## Reference and scope

Repository photographs `reference/NASM/NASM2022-02293.jpg` and
`NASM2022-02299.jpg` show pale shaped padding, dark head pads, loose woven
straps and small metal adjusters. These support shallow cushion contour,
narrow perimeter binding and draped webbing. The diamond quilting visible
behind the seats belongs to the surrounding insulation; it is not copied
onto the pale cushions.

The photographs are qualitative shape references. Cushion crown, edge
sections, strap paths, buckle details and material colours remain estimated.
Museum wear does not establish a flight finish, and the new details do not
claim dimensioned ejection-seat hardware or a verified harness mechanism.

## Geometry

Pale pan/back cushions gain shallow contoured faces and narrow dark binding
inside their prior outlines and depth bounds. Crown relief is at most 8 mm;
the rest of the pad depth remains a firm core. The dark head pads gain a
restrained rounded edge. Existing estimated colours and roughness are
retained; no new texture maps or wear patterns are introduced.

Four continuous thin ribbons replace the separate rigid strap segments.
They follow the established routes and widths, with 2 mm upward adjustments
at the shoulder and lap landing points to keep their edges clear of the
cushion. Continuously transported ribbon frames avoid an axis flip near the
horizontal lap tips. Small open rectangular
shoulder adjusters and a slotted lap buckle replace solid hardware proxies.
These remain visual approximations, without a modelled release mechanism.

The details remain one indexed mesh per seat using five shared material
surfaces: 3,064 triangles per seat, up from 350 in the published baseline.
The regression ceiling is 6,000 triangles and seven surfaces. These are
geometry budgets, not measured headset frame times.

Both seats retain their existing parent, Pan, Back and DesignEyePoint
transforms, including the sourced 12° outboard / 8° forward installation
cant. Padding follows the existing shaped outlines. Rails, broad guards,
control placement, reach radius and shoulder reference remain unchanged.
All added hardware is passive visual geometry.

## Inspection cameras

The previous seats-and-sills inspection pose stood outside the left hatch.
The corrected outward-opening hatch leaf obstructed it. Its replacement
looks aft from inside the cabin with both real leaves open 90°. Two new
close views inspect each back, harness and adjacent bank; these intentionally
crop the cushion fronts. The wider view shows both seat pans.

| View | Cabin-frame position (m) | Target (m) | Vertical FOV |
|---|---|---|---|
| Both seats and sills | `(0, .40, -.40)` | `(0, .06, .28)` | 80° |
| Command seat | `(-.36, .35, -.45)` | `(-.42, .12, .30)` | 70° |
| Pilot seat | `(.36, .35, -.45)` | `(.42, .12, .30)` | 70° |

These are geometry-review cameras, not solved historical camera poses.
All physical cabin geometry is present. The six seated flight cameras and
their lighting remain unchanged. Comparison captures rebuild the published
preceding seat mesh and the current mesh in the same cabin with identical
camera poses and neutral inspection lighting; the former obstructed view
is not used as the visual baseline.

## Verification

Godot 4.4.1: **115 focused tests / 3,709 assertions pass** across 20 scripts.
All **23 focused Python checks** pass. There are no script parse failures
or ignored test scripts.

- Five new seat tests preserve both installed frames and Pan/Back/eye
  transforms, including after repeated rebuilds under a transformed cabin.
  They check deterministic buffers, shared materials, one bounded mesh per
  seat, no new collision/input shapes, finite faces and consistent normals.
- Actual cushion vertices remain within the preceding envelopes. Surface
  probes confirm physical crown and no penetration at sampled webbing
  vertices and triangle centres. Four connected closed ribbons retain thin
  sections; torn joins, uncapped ends and flipped normals fail the tests.
- A separate raw-triangle check finds zero webbing/cushion crossings across
  all 992 webbing triangles in the shared installed-seat geometry. The
  checks caught and resolved the initial lap-frame flip and sub-millimetre
  cushion clipping before publication.
- Existing checks retain all 86 operational control sightlines, the 88-row
  inventory, both-eye bank visibility, hatch clearances, gauge behaviour,
  lettering and checkpoint recovery. The same two development helpers keep
  their previously documented seat occlusion; no exclusions are added.
- Matched before/after captures cover both seats and each close view. Review
  confirms continuous harnesses, visible adjusters and clean head-pad shading.
  All 20 full-cabin desktop captures render successfully at 1152 × 648.
  Review includes the repaired both-seat view, seated forward view and
  closed-hatch pilot overhead view. The six flight cameras retain their
  preceding poses and lighting.

## Acceptance limits

Delivered paint maps and flight lighting remain unchanged. The seat pass
does not advance asset maturity or establish historical dimensional
accuracy, suited reach, headset readability or Quest performance acceptance.
