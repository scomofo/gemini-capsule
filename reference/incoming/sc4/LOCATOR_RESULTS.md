# Locator Results — SC-4 Candidate Package

This file records the exact source dispositions found during the 2026-09-09 locator pass for the incoming SC-4 candidate data.

## Promotable now

### Gemini IV zero-lift roll command

- **Source:** Gemini IV Mission Report, MSC-G-R-65-3.
- **Locator:** §4.3.1.4 Reentry (report p. 4-13 in the scanned pagination): after the onboard computer ceased operating, the mission elected to fly a zero-lift reentry by rolling the spacecraft at **15 deg/sec** instead of closed-loop reentry guidance.
- **Independent corroboration:** NASA historical Gemini summary states Gemini IV required manual entry and used a constant 15°/s roll-rate command.
- **Important qualification:** treat 15 deg/s as the commanded zero-lift roll target. The control-system/crew sections show actual roll rate later departed substantially from that value, so the historical simulator must not clamp truth to 15 deg/s through the entire entry.

### Gemini IV RCS system-test angular accelerations

- **Source:** Gemini IV Mission Report, MSC-G-R-65-3.
- **Locator:** Table 5.1-VIII, p. 5-59, `ANGULAR ACCELERATIONS DURING THE RCS SYSTEM TEST`.

| Ring | TCA | Pitch deg/s² | Roll deg/s² | Yaw deg/s² |
|---|---|---:|---:|---:|
| B | 5,6 | +2.1 | -0.8 | +0.02 |
| A | 5,6 | +3.9 | +0.13 | 0.00 |
| B | 1,2 | -3.7 | -0.16 | +0.03 |
| A | 1,2 | -3.6 | -0.18 | 0.00 |
| A+B | 5,6 | +5.3 | -0.65 | -0.45 |

These rows can populate the existing THR-SC4-02 fixture as sourced report observations. Because runtime RCS geometry and inertias are still partly estimated, matching magnitudes remains a software/dynamic validation gate rather than an automatic historical-validation claim.

## Confirmed current-runtime assumptions

### SC-4 electrical source inventory

- **SEDR 300 Vol. I, p. 5-16:** four 45 Ah main batteries; three 15 Ah squib batteries; SC-4 has six 400 Ah adapter batteries; silver-zinc open-circuit voltage 28.8–29.9 V.
- This confirms the existing runtime source-family inventory.

### Gemini electrical bus architecture

Applicable Gemini engineering summaries and the SEDR SC-3/4 schematic describe one main DC bus, a common/control bus and redundant squib buses with emergency tie capability. The incoming Main Bus A/Main Bus B/Reentry A/Reentry B/Essential/Pyrotechnic topology is not promoted.

### OAMS translation thrust-family assignment

Current runtime assignment remains authoritative pending contrary primary evidence: TCA 9/10 are the +100 lbf axial pair; TCA 11/12 are the 85 lbf canted pair. The incoming package reverses those families and is not promoted.

## Still source-pending

- Candidate M1C/M3C panel envelopes and 18°/22° panel tilts.
- Candidate component-level breaker coordinates and most breaker faceplate/rating rows.
- Candidate RCS/OAMS `Xa/Ya/Za` station/radius numbers until their coordinate datum is proven and transformed to `GeminiFrame`.
- Numeric L/D = 0.18 at a defined flight condition; the mission-report curve is the right source family, but the value still needs a reproducible extraction point.
- The five incoming OAMS maneuver rows: they are not Table 5.1-VIII and require reconciliation against the actual detailed maneuver tables in the Gemini IV Mission Report.
