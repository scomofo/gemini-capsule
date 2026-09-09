# Reference Debt and Source Acquisition Queue

This document tracks unresolved historical-data debt that is safe to work on in parallel with runtime development. It is not a second roadmap. It answers a narrower question: **which current estimates are blocking a claim of historical fidelity, what source should replace each estimate, and what may proceed before that source is found?**

Use this alongside `docs/REFERENCE_SOURCES.md`, `reference/datum_sheet.md`, and the evidence rules in `docs/REFERENCE_POLICY.md` once that document lands.

## Priority rule

Work reference debt in this order:

1. values that can invalidate geometry/reach work;
2. values that materially change dynamics or control response;
3. values that change electrical/procedure behaviour;
4. cosmetic/reference-only details.

A placeholder may support software development, but it must remain visibly marked and must not be used to claim historical validation.

## P0 — Cabin geometry and crew station (blocks M1C / M3C)

Current unresolved values in `reference/datum_sheet.md` include pressure-vessel width, command-pilot design eye point, seat back angle, eye-to-panel distance, panel tilts/toe-in, and hatch-window clear opening.

### Primary source targets

- **SEDR 300 Volume I — Long Range and Modified Configurations**. This is the configuration applicable to GT-3 / GT-4 / GT-7, so it must take precedence over Volume II when a rendezvous-configuration panel or subsystem differs.
  - Public scan: https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf
  - Alternate scan/index: https://www.ibiblio.org/mscorbit/document.php
- **McDonnell drawing 52-00005 — Interior Arrangement, “Gemini” Spacecraft (Inboard Profile)**, identified in NARA Gemini drawing indexes. This is a high-value acquisition target because it should anchor station geometry rather than photograph proportions.
  - Drawing index/reference lead: https://www.spaceinminiature.com/ref/gem/nara_files25.html
- **Gemini IV spacecraft photographs**, used only after drawing geometry is established, for seat-view/window/panel alignment.
  - NASA Gemini IV gallery: https://www.nasa.gov/gallery/gemini-iv/
  - Useful preflight interior photo ID: `104-KSC-65C-3493`.
  - Smithsonian Gemini IV object record and image set: https://airandspace.si.edu/collection-objects/capsule-gemini-iv/nasm_A19670209000

### Exit condition

M1C/M3C historical geometry may not be called complete until:

- the design eye point and every primary panel plane are sourced or reproducibly derived from sourced drawing datums;
- left-seat seat-view renders have been compared against known Gemini IV interior photography;
- confidence-A geometry meets the project overlay tolerance;
- no reach result depends on the current provisional 0.85 m reach sphere alone.

## P0 — Gemini IV mass, CG and re-entry state (M4A / M4C)

The Gemini IV mission report already resolves several current placeholders.

Primary source:

- **Gemini Program Mission Report: Gemini IV**, MSC-G-R-65-3 / NASA-TM-X-60404.
  - NASA NTRS record/PDF: https://ntrs.nasa.gov/archive/nasa/casi.ntrs.nasa.gov/19670095754.pdf

### Reported spacecraft weight-and-balance values (§3.3)

| Condition | Reported weight | Approx. SI | Reported CG coordinates |
|---|---:|---:|---|
| Launch, gross | 7,879.05 lb | 3,573.88 kg | X -1.29 in, Y -1.43 in, Z 105.32 in |
| Retrograde | 5,432.44 lb | 2,464.11 kg | X +0.05 in, Y -1.65 in, Z 129.49 in |
| Re-entry (0.05 g) | 4,725.71 lb | 2,143.55 kg | X +0.02 in, Y -1.58 in, Z 135.21 in |
| Main parachute deployment | 4,415.30 lb | 2,002.75 kg | X +0.02 in, Y -1.74 in, Z 129.94 in |

**Do not copy the report CG coordinates directly into `mass_properties.json` yet.** The report's coordinate reference must first be mapped explicitly to the simulator body-frame origin and axis signs. That transform should be documented and unit-tested.

### Re-entry offset and trim

The mission report states that the actual Gemini IV vertical CG offset during re-entry was **1.56 in (39.624 mm)**, versus an intended preflight ballast offset of 1.46 in. It reports an approximately **10° trim angle of attack** during maximum heating.

These values should replace the current generic placeholder only after the body-axis/reference-point mapping is explicit.

### Historical-scenario implication

Gemini IV did **not** execute a nominal computer-controlled lifting re-entry. The mission report describes a zero-lift re-entry trajectory with manual guidance after the onboard computer could not be used for re-entry. Therefore:

