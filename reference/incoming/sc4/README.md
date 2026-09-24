# SC-4 incoming candidate package

These files are preserved as candidate research input. They are **not** authoritative runtime data and their internal `Historical` / `FLIGHT-VALIDATED` labels have not been promoted into the project's confidence/status system.

See `docs/SC4_CANDIDATE_DATA_RECONCILIATION.md` for conflicts, required source locators and the promotion sequence.

## M1C cabin source handoff

Primary installation documents are not obtainable (owner decision
2026-09-24). The working basis is the dimensions register,
`cabin/REQUIRED_DIMENSIONS_REGISTER_v2.md`, with its evidence under `cabin/`; the
owner-facing work list is `docs/SC4_SOURCE_CHECKLIST.md`. Evidence for the
register belongs under `cabin/` with a `SOURCE.txt` and SHA-256.

The remaining historical cabin-calibration rows are blocked on source files that are not available in this environment. Use `cabin_geometry_intake.json` as the machine-readable acquisition contract and `cabin_geometry_transcription_template.csv` for the first-pass transcription.

When a source becomes available:

1. place the original/high-resolution file under `reference/incoming/sc4/cabin/` using the preferred path in the intake manifest;
2. record its retrieval locator, revision/photo ID and SHA-256 before extracting values;
3. transcribe printed dimensions in original units with exact page/zone locators;
4. resolve the drawing's axis/station convention and SC-4 effectivity before changing runtime geometry;
5. update `reference/datum_sheet.md` and `CabinDatum` together; `tests/unit/test_cabin_datum_traceability.gd` must be updated when a row legitimately graduates;
6. use the Gemini IV photo set only as a contradiction/overlay check unless the camera/lens is solved.

Do not promote dimensions from archive-index descriptions, thumbnails, unsolved photographs, or visual tuning.
