# SC-4 Source Locator Ledger

This ledger records locators found while reconciling the incoming SC-4 candidate package. It does **not** upgrade the incoming fixture by itself; `docs/SC4_CANDIDATE_DATA_RECONCILIATION.md` records the disposition of each claim.

## MR — Gemini Program Mission Report, Gemini IV

Document: `MSC-G-R-65-3`, Gemini Mission Evaluation Team, NASA Manned Spacecraft Center, June/July 1965 with later change pages.

| Locator | Use |
|---|---|
| p. 3-12; Fig. 3-1(b) p. 3-24 | Spacecraft dimensional-axis origin/convention; Z reference 13.44 in aft of LV/S/C mating plane |
| §3.1.2.6 / Table 3-I p. 3-13 | SC-4 electrical change: adapter battery module contained **six silver-zinc batteries**; instrument panels modified |
| Fig. 3-11 p. 3-34 | SC-4 electrical-power-system overview; battery-module configuration cross-check |
| Fig. 3-12 p. 3-35 | RCS thrust chamber arrangement and pitch/yaw/roll command pairing |
| Fig. 3-13 p. 3-36 | OAMS arrangement overview |
| Fig. 3-14 p. 3-37 | SC-4 spacecraft controls and displays |
| Table 4-I / NASA SP-4012 Table 2-40 cross-check | Retrofire about GET 97:40:01; splashdown GET 97:56:12 |
| Table 4-IV pp. 4-16 onward | Detailed Gemini IV station-keeping maneuver burn times/durations |
| Table 5.1-IV pp. 5-52 onward | Guidance/control event summary; RCS checkout at 96:35:40, adapter separation later at 97:39:14.2 |
| Table 5.1-VIII p. 5-59 | RCS system-test angular accelerations |
| Table 5.1-X p. 5-60 | Sequential event telemetry |
| pp. 5-22–5-25; Fig. 5.1-13 p. 5-77 | Gemini IV rolling-entry rate history and RCS-failure coupling |
| Fig. 5.1-5 p. 5-65 | Postflight angle of attack / L/D derived using 1.56-in c.g. offset |
| pp. 7-12–7-13 | Crew narrative: command pilot inserted a 15 deg/s left roll; gyro disengaged; rate later rose greatly |

### Table 5.1-VIII transcription

| Ring | TCA | Pitch deg/s² | Roll deg/s² | Yaw deg/s² |
|---|---|---:|---:|---:|
| B | 5,6 | +2.1 | -0.8 | +0.02 |
| A | 5,6 | +3.9 | +0.13 | 0 |
| B | 1,2 | -3.7 | -0.16 | +0.03 |
| A | 1,2 | -3.6 | -0.18 | 0 |
| A+B | 5,6 | +5.3 | -0.65 | -0.45 |

## FAM — Project Gemini Familiarization Manual, SEDR 300

Use only the revision/effectivity applicable to the spacecraft/configuration being modeled. Later searchable revisions include spacecraft-specific notes that must not be silently back-applied to SC-4.

| Locator | Use |
|---|---|
| Fig. 3-5 Sheet 4 of 5, S/C 4, p. 3-24 in the applicable Vol. I material | As-flown-family instrument/switch/circuit-breaker panel content and labels |
| Fig. 5-4 p. 5-6, S/C 3 & 4 schematic | Main Bus, Common Control Bus, two OAMS Squib Buses, batteries and BUS TIE paths |
| p. 5-12 in applicable S/C 3/4 material | BUS-TIE operating description; normally OFF, emergency main-bus feed to OAMS squib buses |
| Silver-zinc battery system-unit description | Four 45-Ah main batteries; three 15-Ah squib batteries; silver-zinc open-circuit range 28.8–29.9 V |
| sequence-system pp. 4-16–4-18 in applicable SEDR revision | TR-30 SEP OAMS LINE / SEP ELEC / SEP ADAPT crew sequence and redundant squib logic |

**Correction:** do not use the later SEDR searchable transcription's spacecraft-6 `three 400 Ah` adapter-battery statement as the SC-4 capacity locator. SC-4's six-battery count comes from the mission report; the six-**400-Ah** capacity is explicitly established by the Gemini Technical Summary below.

