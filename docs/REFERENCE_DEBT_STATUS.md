# Reference Debt Research Status

This is the compact status ledger for the research package in PR #6. It separates questions we have **resolved**, values that are **source-backed but not yet safe to copy into runtime**, and work that remains **source-blocked**.

## Status meanings

- **resolved** — evidence question answered sufficiently to define a project contract or regression target.
- **source-backed / runtime-blocked** — historical value is known, but a coordinate/schema/configuration mapping must be completed before changing runtime data.
- **partially resolved** — major source facts are known; exact installation/placement details remain open.
- **source-blocked** — source has been identified but the needed dimension/table/drawing has not yet been acquired or indexed precisely enough.

## Seven parallel research lanes

| Lane | Status | Result | Runtime consequence |
|---|---|---|---|
| Gemini IV CG coordinate-frame mapping | **resolved / applied** | Legacy Gemini axes mapped to modern simulator axes: body `(X,Y,Z) = (legacy Z, legacy X, -legacy Y)`. The simulator body origin is defined as the mission-report origin (13.44 in aft of the mating plane), so the translation is zero by construction. | `GeminiFrame` + `tests/unit/test_gemini_frame.gd`; `mass_properties.json` carries the report rows as reference conditions. See `GEMINI_COORDINATE_MAPPING.md`. |
| M1C/M3C geometry source acquisition | **envelope graduated 2026-09-10; crew-station rows still source-blocked** | Located and ingested McDonnell drawings 52-00103 Rev B (scan) and 52-00005 (six zone photographs); transcribed all legible dimensions through the intake contract into `reference/datum_sheet.md`. The archive-index 1.7 in heat-shield/adapter step is verified on the drawing; two GSFC-NEWS length conflicts are recorded unresolved. Both drawings lack crew-station dimensions; SEDR 300 Vol I remains the SC-4 configuration authority. | Seat installation cant (12° outboard / 8° forward) is applied at runtime and tagged `[drawing]`; gross-envelope/station rows are now `[drawing]`/`[derived]` from 52-00103; every cabin/panel row remains `[estimated]` until Report 8635 or SEDR panel figures supply dimensions, with `test_cabin_datum_traceability.gd` enforcing the tag table. See `GEOMETRY_SOURCE_MANIFEST.md`. |
| SC-4 panel evidence matrix | **resolved as an inventory audit; geometry still blocked** | Audited all current generated M3B rows. Found multiple development proxies/untraced rows and SC-4 electrical/control inventory questions that must be reconciled before coordinate overlay QA. | M3C cannot be treated as an x/y-coordinate-only task. See `SC4_PANEL_EVIDENCE.md`. |
| Gemini IV seat-view reference set | **resolved and ingested 2026-09-10** | Curated actual prelaunch/in-flight SC-4 photos plus simulator/training views; documented fisheye/mirroring/configuration hazards and a canonical 4-image comparison set. Originals (S65-29642/29650/30548 + S65-30549/27493) ingested to `reference/NASA-IMG/` with URLs and SHA-256 checksums; S65-05971 not found in the library. | Ready for recurring qualitative QA; quantitative overlays require camera/lens solving where applicable. See `GEMINI4_SEAT_VIEW_REFERENCES.md`. |
| SC-4 electrical source hunt | **inventory applied; analog values still tuned** | Source-backed inventory: 4×45-Ah re-entry main, 3×15-Ah squib, 6×400-Ah adapter batteries; 28.8–29.9 V open circuit. Flight report supplies aggregate/transient validation bounds. | `electrical.json` now carries that inventory with adapter removal at equipment-section separation (SC4-ELEC-01/02/03/05 tests). Internal resistance, load currents, thresholds and switch grouping stay tuned/placeholder. See `SC4_ELECTRICAL_EVIDENCE.md`. |
| Thruster validation research | **families/identity applied; coordinates still estimated** | Source-backed OAMS family is 8×25-lbf attitude plus 6×100-lbf and 2×85-lbf translation; RCS is two independent 8×25-lbf rings. Historical TCA numbering/command response and Gemini IV failure/torque cases are available as regressions. | `thrusters.csv` carries TCA/ring/family/minimum impulse in structural coordinates; THR-SC4-01 is a test and fixes the attitude-jet station and TCA 9/10 arm `[derived]`. Installation coordinates otherwise remain `[estimated]`; THR-SC4-02..05 are a fixture and harness, with the Table 5.1-VIII rows and single-firing observations still to transcribe (NTRS unreachable from the development environment). See `THRUSTER_VALIDATION.md`. |
| Gemini archival audio / transcript synchronization | **resolved as a retrieval + timing contract; asset ingestion pending** | Registered NASA transcript, JSC vault, Carnarvon, Fearless Steps and NARA source IDs; defined GET/UTC/IRIG/reel timing rules; indexed all 28 Carnarvon numbered passes plus EVA network segment 3a in machine-readable form. | Historical CAPCOM/comms playback can now be implemented from structured cue metadata instead of hard-coded clips. See `AUDIO_ARCHIVE_AND_SYNC.md` and `reference/gemini4_audio_pass_index.csv`. |

