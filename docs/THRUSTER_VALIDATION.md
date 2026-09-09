# Gemini IV Thruster Geometry and Control-Authority Validation

This note converts the current OAMS/RCS "estimated geometry" debt into source-backed requirements and flight-derived regression cases. It intentionally does **not** rewrite `assets/data/spacecraft/thrusters.csv`: exact installation coordinates still require source-backed geometry, but thrust family, jet numbering/roles, and several useful validation cases are already recoverable.

## Primary / high-authority sources

- **Gemini Program Mission Report: Gemini IV**, MSC-G-R-65-3 / NASA-TM-X-60404.
  - NASA NTRS: https://ntrs.nasa.gov/citations/19670095754
- **Gemini handling-qualities engineering summary**, NESC-IB-22-05, Appendix B. This consolidates Gemini RCS/OAMS command mappings, thrust vectors, minimum impulses, mass/inertia examples and the legacy coordinate conversion.
  - NASA NTRS: https://ntrs.nasa.gov/citations/20220013375
- **Project Gemini chronology / design summaries**, for the evolution and family-level thrust configuration.
  - NASA history: https://www.nasa.gov/history/SP-4002/p1b.htm
  - NASA SP-4203: https://www.nasa.gov/wp-content/uploads/2023/03/sp-4203.pdf

## 1. Source-backed thrust families

Gemini's liquid rocket arrangement is not eight identical OAMS manoeuvre engines.

The program design documentation shows:

- OAMS attitude control: **8 x 25 lbf**;
- OAMS manoeuvre/translation: **6 x 100 lbf** plus **2 x 85 lbf**;
- RCS: two independent rings, **8 x 25 lbf per ring**.

The 85-lbf pair provides reverse/deceleration thrust and is mounted/aimed differently from the 100-lbf manoeuvre complement. Later engineering summaries describe the translational pair as 85-lbf units facing forward/canted outboard while the 100-lbf units cover forward, lateral and vertical translation.

### Current-data consequence

The current `assets/data/spacecraft/thrusters.csv` assigns `100` lbf to **all eight** OAMS manoeuvre rows. Its comment acknowledges an 85-lbf exception but the table does not encode it.

That table is therefore a valid software fixture but **not yet an SC-4 source-backed thrust table**.

Do not patch the two rows merely by guessing which generated names correspond to the historical 85-lbf TCAs. First map generated IDs to historical TCA numbers / directions using the SEDR installation figure and the body-axis mapping.

## 2. Historical OAMS jet numbering and force vectors

NESC's Gemini appendix gives the OAMS force-vector set in the modern body convention. The high-level numbering/roles are:

| TCA | Role / force family |
|---|---|
| 1, 2 | 25-lbf attitude pair in one pitch direction |
| 3, 4 | 25-lbf attitude pair in one yaw direction |
| 5, 6 | 25-lbf attitude pair in opposite pitch direction |
| 7, 8 | 25-lbf attitude pair in opposite yaw direction |
| 9, 10 | 100-lbf axial translation pair |
| 11, 12 | 85-lbf reverse/deceleration pair; vectors are canted, not purely axial |
| 13, 14 | ~100-lbf lateral translation |
| 15, 16 | ~100-lbf vertical translation |

The NESC vector table is especially useful because TCAs 11/12 are represented with both axial and lateral vector components (approximately -79.9 / ±29.1 lbf in its modern axes), making the outboard cant explicit.

### Minimum impulse values

The same source gives nominal minimum impulse values:

- 25-lbf attitude jet: **0.25 lbf·s**;
- 85-lbf translational jet: **21.3 lbf·s**;
- 100-lbf translational jet: **25 lbf·s**.

These are stronger source targets than the current generic `min_impulse_ms` duration-only representation. A runtime implementation may still store valve duration, but the regression should be against impulse.

## 3. Historical RCS command mapping

Gemini RCS consists of two independent rings, each with eight 25-lbf jets. The standard jet-response map is:

| Command | Jet pair |
|---|---|
| pitch up | 5 + 6 |
| pitch down | 1 + 2 |
| yaw right (+yaw, +Z nose right) | 3 + 4 |
| yaw left (−yaw) | 7 + 8 |
| roll right | 3 + 7 |
| roll left | 4 + 8 |

This should become the canonical naming bridge between human-readable commands, historical TCA numbers and generated runtime IDs. A future sourced `thrusters.csv` should carry a `tca` field rather than losing the historical jet identity behind semantic names alone.

## 4. Gemini IV flight-derived regression cases

These cases are valuable because they validate the **combined geometry + CG + inertia + thrust** model against actual spacecraft response. They must not be used to reverse-engineer geometry when an installation drawing exists.

### THR-SC4-01 — OAMS TCA 9 apparent failure / TCA 10 torque

Gemini IV mission-report analysis found that the aft-firing TCAs 9 and 10 initially functioned normally, then TCA 9 apparently failed during the early station-keeping attempt.

The report calculates approximately:

