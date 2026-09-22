# M3C panel geometry QA harness

The cabin calibration milestone remains open. The design eye point, primary
panel placements and other crew-station dimensions still lack SC-4-applicable
metric sources. This tool measures supplied evidence; it does not create it.

## Two different measurements

The original local-edge mode projects drawing endpoints through the **current**
panel transform, then intersects them with that same plane. It checks local
size/edge shape only: moving or rotating the whole panel cannot change that
round-trip result. It must not certify installation geometry.

Schema 2 adds an independent `reference_panel` pose. The tool projects drawing
edges from that pose and compares corresponding runtime/reference endpoints in
the cabin frame. This detects centre, tilt, toe and roll errors as well as size
errors. It reports:

- local edge offsets (the original size/shape diagnostic);
- independent endpoint distances, maximum/RMS error and centre displacement;
- current and reference panel poses, camera parameters, evidence gaps and scope;
- an SVG showing the current and reference envelopes.

The four edge endpoint orders are fixed: left/right bottom-to-top, bottom/top
left-to-right. These are rectangular **validation envelopes**, not claims that
the shaped physical panel silhouette or every control matches a drawing.

## Evidence and acceptance

`source_status: drawing` alone no longer produces PASS. A panel-envelope result
requires both an independent pose and an `evidence` object containing nonempty
`source_id`, `locator`, `effectivity_locator`, `frame_mapping`, `pose_locator`,
and `spacecraft: SC-4`. These are review declarations, not automatic verification
of the cited document. Review the source, dimensions, axis mapping and
applicability before supplying them.

- Missing declarations/pose or synthetic/estimated data: `CALIBRATION_ONLY`.
- Eligible independent envelope: `PANEL_ENVELOPE_PASS` or `PANEL_ENVELOPE_FAIL`
  against the explicit tolerance (strictly less than; equality fails).
- Missing/nonfinite measurements or invalid inputs cannot pass. The command
  rejects malformed vectors/cameras, nonpositive tolerances and geometry behind
  the camera with exit code 2.

`m3c_acceptance_eligible` is always false for this single-panel tool. A passing
panel envelope does not establish the eye point, reach, control layout,
hatch/window geometry, pressure vessel or camera-solved photo agreement.
`panel_envelope_acceptance_eligible` records the narrower declaration check.

## Independent pose input

Keep `drawing_edges_mm` as the four transcribed local edge segments. Add
`reference_panel` with `centre_m` (three cabin-frame coordinates) and explicit
`tilt_deg`, `toe_deg`, `roll_deg`. The basis order matches `CabinDatum`:
`Ry(toe) * Rx(tilt) * Rz(roll)`. Record how drawing coordinates map to this frame
in `evidence.frame_mapping`; never copy runtime estimates and call them an
independent source. Camera defaults remain the working eye and a pinhole model.
An unsolved photo/fisheye is not a dimensioned reference plane.

## Reproducible calibration checks

```bash
godot --headless --path . tools/panel_geometry_qa.tscn -- \
  tests/fixtures/panel_geometry_synthetic.json \
  build/m3c-qa/local.json build/m3c-qa/local.svg

godot --headless --path . tools/panel_geometry_qa.tscn -- \
  tests/fixtures/panel_placement_synthetic.json \
  build/m3c-qa/placement.json build/m3c-qa/placement.svg
```

The first recovers -12/+7/-4/+9 mm local offsets. The second has matching
600 × 600 mm envelopes but places the reference 100 mm aft: local size errors
are zero while placement error is 100 mm. Both remain `CALIBRATION_ONLY`.
CI executes both and uploads their reports/overlays. Unit tests also exercise
rotation error, the strict tolerance boundary and invalid input/evidence.

## Source handoff

The next dimensional input must supply a readable SC-4-effective installation
source with panel centre/orientation, dimensions, datum mapping and exact
locators. Then run this tool before changing `CabinDatum`. Eye/seat/hatch/window
sources and a solved photo comparison remain separate milestone requirements.
See [the September 22 calibration assessment](CABIN_CALIBRATION_20260922.md).
