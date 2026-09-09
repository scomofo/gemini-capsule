# Reference Evidence and Provenance Policy

This document defines how historical evidence becomes simulation data. It complements `REFERENCE_SOURCES.md`; that file lists sources, while this file governs confidence, conflict resolution, traceability, and graduation from placeholder to accepted value.

## 1. Evidence hierarchy

Use the most specific source that directly describes the exact spacecraft/configuration being modelled. When sources disagree, prefer in this order:

1. Dimensioned McDonnell/NASA drawing for the exact spacecraft/configuration.
2. Mission-specific engineering or post-flight report.
3. Familiarization Manual drawing/table for the matching configuration.
4. Museum measurement or calibrated 3D scan of the correct vehicle.
5. Photograph with recoverable camera geometry or known scale.
6. General programme documentation describing multiple Gemini vehicles.
7. Secondary reference used only to locate or cross-check primary material.
8. Engineering estimate used only when no better source exists.

A newer source does not automatically outrank an older one; configuration specificity wins.

## 2. Required citation locator

A source ID alone is not enough for values that affect geometry, dynamics, systems behaviour, or acceptance tests. Record a locator whenever possible:

`SOURCE_ID | document title/revision | page/figure/drawing number | spacecraft/configuration | extracted value | confidence`

Examples:

- `FAM | SEDR 300 Vol I rev X | §7 p. 7-42 Fig. 7-18 | SC-4 | OAMS attitude thrust 25 lbf | drawing`
- `MR | Gemini IV Mission Report | trajectory table X | Gemini IV | insertion inclination 32.53 deg | measured`

If a locator cannot be supplied, the value must not graduate above `[estimated]` or confidence C.

## 3. Confidence vocabulary

Use the same vocabulary across datum sheets, cockpit data, physics tables, and asset metadata.

| Tag | Meaning | Allowed use |
|---|---|---|
| `[measured]` | Direct measurement, telemetry, or calibrated museum measurement | Acceptance baseline |
| `[drawing]` | Explicit value from a dimensioned engineering drawing/table | Acceptance baseline |
| `[derived]` | Computed only from accepted measured/drawing values; derivation recorded | Acceptance baseline if derivation is reproducible |
| `[photo]` | Recovered from a photo with known scale/camera assumptions | Provisional geometry; requires cross-check for confidence-A use |
| `[described]` | Qualitative/ordinal behaviour from manuals/checklists without a direct numeric value | Functional implementation, not numeric calibration |
| `[estimated]` | Engineering placeholder or inferred value | Prototype only; must stay visibly flagged |

Cockpit confidence letters map as follows: A = measured/drawing/verified derived, B = clear source but incomplete dimensional certainty, C = photo/description/inference, D = estimate.

## 4. Conflict resolution

When two credible sources disagree:

1. Confirm both refer to the same spacecraft number, mission phase, and hardware revision.
2. Record both values in the relevant note or datum row instead of silently choosing one.
3. Prefer the source closest to the as-flown configuration.
4. If uncertainty remains, keep the implemented value provisional and define the impact of the uncertainty.
5. Add a validation task that can resolve it by drawing, museum measurement, mission telemetry, or photo overlay.

Never average conflicting engineering values unless the model explicitly represents a range or tolerance.

## 5. Graduation rule

A provisional value may become an accepted simulation datum only when all of the following are true:

- a source locator is recorded;
- spacecraft/configuration applicability is explicit;
- units and coordinate/frame conventions are explicit;
- no unresolved higher-authority conflict exists;
- any derivation can be reproduced;
- dependent tests/overlays pass.

Changing an accepted datum must trigger review of every dependent geometry, system, physics, and acceptance test.

## 6. Traceability chain

For high-impact values, maintain this chain:

`source -> extracted datum/spec row -> generated data/resource -> runtime node/system -> automated/manual acceptance test`

Examples:

- panel drawing -> `COCKPIT_SPEC` row -> `controls.csv` -> control node -> overlay/reach test;
- mission report -> mission JSON -> orbit initial state -> propagator -> PHYSICS validation target;
- electrical schematic -> breaker/spec row -> electrical topology -> checklist procedure test.

A broken link in this chain is documentation debt and blocks a claim of historical accuracy.

## 7. Reference ingestion checklist

For every new primary document or measurement:

- assign a stable source ID;
- record title, revision/date, origin URL/archive, retrieval date, and licence/status;
- save the original without destructive edits;
- create notes separately from the source file;
- extract only values relevant to the current spacecraft/configuration;
- record page/figure/drawing locators;
- tag confidence immediately;
- update dependent datum/spec rows in the same change where practical.

## 8. Acceptance impact classes

Classify extracted values by impact so research effort goes to the right places first.

| Class | Examples | Rule |
|---|---|---|
| P0 | design eye, panel planes, window edges, body axes, thruster direction, mass/CG, mission epoch | Must be sourced before milestone acceptance that depends on it |
| P1 | gauge scales, switch labels/order, breaker topology, controller travel/deadband | Must be sourced before subsystem is called historically accurate |
| P2 | materials, fastener detail, wear, minor labels not used in procedures | May remain provisional through functional milestones |
| P3 | cosmetic unseen detail | Polish backlog |

## 9. No silent placeholder rule

Any estimate that reaches runtime must be identifiable from code/data comments or metadata. Placeholder values must not be presented in documentation, UI, tests, or PR descriptions as historically verified facts.