- pitch-down attitude pair TCA 1/2 maximum torque: **-334 ft·lbf**;
- remaining aft-firing TCA 10 torque: **+340 ft·lbf**;
- resulting difference: about **+6 ft·lbf**, consistent with the ~+5 ft·lbf pitch-rate signal.

With TCA 9 failed, the single remaining axial thruster also introduced a transverse effect that the attitude system had to cancel. The report describes roughly **58 lbf normal to the spacecraft axis** from the reacting attitude thrusters.

**Regression use:** after source-backed TCA coordinates and CG are loaded, disable TCA 9 and fire the same complement. Calculated torque/sign and compensating control response should agree with this flight case within a documented tolerance.

### THR-SC4-02 — RCS system-test angular accelerations

Gemini IV's mission report includes an RCS operational-check table (Table 5.1-VIII). It should be transcribed into a machine-readable regression fixture before M4 re-entry control is considered historically validated.

Representative reported responses include pitch-pair tests with measured pitch accelerations on the order of a few deg/s² and visible cross-axis roll/yaw terms. These cross-axis components are particularly useful because an overly symmetric synthetic ring will incorrectly make them vanish.

**Regression use:** drive the recorded TCA combinations with the applicable mass/CG/inertia state and compare all three angular-acceleration axes, not just the commanded axis.

### THR-SC4-03 — failed RCS pitch thruster cross-coupling

Gemini IV had a failed re-entry-control pitch thruster (mission-report analysis identifies the failed TCA/connector condition). During relevant pitch commands, the asymmetric remaining thrust produced substantial unwanted roll response.

**Regression use:** reproduce the failed-jet case and verify the sign/order of magnitude of the coupled roll acceleration instead of merely asserting that pitch authority decreases.

### THR-SC4-04 — re-entry yaw-to-roll coupling at actual CG offset

The mission report's re-entry analysis ties asymmetric/coupled RCS response to the actual Gemini IV CG offset. With the source-backed **1.56 in vertical CG offset**, yaw-jet operation introduced measurable roll acceleration.

**Regression use:** once the mission-report CG origin is mapped into simulator coordinates, the RCS model should reproduce the correct sign and plausible magnitude of yaw-to-roll coupling. This is a powerful end-to-end check of coordinate signs, CG offset and jet moment arms.

### THR-SC4-05 — individual OAMS plume/impulse check

The mission report describes short individual OAMS firings used for operational checks (for example a roughly one-second-class firing) with observed changes in pitch/roll/yaw rates that were compared with theoretical values.

**Regression use:** select at least one clean individual-TCA event whose initial state is sufficiently documented and turn it into a vector-rate-change fixture. This tests real off-axis effects without relying on a large multi-jet manoeuvre.

## 5. Geometry-source acquisition targets

To graduate exact positions/directions from `[estimated]`, acquire in this order:

1. SEDR 300 Volume I SC-4/GT-4 OAMS and RCS installation figures;
2. McDonnell propulsion/RCS installation drawings with station/angle dimensions, if available in NARA indexes;
3. SC-4 field-change notices affecting TCAs, plumbing or installation;
4. mission-report figures 3-12 / 3-13 as configuration cross-checks;
5. flight anomaly/performance data above as independent validation.

A small diagram showing where a nozzle appears is not sufficient for confidence-A moment arms unless the scale/station convention is anchored.

## 6. Data-contract changes recommended before sourcing coordinates

Future `thrusters.csv` should preserve both historical and simulation identity. Recommended fields:

```text
id,tca,spacecraft,system,ring,command_group,
position_body_m,direction_body_unit,
thrust_lbf,minimum_impulse_lbf_s,isp_s,
source,source_locator,confidence,status
```

For RCS, the same TCA number exists in each independent ring, so `ring` must be explicit.

Do not bury source uncertainty in comments. Position/direction/thrust can have different confidence states if necessary.

## 7. Validation ladder

### Software-valid

- all direction vectors normalized;
- intended attitude pairs create the expected dominant torque sign;
- intended translation combinations create the expected dominant force sign;
- ring selection is independent;
- propellant mass flow matches thrust/Isp;
- impulse-mode firing produces the requested minimum impulse.

### Source-valid

- every TCA has historical number/ring/effectivity;
- thrust family is correct (25 / 85 / 100 lbf);
- installation position and direction have exact source locators;
- SC-4-specific differences are represented.

### Flight-validated

At minimum:

- one intact RCS angular-acceleration case;
- one asymmetric/failed RCS case;
- TCA 9/10 OAMS imbalance case;
- one individual OAMS firing/rate-change case;
- commanded-rate behavior with the resulting sourced torque authority.

Status (calibration pass): the five cases live in
`assets/data/spacecraft/thruster_flight_cases.json` and run from
`tests/unit/test_thruster_flight_cases.gd`; `Dynamics.failed_thrusters`
provides the fault injection and survives checkpoints.

