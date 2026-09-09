# SC-4 Candidate Data Reconciliation

This note records an incoming Gemini IV / Spacecraft 4 engineering-data package without silently promoting it into runtime truth. The package is preserved under `reference/incoming/sc4/` exactly as a candidate source set.

## Incoming package

- `reference/incoming/sc4/gemini_sc4_electrical_fixture.json`
- `reference/incoming/sc4/gemini_sc4_electrical_schedule.csv`
- associated candidate claims supplied with the package for re-entry roll rate, OAMS firing cases, panel geometry and thruster installation stations

The uploaded electrical fixture contains 30 components: nine switches, two indicator lamps, one contactor and eighteen circuit breakers. It identifies itself as revision `1965-06-03-FLIGHT-VALIDATED` and marks every component `Historical`, but it does not include a source ID, document revision, page/figure/drawing locator, spacecraft configuration locator, or extraction note per row.

Under `REFERENCE_POLICY.md`, that means the package is **source-pending** regardless of its internal `trace_status` labels. Runtime and cockpit rows must not be upgraded to `validated` / confidence A-B from this package alone.

## 1. Electrical inventory conflict

Current runtime evidence (`assets/data/spacecraft/electrical.json`, `SC4_ELECTRICAL_EVIDENCE.md`) is based on SEDR 300 Vol I / Gemini IV mission-report material and models:

- four 45 Ah re-entry main batteries;
- three 15 Ah squib batteries;
- six 400 Ah adapter-module batteries;
- 28.8–29.9 V open-circuit range.

The candidate package instead describes:

- four 45 Ah `BAT 1..4` sources as "Main Adapter Battery" switches split across Main Bus A/B;
- two 15 Ah standby re-entry battery switches;
- three pyrotechnic/squib batteries in the narrative, but no corresponding three battery-switch rows in the supplied 30-component fixture;
- no six 400 Ah adapter-battery switch rows.

Do **not** replace the current source-family inventory until a primary source locator resolves whether the candidate is describing actual battery hardware, crew switching/contactors, a simplified bus representation, or a different configuration/revision.

## 2. Electrical topology opportunity

The candidate package is potentially valuable because it exposes topology that the current two-bus runtime collapses:

- Main Bus A
- Main Bus B
- Reentry Bus A
- Reentry Bus B
- Essential Bus
- Pyrotechnic Bus
- Main Bus A/B cross-tie
- distribution contactors / tie breakers

If sourced, this should become a deliberate M3D topology upgrade rather than a direct overwrite of `electrical.json`. Required implementation work would include:

1. extend `electrical.gd` to support more than `main` and `common_control`;
2. model source/contactors separately from crew switches where the drawing requires it;
3. bind RCS A/B, telemetry, ECS and pyrotechnic loads to their actual buses;
4. preserve launch positions and tie states;
5. add negative tests proving one-bus failures do not incorrectly depower the redundant side;
6. migrate cockpit control/channel IDs only after the historical panel rows are reconciled.

Candidate thresholds/ratings worth verifying include:

- BUS LAMP A/B threshold `<23.5 V DC`;
- MAIN PWR CONTACTOR `150 A`;
- OAMS LOGIC `10 A`;
- RCS PWR A/B `15 A`;
- ATT SENSORS `5 A`;
- ECS CABIN FAN `10 A`;
- O2 CONTROL `5 A`;
- BAT CHARGE TIE `20 A`;
- BUS A/B feeder/tie `50 A`;
- BUS LAMP PWR `2 A`;
- CABIN LIGHTS `5 A`;
- TM XMITTER 1/2 `10 A`;
- SUIT FAN 1/2 `10 A`;
- COOLANT PUMP 1/2 `15 A`;
- SQUIB BUS TIE `30 A`.

Until sourced, these remain candidate values and must not replace tuned/runtime values solely because the fixture calls them historical.

## 3. Coordinate-system conflict

The candidate package defines panel/component coordinates as `Xa / Ya / Za` relative to a stated nose-apex convention (`Xa = 100.00 in`), with Xa longitudinal, Ya lateral and Za vertical.

Current runtime geometry uses `GeminiFrame`, whose legacy Gemini frame is documented as:

- legacy +X = starboard;
- legacy +Y = zenith;
- legacy +Z = forward;
- origin = 13.44 in aft of the launch-vehicle/spacecraft mating plane;
- body mapping = `(legacy Z, legacy X, -legacy Y)`.

These conventions are not interchangeable. Candidate panel or thruster coordinates must not be fed through `GeminiFrame.legacy_in_to_body_m()` until the source drawing title block / coordinate definition proves the transform between the candidate `Xa/Ya/Za` system and the existing structural frame.

