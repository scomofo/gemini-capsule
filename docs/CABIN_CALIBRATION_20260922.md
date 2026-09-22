# Cabin calibration assessment — 2026-09-22

Baseline: PR #104, commit `208f31fc6e72b2b5c2f8bab102b8593e3894f3e5`,
with main still at `eda78441f0486b91b3431651eb97f7dcb1099150` when this work
started. This follow-up fixes the measurement/evidence path; it does not
promote the cabin geometry to historical calibration.

## Current dimensional evidence

| Component | Runtime/evidence status | What is still required |
|---|---|---|
| Whole-seat cant | 12° outboard / 8° forward; SEDR 300 III p. 3-3, already applied | Structural pivot/seat installation coordinates |
| Command eye and seat spacing | Owner working datum: (-0.42, 0.20, 0) m and 0.84 m | SC-4 design-eye and seat-reference dimensions |
| Primary panel planes | Owner working values with later estimated panorama fits | Independent SC-4 installation positions and orientations |
| Hatches/windows | Owner working dimensions | Clear-opening, hinge and window installation dimensions |
| Reach envelope | 0.95 m owner value derived to accommodate existing panels | Independent suited-crew anthropometric evidence |
| Gross envelope | 52-00103 Rev B transcription exists | It does not establish interior dimensions |

The current `CabinDatum` traceability tests still identify only the two seat-cant
fields as drawing/measured cabin rows. No field was graduated in this pass.
Existing owner decisions remain intact.

## Source retrieval and visual inspection

The NASA original [S65-29642](https://images-assets.nasa.gov/image/S65-29642/S65-29642~orig.jpg)
was retrieved and visually inspected on September 22. Its 850,393 bytes and
SHA-256 `b6643044fabed6efca89d1a69e90e11d0c5ee49e7c7039afdbcf078553dafc15`
match the repository's NASA-IMG source record. The close oblique crew view has
substantial suit/helmet occlusion and no solved camera; it cannot locate the
primary panel planes or determine centimetre-scale cabin dimensions. No metric
photo overlay or newly rendered scene comparison is claimed.

A targeted NASA NTRS API search for `"8635" Gemini` returned no records. The
broader `Gemini crew station` search located
[Crew station and extravehicular equipment, record 19660020342](https://ntrs.nasa.gov/citations/19660020342),
but its API record had no downloadable document attached. These results are
retrieval limits, not proof that Report 8635 is unavailable elsewhere. No new
crew-station dimensional source was obtained.

## Corrections made

The old panel QA harness used the runtime plane for both projection and inverse
measurement. A panel could move 100 mm and still show zero local size error.
Its `drawing` string could also produce a whole-M3C-sounding PASS without any
installation evidence. The updated harness measures independent reference
poses, requires explicit evidence declarations for its narrower panel-envelope
result, and keeps whole-cabin M3C ineligible.

Two panorama tests still expected 106 controls before CB8-14 and the 19 sequence
feeds were added. Their expected totals now reflect 126. All per-control
occlusion and shaped-face checks remain active, including the same two previously
documented visibility exceptions. The screenshot power-up now enables PLATFORM
so its commanded attitude reaches the FDAI under PR #104's dependency model.

## Validation and remaining milestone

Godot 4.4.1 headless: **31 tests / 953 assertions passed** across geometry math,
datum traceability, source intake, source ladder, panorama/controls and script
compilation. Both CLI calibration fixtures recover their expected 12 mm local
and 100 mm placement maxima; neither is accepted as historical evidence.
Malformed-camera and behind-camera CLI inputs exit 2 without producing a report.
No headset acceptance or newly rendered visual acceptance is claimed.

The next required artifact is a readable SC-4-applicable crew-station installation
source (Report 8635 remains a lead, not guaranteed dimensional authority), with
panel-plane and design-eye dimensions tied to a known datum. Cabin calibration
cannot close until those values and the seat/hatch/window relationships can be
traced and checked against photographs with appropriate camera/lens treatment.
