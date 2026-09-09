# SC-4 source promotions

This document records source-backed values promoted from the 2026-09-09 candidate-data locator pass.

## Gemini IV zero-lift roll command

**Source:** Gemini IV Mission Report, MSC-G-R-65-3, §4.3.1.4 Reentry.

The report states that after the onboard computer was no longer operating, the mission elected to fly a zero-lift reentry by rolling the spacecraft at **15 deg/sec** instead of using the closed-loop reentry guidance.

**Promotion rule:** 15 deg/s is treated as the crew-commanded roll target for the zero-lift technique. It must not be represented as proof that the actual spacecraft maintained exactly 15 deg/s through the entire heating pulse; later control-system evidence shows the flown rate departed from that target.

## Gemini IV RCS system-test angular accelerations

**Source:** Gemini IV Mission Report, MSC-G-R-65-3, Table 5.1-VIII, p. 5-59.

| Ring | TCA | Pitch deg/s² | Roll deg/s² | Yaw deg/s² |
|---|---|---:|---:|---:|
| B | 5,6 | +2.1 | -0.8 | +0.02 |
| A | 5,6 | +3.9 | +0.13 | 0.00 |
| B | 1,2 | -3.7 | -0.16 | +0.03 |
| A | 1,2 | -3.6 | -0.18 | 0.00 |
| A+B | 5,6 | +5.3 | -0.65 | -0.45 |

These values are independent flight observations. Runtime geometry/inertia remain partly estimated, so matching them is a calibration/validation target rather than an automatic historical-completion claim.
