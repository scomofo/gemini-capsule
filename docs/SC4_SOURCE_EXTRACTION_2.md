# SC-4 Source Extraction 2 — Thruster Geometry, Station-Keeping, Power-Down

This extraction follows `REFERENCE_POLICY.md`: original source units and labels are retained, source quality is stated explicitly, and uncertain OCR is not silently normalized.

## 1. NESC Appendix B thruster fixture

Machine-readable source data: `reference/nesc_gemini_thruster_geometry.json`.

Source: NASA/TM-20220013375 / NESC-IB-22-05, Appendix B, *Gemini Spacecraft Data*.

### Coordinate frame

Appendix B §B.1 p. 182 (document p. 203) converts legacy Gemini data to a modern right-handed frame:

- +X forward;
- +Y starboard;
- +Z down;
- origin 13.44 in aft of the launch-vehicle/spacecraft mating plane.

This matches the intended `GeminiFrame` body basis/origin and means the fixture can be converted to SI by inches→metres without an axis permutation.

### Evidence quality is different for RCS and OAMS

This distinction is important:

- **RCS** — Appendix B §B.2.1 states that jet locations and firing directions come from a Gemini propulsion-system specification and are considered accurate. Tables B.1–B.3 are therefore a strong independent engineering source for the current runtime's estimated RCS geometry.
- **OAMS** — Appendix B §B.2.2 explicitly describes the OAMS locations/vectors as estimates aided by Jaquet [82]. Tables B.4–B.5 are substantially better than hand-built geometry, but they are not equivalent to a dimensioned McDonnell installation drawing.

### Runtime consequence

The next RCS calibration should replace the current estimated Ring A/B coordinates and directions with Tables B.1–B.3 **before** finalizing an inertia fit against Gemini IV Mission Report Table 5.1-VIII.

An inertia fitted to the old estimated RCS geometry is provisional by construction. After the NESC RCS geometry migration, refit inertia and then reserve at least one Mission Report row as an independent check rather than using every row as a fit target.

Do not tune the NESC geometry to make the flight table agree.

For OAMS, use Tables B.4–B.6 as an independent engineering cross-check and as a better provisional geometry source, but keep the installation-geometry historical gate open until a configuration-correct dimensioned source is obtained.

## 2. Gemini IV station-keeping maneuver ledger

Machine-readable source data: `reference/gemini4_stationkeeping_maneuvers.csv`.

Source: Gemini IV Mission Report `MSC-G-R-65-3`:

- Table 4-IV p. 4-16;
- Table 4-IV concluded p. 4-17;
- Table 4-V summary.

The source table contains **71 maneuver rows**. Three rows command two translation components simultaneously, so they represent **74 component burns**.

Published Table 4-V aggregate:

| Direction | Burns | Total burn time (s) |
|---|---:|---:|
| Aft | 46 | 142.299 |
| Forward | 1 | 0.800 |
| Left | 0 | 0.000 |
| Right | 4 | 9.575 |
| Up | 23 | 57.450 |
| Down | 0 | 0.000 |
| **Total** | **74** | **210.124** |

The row-by-row text transcription currently sums to Aft 142.301 s, Up 57.449 s, and total 210.125 s. The 0.001–0.002 s discrepancy is retained as a transcription/OCR reconciliation item; the published Table 4-V summary remains authoritative. Do not alter an individual row merely to force the aggregate to match.

The table also includes an `8:05.55` footnoted explosive-bolt event with no maneuver burn; it is deliberately excluded from the 71-row burn fixture.

### Intended use

This ledger is a source reference for a later Gemini IV station-keeping scenario. It should not directly command thrusters until the mapping from the report's `Aft / Forward / Right / Up` labels to runtime OAMS TCA groups and the attitude frame at each burn is explicit.

## 3. GT-4 normal power-down configuration

Machine-readable source data: `reference/gemini4_powerdown_configuration.csv`.

Source: *Final GT-4 Flight Plan*, May 19, 1965, Section II, `Spacecraft 4 Electrical Power Configuration`, p. 22 (PDF p. 176).

The page provides **26 switch/circuit-breaker rows and their normal power-down positions**. High-confidence transcriptions preserve the printed terminology; OCR-damaged labels are retained raw and tagged `ocr_uncertain` instead of being silently corrected.

Examples supported directly by the page include:

- `ELECT TIMER C/B` — Closed;
- `SUIT FAN` — No. 1;
- `RCS HTRS C/B's` — Closed;
- `RCS HTRS Switch` — As Required;
- `OAMS HTRS C/B` — Closed;
- `UHF RELAY C/B` — Closed;
- `AUDIO MODE SWITCH` — INT, switching to UHF for T/R;
- `DC-DC CONVERTER` — PRI;
- `BIO MED RCDR` — No. 1 (or No. 2);
- cabin lights — As Required, with the center light remaining on for the entire mission.

This fixture establishes **flight-plan configuration**, not breaker current ratings or physical coordinates. It is therefore useful for procedure/checklist coverage and panel-inventory reconciliation, but cannot validate the incoming candidate breaker's amperage/coordinate claims.

## 4. Interaction with current work

At extraction time, Claude's PR #21 fits re-entry inertia to Mission Report Table 5.1-VIII using the old estimated RCS geometry. That is useful as an interim software fit, but the new NESC source fixture changes the calibration order:

1. land/reference the NESC fixture;
2. migrate RCS Rings A/B to Tables B.1–B.3;
3. rerun Table 5.1-VIII without changing inertia and record the residuals;
4. refit inertia only if needed, with the fitting rows explicitly identified;
5. retain at least one unused source row as an independent validation check;
6. rerun re-entry, failed-TCA, checkpoint and rate-command scenarios.

This avoids absorbing geometry error into the inertia tensor.

## 5. Remaining source gates

- Configuration-correct McDonnell/SEDR installation drawing for final OAMS geometry.
- SC-4-effective dimensioned panel drawings/FCNs for M1C/M3C placement.
- Manual image verification of the OCR-uncertain GT-4 Flight Plan power-down labels.
- Exact breaker ratings/coordinates where the current incoming candidate fixture still lacks row-level locators.
- A historical station-keeping runtime scenario that uses the Table 4-IV ledger without turning source rows into hidden scripted truth.
