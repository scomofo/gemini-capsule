# SC-4 Candidate Data Reconciliation

This note records an incoming Gemini IV / Spacecraft 4 engineering-data package without silently promoting it into runtime truth. The package is preserved under `reference/incoming/sc4/` exactly as a candidate source set.

## Incoming package

- `reference/incoming/sc4/gemini_sc4_electrical_fixture.json`
- `reference/incoming/sc4/gemini_sc4_electrical_schedule.csv`
- associated candidate claims supplied with the package for re-entry roll rate, OAMS firing cases, panel geometry and thruster installation stations

The uploaded electrical fixture contains 30 components: nine switches, two indicator lamps, one contactor and eighteen circuit breakers. It identifies itself as revision `1965-06-03-FLIGHT-VALIDATED` and marks every component `Historical`, but it does not include a source ID, document revision, page/figure/drawing locator, spacecraft configuration locator, or extraction note per row.

Under `REFERENCE_POLICY.md`, that means the package is **source-pending** regardless of its internal `trace_status` labels. Runtime and cockpit rows must not be upgraded to `validated` / confidence A-B from this package alone.

## 0. Locator pass — 2026-09-09

The first primary-source reconciliation pass is complete enough to divide the incoming claims into three classes:

- **SUPPORTED** — an applicable source and reproducible locator were found. The value may be promoted only to the confidence/status permitted by that source.
- **CONTRADICTED** — an applicable source gives a materially different value, identity, topology or event time. Do not promote the incoming value.
- **SOURCE-PENDING** — the claim remains plausible or useful, but the exact source needed by `REFERENCE_POLICY.md` has not been located.

### Claim-by-claim locator matrix

