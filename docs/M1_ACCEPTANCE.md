# M1 acceptance — cabin blockout, reach validation, and first control circuit

Adapted from the checklist in PR #3 to this branch's implementation. This
does **not** claim historical dimensional accuracy while crew-station rows
in `reference/datum_sheet.md` remain `[estimated]`.

## Automated gates (CI)

- GUT suite passes headless.
- `CabinBlockout` generates every named node from `CabinDatum`
  (`tests/unit/test_cabin_blockout.gd`).
- Every panel plane faces the crew; every command-pilot panel is within the
  shoulder reach radius; every panel corner lies inside the pressure vessel.
- Every `CabinDatum` field has a tagged row in `reference/datum_sheet.md`,
  and the seats carry the sourced 12° outboard / 8° forward installation
  cant (`tests/unit/test_cabin_datum_traceability.gd`).
- The toggle publishes its position only through `Bus`; `electrical.gd`
  derives bus voltage and lamp state from it; the lamp subscribes through
  the bus (`tests/unit/test_control_chain.gd`).

## Desktop inspection

1. Run the project with no OpenXR runtime.
2. Right-click to capture the mouse; inspect both seats (eye-point marker
   spheres), both hatches with window openings, and all twelve panel plates.
   Unreachable (pilot-side) plates are tinted red-brown.
3. Confirm `R` recentres to the command-pilot eye point and WASD/Q/E motion
   stays within the seat volume.
4. Left-click MAIN BATT A on the left switch panel; the bus lamp beside it
   lights. Click CABIN LIGHTS; the cabin light comes on. Click again to
   extinguish.
5. Mouse wheel over a switch pushes it up or down without cycling.

## VR inspection

1. Start with OpenXR active, seated.
2. Recentre and confirm the tracked head lands at the command-pilot eye
   point without cabin geometry moving.
3. Touch every reachable panel plate from the seat; record any that need
   leaning outside a strapped-in envelope.
4. Push a fingertip down through the MAIN BATT A lever: it should flip only
   when the finger crosses the lever, never on hover; the lamp lights.
5. Capture a seat-view screenshot for later comparison with cabin
   references (`tools/screenshot.tscn` gives the desktop equivalent).

## Exit criteria

M1A and M1B may be considered complete when the automated gates are green
and the desktop chain works. VR fingertip actuation on hardware is the
remaining M1B gate. Historical alignment (M1C) becomes a hard gate only
after the datum-sheet rows graduate from `[estimated]` to sourced values.
