# SC-4 Input Audit — 2026-09-09

This audit records a candidate data package supplied for Gemini IV and separates values that can be promoted from values that conflict with, or remain unsupported by, the project's primary-source hierarchy.

## Promote now

### Gemini IV flown re-entry

Primary mission-report evidence establishes the following Gemini IV sequence:

- equipment-adapter separation commanded at GET 97:39:14;
- retrorocket no. 1 ignition at approximately GET 97:40:00.7, with the remaining motors following the normal sequence;
- retroadapter separation at approximately GET 97:40:47;
- after retrofire, full lift was held until GET 97:42:52.5 at about 400,000 ft;
- a 6.5 deg/s roll rate was then established for the flown zero-lift entry;
- the rolling zero-lift segment continued to about 100,000 ft, after which full lift was applied until drogue deployment.

The generic Gemini re-entry literature also documents 15 deg/s steady roll as an effective-zero-lift design concept. That generic design value must not replace the Gemini IV flight-measured 6.5 deg/s value in the SC-4 historical scenario.

Source: Gemini IV Mission Report MSC-G-R-65-3 sections 4.3 and 5.1.4/5.1.8; Gemini Summary Conference re-entry control discussion.

### RCS flight-test table

The Gemini IV Mission Report Table 5.1-VIII is **Angular Accelerations During the RCS System Test**, not an OAMS burn/Delta-V table. The report rows are:

| Ring | TCA | Pitch deg/s^2 | Roll deg/s^2 | Yaw deg/s^2 |
|---|---|---:|---:|---:|
| B | 5,6 | +2.1 | -0.8 | +0.02 |
| A | 5,6 | +3.9 | +0.13 | 0.00 |
| B | 1,2 | -3.7 | -0.16 | +0.03 |
| A | 1,2 | -3.6 | -0.18 | 0.00 |
| A+B | 5,6 | +5.3 | -0.65 | -0.45 |

These values are suitable as sourced reference targets, but current RCS installation geometry and inertias remain estimated, so matching them is a later model-validation gate rather than a reason to tune unknown geometry silently.

## Do not promote as historical

### Candidate OAMS burn table

The supplied five-row "Table 5.1-VIII" OAMS maneuver table does not match the actual Gemini IV Mission Report Table 5.1-VIII. Do not ingest it as flight data without a separate primary-source locator.

### Candidate electrical fixture

The supplied fixture labels 30 entries `Historical`, but its power-source model conflicts with SEDR 300 for SC-4. The applicable familiarization manual states that SC-4 used:

- four 45 Ah silver-zinc main batteries;
- three 15 Ah silver-zinc squib batteries;
- six 400 Ah silver-zinc adapter-module batteries in lieu of fuel cells.

The candidate fixture instead describes four 45 Ah batteries as adapter/main sources and adds two separate 15 Ah re-entry batteries while omitting the six 400 Ah SC-4 adapter batteries. Its detailed Main Bus A/B, breaker, switch, threshold, component-coordinate and telemetry claims therefore remain candidate evidence until each row has a reproducible drawing/manual locator.

Do not use the fixture's `trace_status: Historical` field as project confidence.

### Candidate panel coordinates

The supplied M1C/M3C XA/YA/ZA ranges and 18/22 degree orientations have no drawing sheet/revision/figure locator in the package. Keep them provisional until 52-00005 or an SC-4-effective drawing can be inspected directly.

### Candidate thruster installation coordinates

The supplied RCS/OAMS station and radius values have no reproducible locator in the package. The supplied translation-thruster family assignment also conflicts with the project's current source-backed TCA family mapping. Keep these coordinates provisional until the applicable installation drawing is available.

## Implementation rule

A value from this candidate package may graduate only when it satisfies `REFERENCE_POLICY.md`: exact source ID and locator, spacecraft/configuration applicability, units/frame definition, conflict resolution, and an acceptance test that does not merely reproduce the value used to derive the model.
