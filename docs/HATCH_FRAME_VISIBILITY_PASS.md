# Hatch frame and overhead visibility pass — 2026-09-15

The earlier interior pass placed a uniformly deep frame around each hatch.
It hid the overhead bank and upper environmental equipment. Closed leaves
also intersected parts of that equipment. This pass checks the installed
assemblies together instead of treating an isolated bank render as proof of
seated visibility.

## Reference and scope

The repository NASM panorama cube face shows the upper environmental panel
beside a formed aperture rim. NASM2022-02293, 02298 and 02299 corroborate
stepped sheet returns, local brackets, a deeper outboard sill, a narrow seal
and a common inboard carrier. They do not establish a uniform 105 mm beam
section or a measured overhead mounting plane. The panorama's blue region
is a mask; it supplies neither a window boundary nor glazing dimensions.

SC-4 Fig. 3-5 sheets 3 and 4 supply equipment identity and arrangement.
Neither those illustrations nor the museum photographs are a metric
installation survey. All new profile dimensions and equipment offsets in
this pass remain provisional estimates.

## Formed hatch frame

The forward, aft and inboard frame runs now use a 24 mm return depth. They
blend into the retained 105 mm outboard sill and its local brackets. The
inner return follows that changing depth instead of forming a second deep
beam. Folded surface normals are recalculated for the resulting geometry.
The rounded aperture, seal channel and window-lip coordinates are retained.

The opening-angle sign also needed correction: a positive angle previously
rotated both leaves into the cabin. Positive angles now open them outward.
Closed transforms, hinge locations, leaf geometry and window apertures are
unchanged. The screenshot tool follows the same corrected convention.

## Overhead working mount

The bank retains its 360 × 340 mm working envelope and 68.5° tilt. Its centre
changes from `(0, 0.615, -0.3556)` to `(0, 0.5262, -0.2400)` metres. This is
approximately 125 mm along the cabin-facing normal plus 75 mm along panel
local +Y, rounded to the recorded coordinates. In the cabin frame it moves
88.8 mm down and 115.6 mm aft, toward the crew.

The new mount places the whole plate and its hardware beneath the shared
carrier rather than through the closed leaves. These offsets are a
construction fit, not a new drawing measurement or owner-approved datum.
The original owner's working centre `(0, 0.4572, -0.3556)` remains in the
historical datum record. Restoring that height with the later bank envelope
hid the environmental panel, so it was not used as a complete fix.

## Supported environmental header

The complete upper environmental group moves 20 mm down and 60 mm toward
the crew in centre-panel coordinates. Its source artwork is evaluated before
that translation, keeping the printed legends aligned with the existing
subplate, nine toggles and seven lamps. Lower equipment and operational
control coordinates remain unchanged.

The centre structure now supports this group with a formed header. The
original face stays planar through local Y = 0.4075 m; a short ledge reaches
the 60 mm standoff at Y = 0.4105 m. The top ends at Y = 0.496 m, with clipped
shoulders. The face and returned carrier provide 4 mm total depth behind
the header; their deeper lower sections taper before the ledge. The upper
bridge joins the new header edge to the relocated overhead plate. Extending
the earlier deep carrier behind the raised group would recreate the hatch
intersection, so the backing is checked as actual rendered triangles.

## Verification

Godot 4.4.1: **109 focused tests / 3,470 assertions pass** across 19 scripts,
including checkpoint recovery and the complete test-script compilation
guard. All **23 focused Python checks** pass for datum parity, provenance,
source restrictions, panel staging and preflight behavior.

- Both unchanged design eyes have unobstructed rays to 93 overhead sample
  points: all 64 heads (lever tips since the lever pass), four guard points, ten rail stations and 15
  tether points. All 16 upper environmental toggle/lamp targets also clear
  the complete cabin structure with both hatch leaves closed.
- Conservative volumes enclose the complete overhead plate/hardware and
  upper environmental group. Grown by 1 mm, they clear hatch geometry at
  0°, 15°, 30°, 45°, 60°, 75° and 90°. The overhead envelope also clears the
  centre spine and stays within the provisional pressure vessel.
- Actual indexed surface triangles of the centre plate, carrier and bridge
  do not intersect the closed leaves, frame, seal, lips or brackets. A
  separate leaf-containment check catches fully enclosed vertices. The old
  flat header is retained as a positive regression fixture and intersects
  both closed forward leaves.
- Rays confirm a supporting face behind the environmental subplate; shared
  vertices confirm the bridge connection. Every existing centre control
  retains its original planar attachment face. All 86 operational control
  sightlines pass; the same two development helpers retain their documented
  pre-existing seat occlusion. All 88 CSV rows remain unchanged.
- Eighteen 1152 × 648 desktop captures rendered successfully. Review covered
  the forward assembly, environmental header, overhead installation, flight
  up/window views and two new closed-hatch captures from the command and
  pilot design eyes. The existing six seated flight cameras and lighting are
  unchanged; new inspection views use neutral inspection lighting.

The whole-volume opening checks are sampled every 15°. The detailed centre
support triangle check covers the closed state. These checks do not establish
continuous swept-solid clearance for the entire mechanism.

## Acceptance limits

The historical 2026-09-12 GLB headset check remains scoped to that earlier
installation. Native geometry, the new working mount and passive equipment
do not inherit headset acceptance from it. Desktop ray and mesh checks do
not establish historical dimensions, suited reach, readable headset text,
continuous swept-solid clearance or Quest frame time.

The pressure vessel remains a provisional conical envelope. Flight-article
latches, pressure seals, ejection mechanics and the complete hatch mechanism
are not simulated by this visual geometry. Operational control inventory,
channels and behavior remain separate from the passive equipment.