| Incoming claim | Result | Primary / engineering locator | Disposition |
|---|---|---|---|
| Gemini IV retrofire at GET `097:59:00` | **CONTRADICTED** | Gemini IV Mission Report `MSC-G-R-65-3`, Table 4-I / re-entry event sequence; NASA Historical Data Book SP-4012 Vol. II Table 2-40: retrofire `97:40:01`, splashdown `97:56:12` | Reject incoming GET. The mission had already landed before 97:59. |
| 15 deg/s rolling re-entry | **SUPPORTED WITH IMPORTANT QUALIFICATION** | `MSC-G-R-65-3` crew section pp. 7-12–7-13: command pilot inserted a **15 deg/s left-roll command**; control-system evaluation p. 5-22: telemetry shows **6.5 deg/s established at GET 97:42:52.5**, with last commanded roll-thruster activity at 97:43:15 | Promote 15 deg/s only as the commanded crew input, not as a continuously maintained actual roll rate. |
| Roll maintained at 15 deg/s through max-q | **CONTRADICTED** | `MSC-G-R-65-3` pp. 5-22–5-25 and Fig. 5.1-13: actual roll rose from 6.5 to 11.5, then 17.5, reaching about 65 deg/s before drogue; max-q occurred during the high-rate interval | Historical scenario must eventually reproduce the gyro-off / failed-thruster growth, not clamp truth to 15 deg/s. |
| Stop roll near 40,000 ft | **CONTRADICTED / NOT THE FLOWN RESPONSE** | `MSC-G-R-65-3` pp. 5-22–5-25 and pp. 7-12–7-13: crew made no further roll-rate control attempt; spacecraft was still rolling roughly 60 deg/s when drogue was commanded | Do not encode a 40,000-ft roll-stop as flown Gemini IV behavior. |
| Full-lift to ~400,000 ft, then rolling zero-lift | **SUPPORTED** | `MSC-G-R-65-3` p. 5-22: full-lift attitude held until GET 97:42:52.5 at approximately 400,000 ft, when the roll was established | Suitable historical event boundary. |
| Gemini IV zero-lift open-loop entry after computer/IGS problem | **SUPPORTED** | `MSC-G-R-65-3` p. 5-22 and mission narrative; NASA SP-4012 Table 2-40 | Keep nominal lifting capability separate from the flown Gemini-IV rolling scenario. |
| L/D approximately 0.18 | **SOURCE-PENDING AS A NUMERIC VALUE** | `MSC-G-R-65-3`, Fig. 5.1-5 p. 5-65 gives postflight angle-of-attack and lift-to-drag curves derived with the 1.56-in c.g. offset | The figure is the right source family, but the candidate numeric 0.18 still needs an explicit figure extraction at a defined Mach/time before promotion. |
| Candidate `Table 5.1-VIII` is an OAMS maneuver/firing table | **CONTRADICTED** | `MSC-G-R-65-3`, **Table 5.1-VIII, p. 5-59, “ANGULAR ACCELERATIONS DURING THE RCS SYSTEM TEST”** | Do not attach Table 5.1-VIII provenance to the five incoming OAMS maneuver rows. |
| RCS test Ring B, TCA 5/6 | **SUPPORTED** | `MSC-G-R-65-3`, Table 5.1-VIII p. 5-59: pitch `+2.1`, roll `-0.8`, yaw `+0.02 deg/s²` | Can populate the existing THR-SC4-02 report fixture. |
| RCS test Ring A, TCA 5/6 | **SUPPORTED** | same table: `+3.9`, `+0.13`, `0 deg/s²` | Can populate THR-SC4-02. |
| RCS test Ring B, TCA 1/2 | **SUPPORTED** | same table: `-3.7`, `-0.16`, `+0.03 deg/s²` | Can populate THR-SC4-02. |
| RCS test Ring A, TCA 1/2 | **SUPPORTED** | same table: `-3.6`, `-0.18`, `0 deg/s²` | Can populate THR-SC4-02. |
| RCS test Rings A+B, TCA 5/6 | **SUPPORTED** | same table: `+5.3`, `-0.65`, `-0.45 deg/s²` | Can populate THR-SC4-02. |
| Incoming OAMS case 01 separation at `00:00:12`, 3.2 s | **CONTRADICTED** | `MSC-G-R-65-3` Table 5.1-IV / §5.1.5.3.1: actual spacecraft separation about `00:06:05`; aft TCA 9/10 fired **4.9 s** | Reject the incoming row as historical. |
| Incoming five OAMS maneuver rows collectively | **CONTRADICTED AS “TABLE 5.1-VIII”; ROW VALUES SOURCE-PENDING** | `MSC-G-R-65-3` Table 4-IV pp. 4-16 onward contains the actual detailed station-keeping maneuver list; Table 5.1-IV pp. 5-52 onward gives guidance/control events | Preserve under a separate candidate event family only; do not merge into THR-SC4 IDs. |
| Four main silver-zinc batteries = 45 Ah | **SUPPORTED** | SEDR 300 Vol. I, §V “Systems Units — Silver-Zinc Batteries”, p. **5-16** | Current runtime family is correct. |
| Three squib batteries = 15 Ah | **SUPPORTED** | SEDR 300 Vol. I p. **5-16** | Current runtime family is correct. |
| SC-4 adapter module = six 400 Ah batteries | **SUPPORTED** | SEDR 300 Vol. I p. **5-16**; Fig. **5-6**, p. **5-9** labels SC-4 batteries 1A/1B/1C and 2A/2B/2C; `MSC-G-R-65-3` §3.1.2.6 / Table 3-I p. **3-13** confirms six adapter batteries | Current runtime inventory is correct. Incoming “four main adapter 45-Ah” interpretation is not a replacement for the six adapter batteries. |
| All silver-zinc batteries 28.8–29.9 V open circuit | **SUPPORTED** | SEDR 300 Vol. I p. **5-16** | Keep current source-backed voltage range. |
| Distinct Main Bus A and Main Bus B flight rails | **CONTRADICTED BY THE LOCATED SC-3/4 POWER SCHEMATIC** | SEDR 300 Vol. I **Fig. 5-4 p. 5-6, Schematic—Electrical Power System (S/C 3 & 4)** shows a `MAIN BUS`, `COMMON CONTROL BUS`, and two OAMS squib buses, with BUS TIE #1/#2 | Do not replace the runtime with candidate Main A/B topology. A future model should add the two OAMS squib buses and explicit tie logic instead. |
| BUS-TIE used to parallel candidate Main Bus A/B | **CONTRADICTED** | SEDR 300 Vol. I p. **5-12**: BUS-TIE switches normally OFF; connect **main-bus power to the OAMS squib buses** when required. Gemini technical summary also describes squib/control buses and emergency main-bus ties | Rewrite future topology from the SEDR schematic, not the candidate A/B cross-tie. |
| Candidate 30 electrical rows are all “Historical” | **SOURCE-PENDING / SOME TOPOLOGY CONTRADICTED** | SEDR 300 Vol. I Fig. **3-5 Sheet 4 of 5, S/C 4, p. 3-24** is the applicable panel reference. Visible historical labels include MAIN BATTERIES, SQUIB BATTERIES, BUS TIE, ATT IND, AC POWER, RCS HTRS, etc. | Each candidate faceplate, breaker rating and coordinate still needs row-level figure/drawing evidence. Do not promote the fixture’s blanket `Historical` label. |
| Exact candidate breaker labels such as `OAMS LOGIC`, `BUS A TIE`, `TM XMITTER 1`, `SQUIB BUS TIE` | **SOURCE-PENDING** | No matching SC-4 row-level locator found in this pass. SEDR Fig. 3-5 Sheet 4 and sequence-system breaker references are the next authorities to inspect | Keep as candidate only. |
| McDonnell drawing `52-00005` exists | **SUPPORTED AS DRAWING IDENTITY ONLY** | National Archives/JSC drawing index: McDonnell **52-00005, “Interior Arrangement ‘Gemini’ Spacecraft (Inboard Profile)”**, early version dated **1/29/62** | Useful baseline, but not sufficient for SC-4 as-flown coordinates. |
| `52-00005` directly validates SC-4 panel coordinates/18°/22° tilts | **NOT SUPPORTED** | The indexed drawing is explicitly an early 1962 version and includes pre-flight-design features; `MSC-G-R-65-3` Table 3-I p. 3-13 states SC-4 instrument panels were modified | Exact incoming panel envelopes and angles remain source-pending. Need an SC-4-effective drawing/FCN or dimensioned SEDR figure. |
| Candidate nose-apex `Xa/Ya/Za` is the Gemini structural coordinate frame used by runtime | **CONTRADICTED / DIFFERENT FRAME** | `MSC-G-R-65-3` p. **3-12**: spacecraft Z-axis reference 13.44 in aft of the LV/spacecraft mating plane; X/Y referenced to vehicle centerline. NESC-IB-22-05 Appendix B §B.1 p. **182** (document p. 203): legacy Gemini `X=starboard`, `Y=zenith`, `Z=forward`, origin 13.44 in aft of mating plane | Candidate panel coordinates need their own drawing-frame definition and an explicit transform before use. |
| RCS jet geometry candidate `Xa 218.5..225.8`, radius 18.2 in | **CONTRADICTED / DATUM UNRESOLVED** | NESC-IB-22-05 Table **B.1 p. 184** and **B.2 p. 185** provide Ring A/B jet locations in the modern Gemini body frame. Ring-B axial coordinate is 183.17 in and transverse coordinates use 14.9/12.31 in components | Do not use candidate stations/radius without a proven transform to the NESC/structural frame. |
| OAMS jet stations/radius candidate `Xa 309.2..314.5`, `R=48.5` | **CONTRADICTED / DATUM UNRESOLVED** | NESC-IB-22-05 Table **B.4 p. 188** gives OAMS positions: jets 1–10 at X=20.0 in; 11/12 at X=103.2; 13–16 at X=104.8, with explicit transverse coordinates | NESC table is the current independent engineering locator; candidate geometry requires a drawing-frame transform before comparison. |
| OAMS jets 9/10 are 85 lbf, jets 11/12 are 100 lbf | **CONTRADICTED** | NESC-IB-22-05 Table **B.5 p. 189**: jets **9/10 = +100 lbf axial**; jets **11/12 = (-79.9, ±29.1, 0) lbf**, magnitude 85 lbf | Current runtime TCA-family assignment is correct; reject incoming assignment. |
| OAMS attitude jets 1–8 = 25 lbf | **SUPPORTED** | NESC-IB-22-05 Table **B.5 p. 189** | Keep. |
| Gemini minimum impulse: 25-lbf attitude 0.25 lb·s; 85-lbf translation 21.3 lb·s; 100-lbf translation 25 lb·s | **SUPPORTED** | NESC-IB-22-05 Table **B.6 p. 189** | Current runtime source family is correct. |
| RCS command mapping 5+6 pitch+, 1+2 pitch−, 3+4 yaw+, 7+8 yaw−, 3+7 roll+, 4+8 roll− | **SUPPORTED** | NESC-IB-22-05 Table **B.7 p. 189**; Gemini IV Mission Report Fig. 3-12 also shows the same functional mapping | Current ACE command-map basis is supported. |