Required graduation artifact: one explicit transform with source locator, including origin translation, axis mapping, sign convention and units. Then validate at least two known physical landmarks before using the transform for panel or thruster placement.

## 4. Candidate panel geometry

The supplied candidate claims include:

- centre instrument panel bounds around `Xa 128.50..141.20 in`, `Ya -11.50..+11.50 in`, `Za +8.50..+26.20 in`, with an 18° backward tilt;
- right-hand/pilot panel bounds around `Xa 132.00..146.00 in`, `Ya +12.00..+25.80 in`, `Za -4.50..+16.00 in`, with a 22° inboard angle.

These are potentially high-value M1C/M3C inputs, but they need the exact drawing/figure locator and coordinate transform before they can satisfy the `<1 cm` historical geometry gate.

If verified, use them first as **panel-plane envelopes** and overlay targets. Do not immediately convert every electrical component coordinate to runtime `controls.csv`; confirm the panel-plane transform, then derive panel-local offsets deterministically.

## 5. Candidate thruster installation geometry

The candidate claims:

- RCS station `Xa 218.50..225.80 in`, two 8-jet rings, radius `18.2 in`;
- OAMS station `Xa 309.20..314.50 in`, radius `48.50 in`;
- OAMS attitude jets 1–8 at 25 lbf;
- translation family stated as 9–10 at 85 lbf and 11–16 at 100 lbf.

This conflicts with the currently preserved NESC/FAM-derived table in at least the translation-thruster identity/family assignment, so the candidate must not overwrite `thrusters.csv` without a drawing locator that identifies TCA numbers, directions and thrust family for SC-4.

The station/radius values are still valuable as candidate independent geometry checks. If a primary drawing confirms them, they can break the current circularity where some OAMS geometry is derived from the same THR-SC4-01 torque case later used as a regression.

## 6. Candidate OAMS firing table

The supplied five OAMS maneuver cases are **not the same semantic cases** as the current `THR-SC4-01..05` fixture. Do not reuse those IDs.

If the table is sourced, import it under a new mission-maneuver ID family, for example:

- `G4-OAMS-EVT-001` spacecraft/booster separation
- `G4-OAMS-EVT-002` adapter station-keeping attempt
- `G4-OAMS-EVT-003` attitude realignment
- `G4-OAMS-EVT-004` pursuit burn
- `G4-OAMS-EVT-005` isolation burn

Before dynamic validation, verify each GET, burn duration, TCA mapping, delta-V and propellant-used figure against the source table. The existing `THR-SC4-*` fixture should remain reserved for flight-derived torque/coupling validation.

## 7. Gemini IV flown re-entry candidate update

The candidate package states a continuous clockwise 15°/s Rate Command roll from entry interface through peak heating, stopping near 40,000 ft, with L/D around 0.18.

Current runtime already carries 15°/s as an explicitly estimated structural value in `mission.json` and keeps the flown zero-lift procedure distinct from nominal lifting guidance. Therefore this package should **not** automatically upgrade the procedure to `historical`.

To graduate the 15°/s value and checklist sequence, add exact Mission Report / crew-procedure / transcript locators for:

- 15°/s command rate;
- commanded direction;
- entry-interface initiation;
- roll termination altitude;
- exact Rate Command / RCS configuration;
- any RCS heater/valve/bus-voltage prerequisites.

Once sourced, update `reentry_flown`, the procedure JSON and scenario assertions together.

## 8. Promotion checklist

For each candidate row/value before runtime promotion:

- [ ] exact source ID and document title/revision;
- [ ] page/figure/drawing number;
- [ ] SC-4 / Gemini IV applicability confirmed;
- [ ] coordinate frame/origin explicitly defined where geometry is involved;
- [ ] conflict against current SEDR/MR/NESC evidence resolved in writing;
- [ ] confidence/status assigned using `REFERENCE_POLICY.md`, not the incoming label;
- [ ] generated cockpit/runtime data updated through its authoritative pipeline;
- [ ] regression/procedure test added from an independent observable where possible;
- [ ] roadmap/reference-debt status updated without overclaiming historical validation.

## Recommended order

1. Resolve the coordinate datum from the claimed McDonnell/SEDR source.
2. Verify the battery/source architecture conflict.
3. Verify the M1C/M3C panel envelopes.
4. Verify breaker labels/ratings and bus mapping row by row.
5. Verify thruster station/radius/TCA family assignment.
6. Verify OAMS maneuver table GET/delta-V/propellant rows.
7. Verify the 15°/s zero-lift checklist locators.
8. Only then promote candidate records into `controls.csv`, `electrical.json`, `thrusters.csv`, mission procedures and historical validation tests.