- the simulator may still implement Gemini lifting guidance as a spacecraft capability;
- the **Gemini IV historical mission acceptance scenario should reproduce the actual manual/zero-lift strategy**, not silently substitute the nominal automatic guidance law;
- M4 procedure tests should distinguish `nominal capability` from `Gemini IV flown procedure`.

This is a high-value historical correction because it affects both procedure tests and the expected re-entry trajectory.

## P0 — Thruster geometry and control authority (M4A)

Current OAMS/RCS positions in `assets/data/spacecraft/thrusters.csv` are estimated.

Primary source path:

1. SEDR 300 Volume I propulsion/control-system figures for GT-4 configuration.
2. McDonnell/NARA propulsion installation drawings if available.
3. Gemini IV mission report anomaly/performance sections as an independent validation source for actual torque and coupled-axis behaviour.

The Gemini IV report contains useful flight evidence: documented thruster failures/misalignments, measured firing intervals, and resulting cross-axis rates/torques. Those observations can be used as **validation targets**, but should not be used to reverse-engineer installation geometry when a drawing exists.

### Exit condition

A thruster row may graduate from `[estimated]` only when position, direction and thrust source are traceable. The full table should then pass:

- pure-couple sanity tests for intended attitude pairs;
- expected translational-force direction tests;
- torque/acceleration comparisons against at least one documented Gemini performance case.

## P1 — Electrical capacities, loads and protection (M3D / M4 procedures)

The current electrical topology is useful software scaffolding, but source/load values remain estimated: battery capacity, open-circuit voltage, internal resistance, load currents, and undervoltage thresholds.

### Source complication

The 30 September 1965 Volume I Familiarization Manual notes that **Section 8 was contained in a confidential supplement**. Public copies may therefore contain panel illustrations while omitting some detailed electrical data. This likely explains why topology is easier to source than quantitative load data.

### Source acquisition order

1. Search for a declassified SEDR 300 Volume I electrical supplement / Section 8 revision applicable to spacecraft 4.
2. Search Gemini spacecraft operation handbooks/checklists for battery/bus limits and switch/breaker procedures.
3. Use Gemini IV mission report electrical-system performance data to bound values when exact component tables remain unavailable.
4. Keep synthetic load currents clearly marked as tuning values until a source is located.

A procedure can be historically validated before the analog voltage-sag model is exact **only if** switch topology, breaker gating and powered/unpowered consequences are source-correct.

## P1 — Panel inventory and labels (M3B / M3C)

`COCKPIT_SPEC.md` and generated panel data should be checked specifically against **Spacecraft 4**, not a generic or later rendezvous Gemini panel.

High-value tasks:

- verify every M3B `spec_id` against the Volume I panel figures;
- identify any controls inherited accidentally from Gemini 5+ rendezvous configurations;
- reconcile sequence-light labels/order for SC-4;
- create a per-panel evidence matrix: drawing / photo / manual text / still estimated.

## P2 — Earth/sky visual references (M2C / M5A)

These are lower risk than geometry and dynamics but can be worked independently:

- acquire Blue Marble/night/cloud source assets with provenance;
- acquire the chosen star catalogue and record epoch/magnitude filtering;
- identify the exact Gemini IV photograph/time used for Earth-limb/terminator validation and document camera/window assumptions.

## Source ingestion checklist

For every source promoted into the project reference library:

- record title, document number, revision/date, spacecraft applicability, retrieval URL and retrieval date;
- record whether the source is primary, secondary or visual cross-check;
- record the exact page/figure/table used for every extracted value;
- preserve original imperial units alongside SI conversions;
- never replace a placeholder without also updating its confidence/provenance field;
- create a regression test when changing a source-backed value can affect dynamics, panel placement, reach or procedure timing.

## Safe parallel-work queue

The following tasks are safe while feature PRs continue:

1. Acquire/index SEDR 300 Volume I and extract SC-4 panel/layout figure locators.
2. Locate drawing 52-00005 and related interior-arrangement drawings.
3. Map Gemini IV mission-report CG coordinates into the simulator body frame.
4. Replace documented Gemini IV mass/CG-offset placeholders only after that mapping is reviewed.
5. Locate/declassify electrical Section 8 data or operation-handbook substitutes.
6. Build the per-panel evidence matrix for M3C.
7. Assemble a small curated Gemini IV seat-view photo set with photo IDs and mission/configuration notes.

None of these requires changing Claude's active M3/M4 runtime implementation.