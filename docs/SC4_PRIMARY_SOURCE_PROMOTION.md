# SC-4 Primary-Source Promotion — 2026-09-09

This note records the first promotion pass after reconciling the incoming SC-4 candidate package. Only claims with reproducible source locators are allowed to move into executable validation data. Contradicted or still-unlocated claims remain in `reference/incoming/sc4/` as research leads.

The compact locator ledger is `reference/incoming/sc4/SOURCE_LOCATORS.md`.

## Promoted in this slice

### Gemini IV RCS operational test — Mission Report Table 5.1-VIII

Source: **Gemini Program Mission Report: Gemini IV**, `MSC-G-R-65-3`, Table 5.1-VIII, p. 5-59, “ANGULAR ACCELERATIONS DURING THE RCS SYSTEM TEST”.

| Ring | TCA | Pitch deg/s² | Roll deg/s² | Yaw deg/s² |
|---|---|---:|---:|---:|
| B | 5,6 | +2.1 | -0.8 | +0.02 |
| A | 5,6 | +3.9 | +0.13 | 0 |
| B | 1,2 | -3.7 | -0.16 | +0.03 |
| A | 1,2 | -3.6 | -0.18 | 0 |
| A+B | 5,6 | +5.3 | -0.65 | -0.45 |

These values are now transcribed into `assets/data/spacecraft/thruster_flight_cases.json` under `THR-SC4-02`.

The Mission Report places this checkout at **GET 96:35:40**, before adapter separation at **97:39:14.2**. The source regression therefore uses the adapter-attached orbit configuration rather than the stripped re-entry module.

Important qualification: the **flight observations are sourced**, but the simulator still uses estimated RCS installation coordinates and estimated inertia. A failed comparison therefore means the current model needs calibration; it does not mean the historical tolerance should be widened.

The report text also states that the approximately 2:1 pitch-acceleration difference between Rings A and B during the TCA 5/6 test established that **TCA 5B was not operating**. The sourced regression models that failure explicitly instead of treating the low Ring-B value as nominal geometry.

## Engineering geometry located, but not promoted in this slice

NASA/TM-20220013375 / NESC-IB-22-05 Appendix B provides an independent Gemini engineering geometry set:

- Table B.1 p. 184 — RCS Ring A jet locations;
- Table B.2 p. 185 — RCS Ring B jet locations;
- Table B.3 p. 185 — RCS force vectors;
- Table B.4 p. 188 — OAMS jet locations;
- Table B.5 p. 189 — OAMS force vectors;
- Table B.6 p. 189 — minimum impulse;
- Table B.7 p. 189 — RCS command responses;
- Table B.8 p. 190 — OAMS command responses.

This is valuable because some current OAMS moment arms were derived from the same Gemini-IV TCA-9/10 torque case later used as a regression. NESC gives an independent engineering source that can break that circularity.

A separate PR should migrate those coordinates only after:

1. the NESC modern-body frame is unit-tested against `GeminiFrame`;
2. current Mission Report mass/CG remains the mission-specific authority;
3. THR-SC4-01 and the newly sourced Table 5.1-VIII cases are run before and after the geometry swap;
4. any mismatch is reported rather than retuned away without evidence.

## Candidate claims rejected by the locator pass

The incoming package must **not** be used as historical authority for these claims:

- retrofire at GET `097:59:00` — Gemini IV retrofire was about GET `97:40:01`, and splashdown was `97:56:12`;
- continuous *actual* 15 deg/s re-entry roll — 15 deg/s was the crew's commanded left-roll rate, while telemetry initially established about 6.5 deg/s and the rate later grew dramatically;
- roll stopped near 40,000 ft — the spacecraft continued rolling at high rate to drogue deployment;
- candidate “Table 5.1-VIII” OAMS maneuver list — the real Table 5.1-VIII is the RCS acceleration table above;
- OAMS TCA 9/10 at 85 lbf and 11/12 at 100 lbf — NESC Table B.5 gives 9/10 at 100 lbf and 11/12 as the canted 85-lbf pair;
- Main Bus A / Main Bus B flight topology — the applicable SEDR 300 S/C 3/4 schematic shows Main Bus, Common Control Bus and two OAMS Squib Buses instead;
- direct use of the candidate nose-apex `Xa/Ya/Za` coordinates in `GeminiFrame` — the coordinate origins/axes are not the same.

## Flown re-entry correction now sourceable

The Mission Report supports a more precise future historical scenario:

1. hold full lift until GET **97:42:52.5**, approximately 400,000 ft;
2. command **15 deg/s left roll** in re-entry rate command;
3. represent the roll-rate gyro being disengaged;
4. reproduce the initially established roll rate of about **6.5 deg/s**;
5. after the final commanded roll-thruster activity near **97:43:15**, allow the documented RCS failure/cross-coupling and aerodynamics to drive the roll-rate growth;
6. compare against the Mission Report rate history rather than forcing the truth state to remain at 15 deg/s.

The existing zero-lift procedure remains below historical fidelity until the exact SC-4 checklist/control positions are also sourced.

## Electrical disposition

The SC-4 electrical source chain is now separated by what each document actually proves:

- the applicable Gemini electrical documentation establishes **four 45-Ah main batteries**, **three 15-Ah squib batteries**, and the silver-zinc open-circuit range of **28.8–29.9 V**;
- Gemini IV Mission Report `MSC-G-R-65-3 §3.1.2.6 / Table 3-I` establishes that Spacecraft 4's adapter battery module contained **six silver-zinc batteries**;
- NASA Gemini Technical Summary `19680016105`, Electrical System — Adapter Batteries, explicitly establishes that **Spacecraft 4 required six 400-Ah adapter batteries** for the four-day mission (while Spacecraft 3 and 6 used three 400-Ah units).

This supports the current runtime's 4 × 45-Ah main, 3 × 15-Ah squib, and 6 × 400-Ah SC-4 adapter battery families without misapplying a later spacecraft-6 SEDR statement.

The applicable S/C 3/4 SEDR schematic shows the flight topology as Main Bus, Common Control Bus and OAMS Squib Bus #1/#2 with BUS TIE paths. Therefore the next electrical fidelity step is to add the two OAMS squib buses and the documented tie behavior—not to implement the candidate Main A/B bus matrix.

The candidate 30-component breaker/control fixture remains row-level source-pending. Its blanket `Historical` status is not sufficient under `REFERENCE_POLICY.md`.

## Geometry disposition

McDonnell drawing `52-00005`, “Interior Arrangement ‘Gemini’ Spacecraft (Inboard Profile)”, is real, but the indexed version is dated 1962-01-29 and predates SC-4 modifications. It is useful as a baseline only.

The exact incoming panel envelopes and 18°/22° angles remain source-pending. M1C/M3C still require a later SC-4-effective drawing/FCN or equivalent dimensioned source before the <1 cm historical geometry gate can pass.
