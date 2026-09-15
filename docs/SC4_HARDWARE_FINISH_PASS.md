# SC-4 instrument and hardware finish — 2026-09-15

This pass develops the surface detail of the approved hatch/layout baseline.
Panel poses, aperture geometry, the supported environmental header and the
overhead installation remain as recorded in `HATCH_FRAME_VISIBILITY_PASS.md`.

## Source use and limits

The repository's NASM A19670209000 panorama cube face resolves stepped lamp
barrels, dark amber lenses, metal toggle mounting nuts, rounded handles,
shaped dark instrument rims and slotted/cross-head fasteners. Its right-hand
attitude display has a curved face in a substantial square housing. SEDR 300
Fig. 3-5 sheet 3 supplies the existing equipment identities and adjacency.

Those references guide shape and finish qualitatively. They do not establish
the new chamfer sizes, lens curvature, fastener sections, material roughness
or instrument installation depths as measured flight-article dimensions.
No additional legends, readings or operational equipment are inferred from
ambiguous photographic details.

## Live round instruments

The previous cylindrical gauge backing is replaced with an annular rim:
outer wall, shallow outer chamfer, front edge and inner return. The 30 mm
outer radius, attachment frame, dial, printed-scale positions and needle
coordinates are retained. Normals are smooth around the circumference and
retain the changes in the machined section. The rim uses the existing shared
bezel material.

Round and vertical gauge numerals use more font raster samples at the same
physical size. Heavy outlines are removed so their strokes read as printed
ink. The values, unit conversions, calibrated marks, power-loss parking and
two-needle behavior retain the existing implementation.

## Centre equipment

The seven existing lamp bodies now have stepped bases, ribbed barrels and
convex dark amber lenses. Toggle bases have bevelled hex nuts, retained
orange collars and rounded rectangular tips. All of these parts remain
inside their preceding width, height and projection limits, including the
complete translated upper environmental group.

Tall instrument cases have continuous chamfered rims and inner returns
around the original recessed face artwork. Existing screws acquire shaped
heads and visible dark slots or crosses. Source artwork and UV registration
are retained; no illustrated scale gains a fabricated current reading.

The same eight surfaces carry the centre mesh. Its count increases from
5,816 to 8,776 triangles, with a 9,000-triangle regression ceiling. Estimated
roughness distinguishes the amber lenses (0.28), exposed hardware (0.36)
and painted/dark bodies (0.72). The lenses remain opaque and non-emissive.

## Pilot equipment

The pilot FDAI's earlier shallow conical face becomes a spherical cap, with
grid strips following the same curved surface. Smooth radial normals give
it a changing highlight across the globe. Its existing split face and parked
reference pose are retained; no attitude channels, new pointers, flags or
numeric readings are added.

The square housing has clipped corners and a chamfered edge, with a rounded
dark aperture lip and narrow metal ring. Existing selector paddles and
computer keycaps have restrained bevels within their previous extents.
The existing fastener locations acquire domed, slotted heads seated against
their individual housing faces.

The right equipment mesh increases from 2,878 to 4,812 triangles and retains
four material surfaces plus the same nine labels. The spherical cap contains
960 triangles; 304 grid triangles follow it at a 0.25 mm analytic offset.
The full equipment mesh's maximum projection is 39.65 mm. These are geometry
budgets, not measured headset frame times.

## Verification

Godot 4.4.1: **110 focused tests / 3,676 assertions pass** across 19 scripts.
All **23 focused Python checks** pass. The Godot run includes complete
test-script compilation, checkpoint recovery, the existing control library,
linear/round gauges, lettering, both-seat bank sightlines and hatch clearance.
No script parse failures or ignored test scripts occurred.

- The new rim regression checks its open aperture, outward face winding,
  retained 60 mm diameter and two-needle sweep. A separate installed-cabin
  audit checks all five round gauges from their relevant design eyes: none
  of 495 tick-centre/end/corner samples is hidden by its own bezel.
- All 86 operational control sightlines and 88 inventory rows are retained.
  Both seated views of the overhead/environmental banks and the complete
  environmental-group hatch-clearance envelope continue to pass.
- The updated actual-glyph audit reports zero contour spills, caption
  overlaps or neighbouring-hardware overlaps among 74 external captions
  and 181 visible functional meshes.
- Direct indexed-buffer inspection confirms the pilot cap's curvature,
  conforming grid, outward winding and depth bound. This avoids the rounded
  coordinates returned by Godot's mesh-face convenience method.
- Eighteen desktop captures rendered successfully at 1152 × 648. Review
  covered the centre and pilot instrument close views, the seated flight
  view, the forward assembly and the closed-hatch command view. Comparisons
  use the preceding hatch-pass captures with matching cameras and lighting.
  Separate neutral centre-asset close views confirm the barrel, lens, rim
  and fastener shapes; those isolated views are not visibility evidence.

## Material and acceptance scope

Delivered panel and wall albedo, normal and roughness maps remain unchanged.
The native panels already have the tangent data needed by those materials;
there is no missing-map fix or global paint recolouring in this pass. Flight
and inspection lighting remain unchanged.

Hardware stays passive unless it was already an operational inventory row.
The pilot attitude display remains parked, and the computer's ADDRESS/MESSAGE
readouts remain blank. Provisional geometry and desktop review do not confer
historical dimensional accuracy, new headset acceptance or Quest performance
acceptance.
