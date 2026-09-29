# Source-backed promotion plan

The locator pass produced two immediately promotable data items and several rejected/source-pending items.

## Promote in a separate runtime PR

1. Gemini IV manual zero-lift entry: store **15 deg/s as the commanded roll target**, with `MSC-G-R-65-3 §4.3.1.4` as the locator. Do not claim the actual spacecraft held 15 deg/s continuously.
2. Fill THR-SC4-02 with the five sourced angular-acceleration rows from `MSC-G-R-65-3 Table 5.1-VIII, p. 5-59`.

## Do not promote

- Incoming Main Bus A/B / Reentry A/B / Essential / Pyrotechnic topology.
- Incoming OAMS thrust-family swap for TCA 9/10 versus 11/12.
- Incoming OAMS event table as “Table 5.1-VIII”.

## Hold for source/datum work

- candidate panel coordinates and tilts;
- breaker coordinates/ratings not visible in an applicable SC-4 figure;
- RCS/OAMS `Xa/Ya/Za` station coordinates until their drawing datum is identified;
- numeric L/D 0.18 extraction.
