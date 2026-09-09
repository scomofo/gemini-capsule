# SC-4 Primary-Source Locator Results

This is the clean follow-up to the candidate SC-4 intake. It records what the 2026-09-09 locator pass could actually support from applicable Gemini engineering/mission sources.

## Re-entry

- `MSC-G-R-65-3` §4.3.1.4: after the onboard computer was no longer operating, Gemini IV selected a zero-lift re-entry by rolling the spacecraft at **15 deg/sec** instead of using closed-loop re-entry guidance.
- Detailed control-system evaluation, pp. 5-22–5-23: a **6.5 deg/sec negative roll rate was established at GET 97:42:52.5** near 400,000 ft; after the last commanded roll-thruster activity at 97:43:15, the rate increased due to RCS coupling/failure effects, ultimately reaching roughly 65 deg/sec before drogue.
- Therefore `15 deg/sec` is a planned/commanded zero-lift technique value, not proof of a continuously maintained measured flight rate.

Current `main` already carries the more precise measured/described behavior and should not be overwritten by the simplified candidate checklist.

## RCS system-test accelerations

Gemini IV Mission Report, Table 5.1-VIII, p. 5-59:

| Ring | TCA | Pitch deg/s² | Roll deg/s² | Yaw deg/s² |
|---|---|---:|---:|---:|
| B | 5,6 | +2.1 | -0.8 | +0.02 |
| A | 5,6 | +3.9 | +0.13 | 0.00 |
| B | 1,2 | -3.7 | -0.16 | +0.03 |
| A | 1,2 | -3.6 | -0.18 | 0.00 |
| A+B | 5,6 | +5.3 | -0.65 | -0.45 |

Current `main` already transcribes these into `THR-SC4-02.report_table`. These are independent flight observations, but runtime comparison is still gated on independently sourced RCS geometry/inertias.

## Electrical source inventory

SEDR 300 Vol. I, p. 5-16 supports:

- four 45 Ah main silver-zinc batteries;
- three 15 Ah squib batteries;
- six 400 Ah adapter batteries on S/C 4;
- 28.8–29.9 V open-circuit range.

The current runtime source-family inventory is therefore retained.

## Electrical topology

Applicable Gemini documentation supports a single DC MAIN BUS, COMMON CONTROL BUS and redundant squib buses with bus-tie provisions. The candidate Main Bus A / Main Bus B / Reentry A / Reentry B / Essential / Pyrotechnic topology is not supported for SC-4 and must not replace the runtime model.

A worthwhile future M3D refinement is to add the two OAMS squib buses and explicit tie/arming logic to the currently collapsed topology.

## OAMS/RCS thrust-family assignments

Retain the current engineering assignment:

- OAMS TCA 1–8: 25 lbf attitude jets;
- TCA 9/10: 100 lbf axial pair;
- TCA 11/12: 85 lbf canted pair;
- TCA 13–16: 100 lbf translation;
- RCS: two redundant 25-lbf rings.

The candidate package's 9/10 versus 11/12 thrust-family swap is rejected.

## Candidate OAMS maneuver table

The candidate five-row OAMS table is **not** Mission Report Table 5.1-VIII. Table 5.1-VIII is the RCS angular-acceleration table above. The detailed Gemini IV station-keeping maneuver list is Table 4-IV and its maneuver summary is Table 4-V.

Do not merge the candidate event rows into `THR-SC4-01..05` until they are reconciled against Tables 4-IV/4-V.

## Panel geometry and coordinate datum

Archival indexes confirm McDonnell drawing `52-00005`, `Interior Arrangement “Gemini” Spacecraft (Inboard Profile)`, dated 1/29/62. That early drawing is useful as a baseline but does not by itself validate SC-4 as-flown panel coordinates or the candidate 18°/22° panel tilts.

The candidate `Xa/Ya/Za` coordinates also use a different stated datum from `GeminiFrame`. No panel or thruster coordinate should be imported until its source drawing defines the datum and a tested transform into `GeminiFrame` exists.

## L/D ≈ 0.18

The correct source family is Mission Report Fig. 5.1-5, p. 5-65, `Preliminary angle of attack and lift-to-drag ratio`, derived using the 1.56-in CG offset. The unqualified numeric `0.18` still needs a reproducible extraction at a stated Mach/flight condition before promotion.

## Remaining highest-value source work

1. SC-4-effective dimensioned panel drawing/FCNs for M1C/M3C.
2. Row-level SC-4 breaker labels, ratings and coordinates from an applicable drawing/figure.
3. Independent RCS/OAMS installation coordinates in a proven datum and transform into `GeminiFrame`.
4. Numeric L/D extraction from Fig. 5.1-5 at an explicit condition.
5. Gemini IV Table 4-IV/4-V OAMS maneuver transcription for flight-event/propellant regressions.
