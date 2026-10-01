# Gemini IV Seat-View and Interior Photo Set

This is a deliberately small validation set for M1C/M3C. The goal is not to collect every Gemini IV image; it is to maintain a few identified views whose hardware/configuration and optical limitations are understood.

Photos are **cross-checks**, not the dimensional source of truth. Drawing geometry should be established first, then these images should expose camera/seat/window/panel inconsistencies.

## Tier A — actual Gemini IV flight spacecraft

### S65-29642 — crew in spacecraft before liftoff

NASA image record / gallery description: astronauts Edward H. White II and James A. McDivitt inside Gemini IV awaiting liftoff, 3 June 1965.

Useful for:

- seat spacing and relative head/shoulder position;
- harness/seat envelope;
- window relationship to suited crew;
- visible panel/console relationship in the actual SC-4 cabin.

Cautions:

- camera is not at the command-pilot design eye point;
- suited crew occlude significant geometry;
- at least one widely circulated derivative is documented as **horizontally flipped**. Validate left/right orientation against the NASA original before any overlay.

NASA gallery: https://www.nasa.gov/gallery/gemini-iv/
NASA image article: https://www.nasa.gov/image-article/gemini-iv/
NASA image-details identifier: `S65-29642`.

### Gemini IV prelaunch close-up — McDivitt foreground, White beside him

NASA article: https://www.nasa.gov/image-article/gemini-iv-prelaunch/

Useful for:

- actual flight-hardware surface/label/stowage cross-check;
- close crew-to-panel relationship;
- seat/harness/helmet clearance.

Cautions:

- close camera position creates perspective exaggeration;
- not suitable as a metric overlay without solving camera pose/FOV.

### S65-30548 — Ed White onboard during the mission

NASA/JSC identifier: `S65-30548`, Gemini IV in-flight.

Useful for:

- actual in-flight cabin configuration;
- stowage and operational clutter that may differ from prelaunch photography;
- cabin lighting/material appearance;
- pilot-seat local geometry.

Caution: this is not a controlled seat-view calibration photograph.

### S65-30549 — Ed White onboard during the mission

NASA/JSC identifier: `S65-30549`.

Use as a second in-flight cross-check to avoid overfitting the model to one camera angle.

## Tier B — Gemini IV simulator / training views

### S65-29650 / 65-H-274 — fisheye crew view

NASA: https://www.nasa.gov/image-article/fisheye-view-of-gemini-iv-spacecraft-crew/

Photo ID: `S65-29650`; alternate ID `65-H-274`.

Description: James McDivitt and Ed White inside the Gemini-4 spacecraft/simulator during simulated exercises at Pad 19.

Useful for:

- broad simultaneous view of crew, panels, windows and cabin enclosure;
- left/right seat relationship;
- identifying which regions should be visible from near the crew eye line;
- qualitative reach/occlusion review.

Cautions:

- **fisheye distortion is severe**; never use a raw 2D overlay for centimetre claims;
- simulator configuration may differ from flight hardware;
- use only after a lens model/camera solve if doing quantitative comparison.

### S65-27493 — Gemini Crew Simulator, 7 May 1965

Photo ID: `S65-27493`.

Description: McDivitt and White training in a Gemini Crew Simulator at Cape Kennedy.

Useful for:

- suited seated posture;
- hand/arm reach context;
- simulator control visibility and training ergonomics.

Cautions:

- simulator, not flight article;
- useful for ergonomics, lower authority for labels/detail/configuration.

### S65-05971 — EVA training view from inside

NASA identifier: `S65-05971`.

Training image showing Ed White performing EVA practice with view from/through the Gemini cabin/hatch.

Useful for:

- hatch clear opening and visual obstruction cross-check;
- approximate command-pilot camera relationship to an open hatch;
- suited-body clearance.

Caution: training configuration.

## Tier C — exterior/window context

### S65-29766 and S65-30431 series — EVA

These are not cabin seat views, but they are valuable for:

- exterior window/hatch frame appearance;
- relationship of the hatch/window to the re-entry module surface;
- material/finish cross-check;
- window-view world validation context.

NASA Gemini IV gallery: https://www.nasa.gov/gallery/gemini-iv/

## Rendered counterparts

`tools/screenshot.tscn` writes, besides the seat views, one render per
canonical photo from an estimated camera pose: `ref_s65_29642_hatch_down`,
`ref_s65_29650_fisheye_aft` (120° vertical FOV, still a rectilinear
projection, so compare framing only) and `ref_s65_30548_across`. The poses
in `tools/screenshot.gd` are guesses at where the photographer stood and
exist for side-by-side qualitative review; replace them with solved
cameras before any dimensional claim. The capture tool opens both hatches
to 90° for all three counterparts. That is a capture assumption; establish
the photograph's hatch state before using the in-flight view to infer a
window installation discrepancy.

## Validation protocol

For every photo used in M1C/M3C QA, record:

1. photo ID;
2. actual flight article vs simulator/training article;
3. date and mission phase;
4. known/unknown camera/lens;
5. whether the image has been mirrored/cropped/rotated by a derivative source;
6. which features are being compared;
7. whether comparison is qualitative or quantitatively camera-solved.

### Do not use a photograph to establish a dimension when:

- a dimensioned drawing exists;
- the lens/FOV is unknown and perspective matters;
- the image is fisheye and no lens model is applied;
- crew/equipment deformation or soft goods obscure the anchor points;
- the image is a simulator and flight-hardware applicability is uncertain.

## Proposed M3C canonical comparison set

Use these four as the minimum recurring visual regression set:

1. `S65-29642` — actual prelaunch SC-4, two crew;
2. Gemini IV prelaunch close-up — actual flight cabin detail;
3. `S65-30548` or `S65-30549` — actual in-flight configuration;
4. `S65-29650` — wide fisheye simulator view, qualitative only unless lens-solved.

That set intentionally mixes real hardware and a broad simulator view while keeping their evidence roles separate.

## Acquisition status

**Ingested 2026-09-10.** The original-resolution files are stored in the project reference library under `reference/NASA-IMG/` with retrieval URLs, dates and SHA-256 checksums in `reference/NASA-IMG/SOURCE.txt` (via `tools/ingest_reference.py`): `S65-29642`, `S65-29650`, `S65-30548` (required set) plus optionals `S65-30549` and `S65-27493`. `S65-05971` was not found in the images.nasa.gov library and remains open. The intake contract status is `ingested_pending_seat_view_overlay_qa` — the overlay itself is the next step, and per the intake rules these photos constrain appearance/orientation QA but are never an unsolved metric authority.