## 1. Electrical inventory — resolved at family level

Current runtime evidence is now strongly located rather than merely described:

- **SEDR 300 Vol. I p. 5-16** — four 45 Ah main batteries, three 15 Ah squib batteries, six 400 Ah adapter batteries for S/C 4, 28.8–29.9 V open circuit.
- **SEDR 300 Vol. I Fig. 5-6 p. 5-9** — SC-4 adapter module physically labels six batteries as 1A/1B/1C and 2A/2B/2C.
- **Gemini IV Mission Report §3.1.2.6 / Table 3-I p. 3-13** — adapter battery module contained six silver-zinc batteries, and SC-4 electrical configuration was otherwise the SC-3 configuration except for specified changes.

Therefore the incoming narrative’s interpretation of four 45-Ah units as “Main Adapter” batteries and two separate 15-Ah re-entry batteries must **not** replace the source-backed hardware inventory.

The current runtime still has an implementation simplification: it models all four 45-Ah main batteries, all three squib batteries and six adapter batteries as individually crew-switched sources. Exact SC-4 switch grouping remains a separate cockpit/source problem.

## 2. Electrical topology — candidate A/B buses rejected

The applicable SC-3/4 schematic is **SEDR 300 Vol. I Fig. 5-4 p. 5-6**. It shows:

