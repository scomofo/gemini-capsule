# Verified SC-4 claims from locator pass

This compact ledger records only claims verified strongly enough to retain as engineering/reference evidence.

## Re-entry

- Gemini IV selected a zero-lift re-entry after onboard-computer failure.
- The mission report describes the zero-lift technique as rolling at **15 deg/sec** instead of using closed-loop guidance.
- Detailed control-system data show an actual **6.5 deg/sec negative roll rate established at GET 97:42:52.5** near 400,000 ft, followed by unintended buildup due to RCS coupling/failure effects, ultimately reaching about 65 deg/sec before drogue.
- Therefore 15 deg/sec is a planned/commanded technique value, not a continuously maintained measured flight rate.

## RCS system test

Gemini IV Mission Report Table 5.1-VIII, p. 5-59:

| Ring | TCA | Pitch deg/s² | Roll deg/s² | Yaw deg/s² |
|---|---|---:|---:|---:|
| B | 5,6 | +2.1 | -0.8 | +0.02 |
| A | 5,6 | +3.9 | +0.13 | 0.00 |
| B | 1,2 | -3.7 | -0.16 | +0.03 |
| A | 1,2 | -3.6 | -0.18 | 0.00 |
| A+B | 5,6 | +5.3 | -0.65 | -0.45 |

## Electrical source families

SEDR 300 Vol. I p. 5-16:

- four 45 Ah main batteries;
- three 15 Ah squib batteries;
- six 400 Ah adapter batteries on S/C 4;
- 28.8–29.9 V open-circuit range.

## Electrical topology

Applicable Gemini engineering documentation supports a single main DC bus, common/control bus, and redundant squib buses with emergency tie capability. The candidate Main-A/Main-B/Reentry-A/Reentry-B topology is not supported for SC-4.

## Propulsion family assignments

Current source-backed assignment retained:

- OAMS attitude TCA 1–8: 25 lbf;
- OAMS TCA 9/10: 100 lbf axial pair;
- OAMS TCA 11/12: 85 lbf canted pair;
- OAMS TCA 13–16: 100 lbf translation;
- RCS: two rings of 25 lbf jets.

The candidate package's 9/10 versus 11/12 thrust-family swap is rejected.
