# M3C panel geometry QA harness

M3C remains source-blocked for the command-pilot design eye point and primary
panel-plane dimensions. This harness is intentionally separable from those
values so the projection, overlay and measurement path can be validated now
without turning a photo fit into geometry authority.

## Contract

A drawing transcription supplies the four physical panel-edge segments in the
panel's local XY plane, in millimetres. The harness:

1. takes the current panel transform from `CabinDatum`;
2. projects both the current blockout rectangle and the transcribed drawing
   edges into a documented seat-view pinhole camera;
3. writes an SVG overlay for visual QA;
4. ray-intersects the projected drawing endpoints back onto the physical panel
   plane; and
5. reports endpoint, mean, skew, RMS and maximum edge offsets in millimetres.

The inverse projection in step 4 is important: the acceptance number is a
physical panel-plane error, not a pixel error that changes with viewport size
or FOV.

`source_status` is part of the acceptance boundary:

- `synthetic` and `estimated` always produce `CALIBRATION_ONLY`;
- only `drawing` can produce `PASS` or `FAIL` against the requested tolerance.

This is the mechanical guard against tuning the blockout to an unsolved photo.
The current M3C target remains **< 10 mm only after the relevant SC-4 drawing
and camera/datum inputs are source-backed**.

## Synthetic calibration run

```bash
godot --headless --path . tools/panel_geometry_qa.tscn -- \
  tests/fixtures/panel_geometry_synthetic.json \
  build/panel_geometry_qa.json \
  build/panel_geometry_qa.svg
```

The fixture deliberately moves the four edges by -12, +7, -4 and +9 mm. The
report must recover those physical offsets after perspective projection and
must say `CALIBRATION_ONLY`, even though the numerical pipeline is working.

## SC-4 handoff

When a dimensioned SC-4 panel drawing is acquired and transcribed:

- create a QA spec with the exact source ID used by the reference library;
- set `source_status` to `drawing` only after provenance/effectivity review;
- transcribe edge endpoints directly from the drawing datum in millimetres;
- use a source-backed command-pilot eye/camera pose; and
- keep the generated JSON/SVG with the review evidence.

Do not adjust `CabinDatum` from the overlay first. A failing report identifies
which edge/datum needs source reconciliation; it is not permission to eye-fit
the panel.