- MAIN BUS;
- COMMON CONTROL BUS;
- OAMS SQUIB BUS #1;
- OAMS SQUIB BUS #2;
- MAIN BATTERIES and adapter batteries;
- SQUIB BATTERIES;
- BUS TIE #1 and BUS TIE #2;
- retro and landing squib-bus paths.

The operating description at **p. 5-12** states the BUS-TIE switches normally remain OFF and provide a way to connect main-bus power to the OAMS squib buses when necessary. The broader Gemini technical summary describes the squib/control system as three diode-isolated 15-Ah batteries feeding two redundant squib buses and the control bus, with emergency main-bus tie capability.

This is materially different from the incoming Main Bus A / Main Bus B / Reentry A / Reentry B / Essential / Pyrotechnic rail model.

**Runtime implication:** the next historical M3D refinement should expand the current collapsed `main` + `common_control` topology to include the two OAMS squib buses and explicit tie/arming logic. It should not implement the candidate A/B topology.

## 3. Coordinate-system conflict — resolved enough to reject direct import

The candidate package defines component coordinates as `Xa / Ya / Za` relative to a stated nose-apex convention (`Xa = 100.00 in`), with Xa longitudinal, Ya lateral and Za vertical.

Applicable evidence says:

- **Gemini IV Mission Report p. 3-12 / Fig. 3-1(b) p. 3-24** — spacecraft dimensional axes use a Z-axis reference 13.44 in aft of the LV-spacecraft mating plane, with X/Y referenced to the centerline.
- **NESC-IB-22-05 Appendix B §B.1 p. 182 (document p. 203)** — original Gemini documentation uses legacy `X=starboard`, `Y=zenith`, `Z=forward`; NESC converts the tabulated data to modern `X=forward`, `Y=starboard`, `Z=down`; origin remains 13.44 in aft of the mating plane.

The current `GeminiFrame` matches this documented mapping. The candidate nose-apex frame does not.

Candidate panel or thruster coordinates therefore must not be fed through `GeminiFrame.legacy_in_to_body_m()` unless a source defining that candidate drawing coordinate system and its transform is produced.

## 4. Panel geometry — drawing identity found, exact dimensions not found

The National Archives/JSC drawing index identifies:

- **52-00005 — “Interior Arrangement ‘Gemini’ Spacecraft (Inboard Profile)”**;
- McDonnell Aircraft Co.;
- indexed version dated **1/29/62**;
- archived image captures include front and side views.

That establishes the drawing identity, not the incoming SC-4 dimensions. The indexed version is an early design containing features that were never flown. In addition, the Gemini IV Mission Report **Table 3-I p. 3-13** explicitly states that SC-4 instrument panels were modified.

Applicable as-flown visual configuration references now include:

- **SEDR 300 Vol. I Fig. 3-5 Sheet 3/4 of 5, S/C 4, pp. 3-23–3-24**, instrument panels and controls;
- **Gemini IV Mission Report Fig. 3-14 p. 3-37**, spacecraft controls and displays.

Neither source located in this pass establishes the candidate numerical panel bounds or the 18° / 22° panel angles. Those values remain source-pending and may not satisfy M1C/M3C geometry acceptance.

## 5. Thruster installation geometry — independent engineering tables located

NESC-IB-22-05 Appendix B gives a useful independent engineering dataset in the simulator’s modern body-axis convention:

- **Table B.1 p. 184** — Gemini RCS Ring A jet locations;
- **Table B.2 p. 185** — Gemini RCS Ring B jet locations;
- **Table B.3 p. 185** — RCS force vectors;
- **Table B.4 p. 188** — OAMS jet locations;
- **Table B.5 p. 189** — OAMS force vectors;
- **Table B.6 p. 189** — minimum impulse;
- **Table B.7 p. 189** — RCS command responses;
- **Table B.8 p. 190** — OAMS command responses.

This is especially valuable because current runtime OAMS geometry had partially been calibrated from the same THR-SC4-01 torque case later used as a regression. The NESC location tables are an independent geometry source and can break that circularity.

The incoming TCA-family assignment is directly contradicted by Table B.5:

- TCA 9/10: 100 lbf, forward-body-axis force;
- TCA 11/12: 85 lbf resultant, components `-79.9` axial and `±29.1` lateral;
- TCA 13–16: approximately 100 lbf resultant with small axial cant;
- TCA 1–8: 25 lbf attitude control.

A dedicated follow-up PR should replace currently derived/estimated jet locations with the NESC coordinates **only after** a regression verifies the NESC body frame and SC-4 applicability against the Gemini IV Mission Report torque/failure cases.

## 6. OAMS maneuver table — candidate citation rejected

The incoming five-event table is not Mission Report Table 5.1-VIII. The real **Table 5.1-VIII, p. 5-59**, is the RCS angular-acceleration table.

The actual Gemini-IV station-keeping maneuvers are in **Mission Report Table 4-IV pp. 4-16 onward**. For example:

- spacecraft separation occurs at approximately GET `00:06:05`;
- §5.1.5.3.1 states aft TCA 9 and 10 fired for **4.9 s** for the separation maneuver;
- Table 4-IV begins with an aft maneuver at about `00:06:04.71`, followed by further aft/up burns at their actual GETs.

This directly conflicts with the candidate Case 01 `00:00:12`, 3.2-s event and undermines the candidate table as a flight-validated transcription.

If any of the five candidate maneuver rows can be traced to a real source, import them under a new `G4-OAMS-EVT-*` family. Never reuse the `THR-SC4-*` IDs, which are reserved for torque/coupling validation.

### Table 5.1-VIII is now transcribable

The previously pending RCS test numbers can be copied directly from p. 5-59:

| Ring | TCA | Pitch deg/s² | Roll deg/s² | Yaw deg/s² |
|---|---|---:|---:|---:|
| B | 5,6 | +2.1 | -0.8 | +0.02 |
| A | 5,6 | +3.9 | +0.13 | 0 |
| B | 1,2 | -3.7 | -0.16 | +0.03 |
| A | 1,2 | -3.6 | -0.18 | 0 |
| A+B | 5,6 | +5.3 | -0.65 | -0.45 |

The report text says the approximately 2:1 pitch-acceleration difference between rings A and B when TCA 5/6 were fired established that **TCA 5B was not operating**. This is an appropriate independent flight-data gate for the RCS geometry/control model.

