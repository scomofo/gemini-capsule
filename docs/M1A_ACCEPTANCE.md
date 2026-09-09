# M1A acceptance — cabin blockout and reach validation

M1A establishes the physical-coordinate foundation for Gemini cabin work. It does **not** claim historical dimensional accuracy while crew-station rows in `reference/datum_sheet.md` remain TBD.

## Automated gates

- GUT suite passes headless in CI.
- `CabinBlockout` exposes a command-pilot seat anchor and design-eye datum.
- Design-eye Y matches the exported provisional `design_eye_height`.
- The three primary panel-plane nodes exist.
- All provisional cabin/panel dimensions are positive.

## Desktop inspection

1. Run the project with no OpenXR runtime.
2. Confirm the HUD includes `M1A ESTIMATED GEOMETRY`.
3. Right-click to capture the mouse; inspect the two seat envelopes, three panel planes, and amber window proxies.
4. Confirm `R` recentres to the command-pilot position and WASD/Q/E motion remains constrained around that eye point.
5. Confirm the blue translucent reach envelope is centred below/behind the design eye and visually intersects the primary command-pilot work area.

## VR inspection

1. Start with OpenXR active and remain seated.
2. Recenter and confirm the tracked head lands at the command-pilot design eye without moving cabin geometry.
3. Inspect all three primary panel planes and both window proxies from the seat.
4. Record any panel region that requires leaning outside a realistic strapped-in envelope.
5. Capture at least one seat-view screenshot for comparison with Gemini cabin references.

## Exit criteria

M1A may merge when automated gates are green and the scene is useful as a repeatable geometry/reach harness. Historical alignment and exact reach are **not** M1A exit criteria; those become hard gates only after the corresponding datum-sheet values graduate from `[estimated]`/TBD to sourced values.