## TECH-SUM — Gemini Technical Summary

Document: NASA report `19680016105`, Gemini technical summary / program engineering summary.

| Locator | Use |
|---|---|
| Electrical system, “Adapter Batteries” subsection | Adapter batteries used in Spacecraft 3, 4 and 6; Spacecraft 3 and 6 each had three 400-Ah batteries; **Spacecraft 4 required six 400-Ah batteries** for its four-day mission; each discharged roughly 20–25 A |
| same subsection | Gemini IV adapter batteries delivered an estimated 2032 Ah during the mission; adapter section not recovered, so no post-flight capacity measurement was possible |

This, combined with `MSC-G-R-65-3 §3.1.2.6`, is the clean source chain for the current SC-4 six × 400-Ah adapter-battery model. cite pending in repo prose; external locator is NASA report 19680016105.

## NESC — NASA/TM-20220013375 / NESC-IB-22-05

Document: `GNC Best Practices — Spacecraft Handling Qualities Consolidated Paper`, Appendix B, Gemini Spacecraft Data.

| Locator | Use |
|---|---|
| Appendix B §B.1 p. 182 (document p. 203) | Legacy Gemini X=starboard, Y=zenith, Z=forward; converted modern X=forward, Y=starboard, Z=down; origin 13.44 in aft of mating plane |
| Table B.1 p. 184 | Gemini RCS Ring A jet locations, inches |
| Table B.2 p. 185 | Gemini RCS Ring B jet locations, inches |
| Table B.3 p. 185 | Gemini RCS thrust force vectors, pounds |
| Table B.4 p. 188 | Gemini OAMS jet locations, inches |
| Table B.5 p. 189 | Gemini OAMS thrust force vectors, pounds |
| Table B.6 p. 189 | Gemini minimum impulse |
| Table B.7 p. 189 | Gemini RCS command responses |
| Table B.8 p. 190 | Gemini OAMS command responses |
| Table B.9 p. 191 | Gemini mass properties (cross-check only; mission-specific MR outranks generic Gemini values) |

### OAMS force-vector facts from Table B.5

- TCA 1–8: 25-lbf attitude jets.
- TCA 9/10: `(100, 0, 0)` lbf.
- TCA 11/12: `(-79.9, ±29.1, 0)` lbf, 85-lbf resultant.
- TCA 13/14: `(4.7, ±99.9, 0)` lbf.
- TCA 15/16: `(4.7, 0, ∓99.9)` lbf.

### Minimum impulse from Table B.6

- 25-lbf attitude control: `0.25 lb·s`.
- 85-lbf translational control: `21.3 lb·s`.
- 100-lbf translational control: `25 lb·s`.

## NARA / JSC drawing index

| Locator | Use |
|---|---|
| McDonnell 52-00005, `Interior Arrangement “Gemini” Spacecraft (Inboard Profile)`, indexed version dated 1962-01-29 | Early geometry/reference baseline only; **not** sufficient to validate SC-4 panel dimensions or placement |

The archive index also notes that FCN effectivity can be spacecraft-specific. A later SC-4-effective drawing/FCN remains the preferred geometry source for M1C/M3C.

## Candidate claims still lacking a locator

- exact M1C panel bounding coordinates `Xa 128.50..141.20`, `Ya ±11.50`, `Za 8.50..26.20`;
- exact 18° center-panel tilt;
- exact M3C/pilot panel bounding coordinates and 22° inboard angle;
- candidate component-by-component `Xa/Ya/Za` coordinates;
- candidate CB-01..CB-18 labels/ratings as a coherent SC-4 breaker schedule;
- candidate `<23.5 V` BUS LAMP A/B threshold;
- candidate 150-A MAIN PWR CONTACTOR;
- numeric `L/D ≈ 0.18` at a specified Gemini-IV re-entry condition (Fig. 5.1-5 is the source family; numeric extraction remains to do);
- any source supporting a historical 40,000-ft roll-stop during Gemini IV — current Mission Report evidence indicates the roll continued to drogue instead.