## Historical facts ready to use immediately

These can be used in documentation, acceptance criteria and tests without waiting for additional drawings:

- Gemini IV launch gross weight: **7,879.05 lb** (~3,573.88 kg).
- Retrograde condition weight: **5,432.44 lb** (~2,464.11 kg).
- Re-entry (0.05 g) weight: **4,725.71 lb** (~2,143.55 kg).
- Main-parachute deployment weight: **4,415.30 lb** (~2,002.75 kg).
- Actual Gemini IV re-entry vertical CG offset: **1.56 in** (39.624 mm), versus intended 1.46 in.
- Reported trim angle during maximum heating: about **10°**.
- Gemini IV historical re-entry procedure: manual / zero-lift after the onboard computer could not be used for re-entry (now `procedures/entry_zero_lift_manual.json` and `mission.json` `reentry_flown`; roll rate still `[estimated]`).
- SC-4 physical electrical source inventory: **4 main + 3 squib + 6 adapter batteries**, with the capacities documented in `SC4_ELECTRICAL_EVIDENCE.md`.
- Gemini liquid-propulsion thrust families: OAMS 25/85/100 lbf; RCS 25 lbf, with the detailed family counts in `THRUSTER_VALIDATION.md`.
- Gemini IV technical transcript identity (`GT04_TEC`) and PAO transcript identity (`GT04_PAO`) are source-resolved for cue alignment.
- Carnarvon Gemini IV pass audio has explicit published start GET/duration for the complete numbered pass set, with transcript-page links for nearly every pass.

## Source-backed but not safe to copy directly

### Mission-report CG coordinates

Applied: the simulator body origin is the report origin, the report rows live in `mass_properties.json` in original inches, and the runtime dry CG is derived from them minus the (estimated) propellant load at each condition.

### Electrical switch/control count

Battery **physical source count** is known; cockpit switch/contact grouping is a different question. Use SC-3/4 electrical control figures before renaming generated controls to one-switch-per-battery semantics.

### Thruster coordinates

Thrust families, TCA identities and several force vectors are known; the RCS ring A/B positions and force vectors are sourced from NESC-IB-22-05 App. B Tables B.1–B.3. Exact SC-4 OAMS installation positions still need source-backed geometry (the NESC OAMS tables are estimates and disagree with the THR-SC4-01 derived arms). A thruster's structural location is fixed; torque must use current CG separately.

### Audio cue boundaries

Pass-level start GET/duration is source-backed, but individual spoken cue boundaries/speakers inside each pass still require transcript-line alignment before those clips are used as `historical` runtime cues. Curated Carnarvon files also have inter-pass silence removed/reduced, so file continuity is not evidence of continuous spacecraft contact.

## Concrete runtime follow-ups now ready to open

These are no longer research questions, but they should be separate implementation PRs so failures are easy to attribute:

1. **SC4 electrical source correction** — done (calibration pass): 4 re-entry main, 3 squib and 6 adapter batteries; source capacities/OCV; adapter source removal at separation; analog resistance/load values still marked tuned.
2. **Thruster data-contract correction** — done (calibration pass): historical `tca`/`ring` identity and minimum impulse; 25/85/100-lbf families; structural coordinates independent of CG. Installation coordinates still estimated.
3. **CG import/origin helper** — done (calibration pass): `GeminiFrame`, body origin datum, conversion tests, source-backed configuration masses/CGs.
4. **Cockpit inventory reconciliation** — mark development-only helpers, replace proxy instruments, correct ATT CONTROL physical detents, and resolve SC-4 electrical control grouping before M3C placement work.
5. **Reference asset ingestion** — store original-resolution canonical seat-view images plus drawing/manual source files with retrieval metadata/checksums.
6. **Gemini IV historical comms seed** — create mission `audio_cues.csv`, align the Carnarvon ~097 h pre-reentry pass to exact `GT04_TEC` lines, ingest the corresponding archival source audio, and schedule playback from GET + station/radio state with deterministic checkpoint behavior.

## Remaining true research blockers

The highest-value unresolved research is now narrower:

- ~~acquire/extract dimensions from drawing 52-00005~~ done 2026-09-10 for every legible value in the six zones (52-00103 Rev B scan fully transcribed the same day); still open: Report 8635 and later SC-4-effective interior drawings/FCNs for crew-station dimensions;
- establish source-backed command-pilot design eye point and panel-plane geometry;
- identify exact SC-4 breaker schedule/ratings and detailed electrical load data if declassified sources exist;
- acquire exact SC-4 thruster installation coordinates/angles from propulsion drawings;
- map the mission-report structural origin to the simulator's chosen body origin from source-backed station geometry;
- ingest original-resolution archival audio/photos/drawings and attach checksums/metadata;
- line-align selected Carnarvon/JSC audio events to `GT04_TEC` before calling individual runtime clips historically timed.

Everything else in this package can already be consumed by implementation and acceptance work.