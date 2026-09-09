# M1 acceptance — cabin blockout, reach validation, and first control circuit

This branch establishes the physical-coordinate foundation for Gemini cabin work and the first end-to-end cockpit control chain. It does **not** claim historical dimensional accuracy while crew-station rows in `reference/datum_sheet.md` remain TBD.

## Automated gates

- GUT suite passes headless in CI.
- `CabinBlockout` exposes a command-pilot seat anchor and design-eye datum.
- Design-eye Y matches the exported provisional `design_eye_height`.
- The three primary panel-plane nodes exist.
- All provisional cabin/panel dimensions are positive.
- The demo toggle publishes `demo.switch.on` through `Bus`.
- The demo electrical slice derives 0/24 V and `demo.lamp.powered` from the switch channel.
- The demo scene contains an interactable toggle and a bus-driven lamp.

## Desktop inspection

1. Run the project with no OpenXR runtime.
2. Confirm the HUD includes `M1A ESTIMATED GEOMETRY` and a centre `+` reticle.
3. Right-click to capture the mouse; inspect the two seat envelopes, three panel planes, and amber window proxies.
4. Confirm `R` recentres to the command-pilot position and WASD/Q/E motion remains constrained around that eye point.
5. Confirm the translucent reach envelope intersects the primary command-pilot work area.
6. Aim the centre reticle at the demo toggle on the centre panel and left-click.
7. Confirm the lever changes detent and the adjacent lamp illuminates.
8. Left-click again and confirm the lamp extinguishes.

## VR inspection

1. Start with OpenXR active and remain seated.
2. Recenter and confirm the tracked head lands at the command-pilot design eye without moving cabin geometry.
3. Inspect all three primary panel planes and both window proxies from the seat.
4. Record any panel region that requires leaning outside a realistic strapped-in envelope.
5. Capture at least one seat-view screenshot for comparison with Gemini cabin references.
6. Confirm the demo switch and lamp are positioned within the intended command-pilot work area. Direct hand actuation remains a separate XR-tools integration gate; do not count controller/hand interaction as complete yet.

## Exit criteria

The current slice may merge when automated gates are green, the desktop switch → Bus → 24 V → lamp chain works, and the scene is useful as a repeatable geometry/reach harness. Historical alignment and exact reach are **not** exit criteria yet; those become hard gates only after the corresponding datum-sheet values graduate from `[estimated]`/TBD to sourced values.

The remaining M1 interaction gate is direct OpenXR hand/controller actuation using `godot-xr-tools` plus the custom constrained-switch adapter described in `VR_INTERACTION.md`.