| Case | Status | What is asserted now |
|---|---|---|
| THR-SC4-01 | sourced (calibration regression) | TCA 10 +340 / pitch pair −334 / net ~6 ft·lbf within 15 ft·lbf at the launch CG with TCA 9 failed. The attitude-jet station and TCA 9/10 arm were *derived from* this case, so the test guards the calibration; it is not independent evidence for the geometry. Independent validation needs an installation drawing or a different flight firing case. |
| THR-SC4-02 | sourced, RCS geometry sourced, inertia fitted | Table 5.1-VIII transcribed (PR #15); checkout at GET 96:35:40 with the adapter attached, so it constrains the launch/orbit inertias. The RCS geometry is now NESC-IB-22-05 App. B Tables B.1–B.3 (PR after #22), and the orbit inertias are *refitted* with it (`mass_properties.json` `inertia_provenance`): I_yy = I_zz = 6560 kg·m² least-squares over the three full-pair rows, I_xx = 2480 kg·m² from the single-jet B 5,6 roll about the launch CG read 1.29 in starboard. Before the refit (old fit 6860 / 3050 with the estimated geometry) the sourced geometry already put every row within the 0.5 deg/s² tolerance: B 5,6 1.70 / −0.79 / −0.20, A 5,6 3.65 / −0.14 / 0.00, B 1,2 −3.40 / 0.14 / 0.00, A 1,2 −3.65 / 0.14 / 0.00, A+B 5.35 / −0.92 / −0.20. After the refit the fit rows sit at 3.80 / −3.55 / −3.80 (pitch) with roll +0.17 / −0.17 / −0.17 vs +0.13 / −0.16 / −0.18, and the held-out A+B check row is 5.57 / −0.63 / −0.20 vs report 5.30 / −0.65 / −0.45. The full-pair roll residuals had first come out with the opposite sign on every row; that was the MR weight-and-balance lateral X being read starboard-positive, resolved by MR §5.1.4 (TCAs 4+8 = negative roll) fixing the report's roll sign as right-positive, which puts the launch CG 1.29 in starboard (GEMINI_COORDINATE_MAPPING.md). Still recorded, not tuned away: the report gives ring B slightly more pitch authority than ring A while NESC places ring A 5.6 in further from the CG, and the A+B yaw (−0.45 vs −0.20). |
| THR-SC4-03 | sourced (B-ring TCA 5) | Gemini IV's failed re-entry pitch thruster is B-ring TCA 5 (MR §5.1.4), so the B 5,6 row is jet 6 alone: model +1.77 / −0.80 vs report +2.1 / −0.8 deg/s² with the NESC geometry and the starboard launch CG (TCA 6 at +14.9 in, +12.31 in; its 2.865 lbf cant component reduces the roll the 14.9 in arm alone would give). Roll is the I_xx calibration row (not independent); pitch and the half-authority ratio are checks against the I_yy fit. |
| THR-SC4-04 | structural | yaw pairs couple into roll by exactly `cg_z · ΣF_y` at the 1.58 in offset (2.9 % of yaw with the NESC arms; the canted components cancel pairwise); zero without the offset |
| THR-SC4-05 | transcription_pending | a 1 s single-TCA firing changes the rate vector as torque/inertia predicts within 5 %; the observed report values are `null` |

Remaining transcription debt: the individual OAMS firing observations for
THR-SC4-05. Note that a fitted inertia is not a measured one: the fit was
redone when the sourced RCS geometry arrived and must be redone again if the
CG at the checkout condition or the jet thrust is sourced more precisely.
NESC Tables B.4–B.5 give OAMS positions that disagree with the THR-SC4-01
derived arms (about 456 vs 340 ft·lbf for TCA 10); the OAMS geometry stays
`[derived]`/`[estimated]` until a dimensioned installation source decides it.

## 8. Immediate implementation warnings

The following assumptions should remain visibly provisional in current M4 work:

1. **all OAMS manoeuvre jets = 100 lbf** — source-inconsistent for Gemini;
2. ~~perfectly symmetric RCS moment arms~~ — resolved: the RCS rows carry the NESC App. B positions and canted force vectors, which reproduce the lone-jet roll and the yaw-to-roll coupling;
3. **semantic jet names without TCA identity** — makes comparison with mission reports unnecessarily difficult;
4. **duration-only minimum impulse** — should be checked against source impulse in lbf·s; the delivered pulse is still a whole 20 ms step plus tail-off, and on the light re-entry module with both RCS rings selected that single-pulse quantum (about 0.3 deg/s in yaw and pitch) exceeds the 0.2 deg/s PLATFORM/RATE CMD deadband, so a platform hold on the RCS rings can fall into a bistable pulse chatter that empties both rings in about 250 s (found 2026-09-09 when the lateral-CG correction changed the retrofire transient; the flown zero-lift procedure now coasts in RE-ENT RATE CMD, and sub-step valve timing is the model fix);
5. **thruster coordinates relative to a nominal CG** — installation geometry should be fixed in spacecraft structure coordinates; CG moves separately as mass changes.

The fifth item matters architecturally: a thruster is bolted to the spacecraft. Its structural position should not move because the CG moves. Torque is always computed from `r_thruster_structural - r_cg_current`.