## 7. Gemini IV flown re-entry — corrected historical model

The incoming package has one important useful number but an incorrect interpretation.

### What is source-backed

- Computer/IGS closed-loop re-entry was unavailable; an open-loop rolling zero-lift technique was flown.
- A full-lift attitude was held until **GET 97:42:52.5**, approximately 400,000 ft.
- The command pilot inserted a **15 deg/s left-roll command** in re-entry rate command.
- The roll-rate gyro had been switched off before the roll was established.
- Telemetry shows an actual **6.5 deg/s** roll rate established at 97:42:52.5.
- Last commanded roll-thruster activity occurred at **97:43:15**.
- Thereafter the rate grew due to RCS failure/cross-coupling and aerodynamics: roughly 11.5 deg/s by 97:46:05, 17.5 deg/s by 97:48:00, and approximately 65 deg/s before drogue.
- The crew made no further attempt to control the roll rate; drogue was deployed while the spacecraft was still rolling about 60 deg/s.

### What should change in the simulator later

The existing structural scenario should no longer conceptually model “15 deg/s continuously held through heating.” Instead, the historical acceptance target should become:

1. hold full lift to the 400,000-ft / 97:42:52.5 boundary;
2. apply the sourced **15 deg/s left-roll command**;
3. represent the roll gyro disengagement;
4. establish the telemetry-compatible initial roll response;
5. model the B-ring TCA 5 failure and yaw/pitch cross-coupling so roll grows without continued crew roll commands;
6. compare the resulting roll-rate history against Fig. 5.1-13 and the p. 5-22–5-25 narrative;
7. keep the procedure tagged below `historical` until the exact checklist/control positions are also tied to the applicable SC-4 crew-procedure source.

The candidate `097:59:00` retrofire time and “stop roll at 40,000 ft” step must be discarded.

## 8. Breaker/control matrix — still source-pending row by row

The candidate 30-component fixture is useful as a search index, but no evidence found in this pass supports promoting all 30 rows as historical.

The applicable SC-4 panel authority is **SEDR 300 Vol. I Fig. 3-5 Sheet 4 of 5, S/C 4, p. 3-24**. Visible labels include, among others:

- BOOST INST / RETRO INST;
- O2 & H2O INST;
- BIO MED INST / BIO MED RCDR;
- DCS PWR;
- RADAR PWR;
- ACME;
- RCS HTRS;
- TAPE RCDR PWR;
- ATT IND;
- AC POWER;
- BUS TIE;
- MAIN BATTERIES;
- SQUIB BATTERIES.

The sequence-system manual also provides functional breaker identities associated with timers, sequence lights and retro sequencing. These source families should be transcribed directly rather than back-fitting the incoming CB-01..CB-18 labels.

Until that row-level transcription exists, ratings/coordinates such as `OAMS LOGIC 10 A`, `BUS A TIE 50 A`, `TM XMITTER 1 10 A`, and `SQUIB BUS TIE 30 A` remain **source-pending**.

## 9. Promotion checklist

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

## Recommended implementation order after this locator pass

1. **Transcribe Table 5.1-VIII into THR-SC4-02** — the exact flight values are now located.
2. **Replace derived/estimated RCS/OAMS locations from NESC Appendix B** in a focused propulsion-calibration PR, preserving confidence as engineering-derived rather than dimensioned SC-4 drawing truth.
3. **Correct the flown re-entry scenario semantics**: 15 deg/s is a command; 6.5 deg/s is the initially established actual rate; then model the documented failure-driven growth.
4. **Refine the electrical topology from SEDR Fig. 5-4** by adding the two OAMS squib buses and BUS-TIE behavior; do not create unsupported Main Bus A/B rails.
5. **Transcribe the S/C 4 panel directly from SEDR Fig. 3-5 Sheet 4** and reconcile actual labels against the current `untraced`/`proxy` rows.
6. **Continue the drawing search for SC-4-effective panel geometry/FCNs.** Do not use early 52-00005 dimensions alone for the <1 cm M3C gate.
7. Keep the incoming 30-row fixture as a preserved search lead until each surviving row has a real locator.
