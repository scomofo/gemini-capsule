# Roadmap and Milestones

Durations assume one developer plus one artist working part-time; scale accordingly. Each milestone is split into small, reviewable slices with a concrete exit gate. The project should not start a later slice merely because the preceding code exists: the validation gate must pass first.

## Roadmap rules

- **Retire risk early.** Geometry/reach, interaction, numerical stability, and performance get dedicated gates before large content expansion.
- **Keep truth separate from presentation.** Orbital/system state must remain independent from rendering, visual scale, and XR transforms.
- **No silent placeholders.** Estimated geometry or physics values remain visibly tagged until their datum/reference rows are sourced.
- **Desktop parity first.** Every control/system path must be testable without a headset; XR adds another interaction surface, not a separate gameplay path.
- **Automate every repeatable acceptance check.** Manual gates are reserved for ergonomics, historical visual alignment, comfort, audio, and hardware-specific XR behaviour.
- **Prefer vertical slices over subsystem breadth.** One complete control/system/instrument path is more valuable than many disconnected stubs.

## Gate ledger (2026-09-10)

The milestones below are sequential on paper and were not built that
way. M2 and M4 are complete to their own accept criteria. M1, M3 and M5
are blocked at their exit gates on two inputs software cannot supply, and
later work was built on top of them regardless. That debt is recorded
here rather than hidden in status lines.

| Gate | State | Blocked on | Debt carried since |
|---|---|---|---|
| M0 | passed | | |
| M1 | **deferred, debt carried** | headset sitting (#49), SC-4 cabin drawings for M1C | M2 start (PR #2) |
| M2 | passed on software tests | | |
| M3 | **deferred, debt carried** | SC-4 panel drawings for M3C (< 1 cm overlay) | M4 start |
| M4 | passed on software tests; "historically coherent" still qualified (see M4 status) | | |
| M5 / v1.0 | **open** | headset sitting, produced assets (#62 pipeline), target-hardware profile | |

The week estimates on each milestone were written for one developer plus
one artist. The software was produced far faster than that by parallel
sessions; what did not compress is the remaining human-only work, so the
true schedule to v1.0 is now three items of effort, not milestones:

1. **One headset sitting** on the HTC Vive XR Elite per `HEADSET_RUN.md`
   (closes the M1 and M3A hardware debt, opens M5's comfort and pacing rows).
2. **One drawing transcription pass** from 52-00005 / 52-00103 / Report 8635
   into `reference/datum_sheet.md` through the SC-4 intake template
   (closes M1C and M3C; graduates the 30 untraced control rows).
   Partially discharged 2026-09-10: 52-00103 Rev B and the six 52-00005 zone
   photographs were ingested and transcribed (`reference/incoming/sc4/`,
   `datum_sheet.md` "52-00103 Rev B transcription"); they carry only
   envelope/station data, so the gross structural envelope graduated and the
   crew-station rows did not — Report 8635 and the SEDR 300 panel figures
   remain required for M1C's design eye and for M3C/untraced controls.
   Primary installation documents are not obtainable (owner decision
   2026-09-24); the working basis is the dimensions register
   `reference/incoming/sc4/cabin/REQUIRED_DIMENSIONS_REGISTER_v2.md`, tracked
   by `docs/SC4_SOURCE_CHECKLIST.md`. The window extent is applied from NASA
   TN D-3669. The seat stays as modelled: the register's D2/D3 finding is
   that the whole seat needs re-pitching so the backrest sits 34° from the
   thrust axis (TN D-4031 Fig. 32), an owner modelling decision, since applied. The seat
   installation anchor (Purdue 52-87155) is not obtainable, so it stays `[owner]`.
3. **Asset production** through the M5A pipeline: documented materials,
   Blender/native assemblies, working sound recipes and CAPCOM ingestion.
   Updated 2026-09-22: seven material, four geometry and two soft-goods targets
   are runtime-ready. Estimated seat and sound data are delivered under the
   owner's authorization; all 26 CAPCOM cues are runtime-ready (Files 17, 23 and 28 from NASA/JSC reels, the rest exact Carnarvon copies under the 2026-09-23 owner rights decision). See the M5A
   status for remaining fidelity and acceptance work.
   Opened 2026-09-10: source packages materialized for NASA-IMG (Gemini IV
   photo set) and SEDR-DWG (the two ingested drawings); PBR rows advance
   only as far as their full source sets and measurement captures allow.

Nothing in v1.5 or v2.0 should start before items 1 and 2 have a recorded
result. Software slices may continue only where they reduce the cost of
those three items (tooling, harnesses, recorders).

## M0 — Project skeleton (2 weeks) — COMPLETE

- Godot project with OpenXR plus desktop fallback.
- `Bus`, `SimClock`, `Units`, and frames library with unit tests.
- CI running GUT headless.
- Reference library structure and datum sheet started.

**Accept**: tests pass in CI; OpenXR can start when available and desktop fallback runs without it.

---

## M1 — Cabin, reach, and first functional circuit (4 weeks) — GATE DEFERRED, DEBT CARRIED

### M1A — Cabin datum and reach harness

**Status (PR #2)**: done. `CabinDatum` holds every dimension; the reach check is an automated test (`test_cabin_blockout.gd`: every command-pilot panel within the shoulder reach radius, every panel facing the crew, all corners inside the vessel) rather than a visual envelope. All values still `[estimated]`.

- Parameterized primitive cabin, seats, windows, and primary panel planes.
- Explicit command-pilot seat anchor and design-eye datum.
- Player rig anchored to the cabin datum, never vice versa.
- Provisional reach-volume visualization.
- Desktop and VR inspection checklist.

**Accept**:
- structural tests pass;
- command-pilot design eye is explicit and repeatable;
- all primary panel planes can be inspected from the seat;
- all still-estimated dimensions remain clearly identified as provisional.

### M1B — First switch → bus → lamp vertical slice

**Status (PR #2)**: done except hardware verification. Toggle → `Bus` → `electrical.gd` → lamp with desktop click and wheel, plus a constrained-switch adapter (`ControlBase`/`Interactor`) driven by a fingertip `Area3D` on each OpenXR controller; state changes only on crossing the lever, never on hover. Implemented directly on OpenXR without `godot-xr-tools` (30 MB of assets deferred until grab interaction is needed). Untested on a headset.

- Reusable two-position toggle control.
- Desktop centre-ray interaction.
- Toggle publishes only through `Bus`.
- Minimal electrical derivation creates a powered/unpowered lamp state.
- Lamp subscribes through the bus and reflects state visually.
- Unit/integration tests cover the full control chain.
- Add OpenXR hand/controller actuation using `godot-xr-tools` plus the constrained switch adapter described in `VR_INTERACTION.md`.

**Accept**:
- desktop click toggles the switch and lamp end-to-end;
- the same control object can be actuated in XR without direct system references;
- no state change occurs merely from hover/intersection;
- automated control-chain tests pass.

### M1C — Historical cabin calibration

**Status**: started; gross structural envelope graduated 2026-09-10, crew-station
rows still source-blocked. Done: the SEDR 300
Vol. I seat installation cant (12° outboard, 8° forward, §III p. 3-3) is
applied to both seat nodes through `CabinDatum.seat_installation_basis()`
and is the first crew-station row tagged `[drawing]`; the traceability
gate is automated (`tests/unit/test_cabin_datum_traceability.gd` fails when
a `CabinDatum` field has no tagged row in `datum_sheet.md`); the screenshot
tool adds three reference-photo viewpoints (S65-29642, S65-29650,
S65-30548) for qualitative side-by-side QA. Done (2026-09-10): 52-00103
Rev B and the six 52-00005 zone photographs were ingested and transcribed
through the intake contract (`reference/incoming/sc4/`); the gross
structural envelope and longitudinal station datum are now recorded from
the drawing with two GSFC-NEWS length conflicts logged unresolved, and the
archive-index 1.7 in heat-shield/adapter step is verified on the drawing
itself (`datum_sheet.md`, "52-00103 Rev B transcription"). Blocked: the
crew-station rows (design eye, seat reference, hatch/window, panel
planes) stay `[estimated]` — both drawings were inspected and carry no
legible crew-station dimensions, so those rows await Report 8635 or the
SEDR 300 crew-station/panel figures (`GEOMETRY_SOURCE_MANIFEST.md` §10).
Done (2026-09-10): the S65 originals (S65-29642/29650/30548 plus optional
S65-30549/27493; S65-05971 not found in the library) are ingested into
`reference/NASA-IMG/` via `tools/ingest_reference.py`. Done (2026-09-24):
the seat-view comparison (`docs/SEAT_VIEW_OVERLAY.md`) with hand-fitted
poses and side-by-side sheets from `tools/seat_view_overlay.py`. It is
qualitative only, because no S65 photograph shows unoccluded rigid structure.
It raised one lead (the right-hatch window's installation position) and one
orientation question (S65-29642 handedness). No datum rows changed.

- Replace TBD crew-station datum rows with sourced dimensions.
- Correct seat-back angle, panel distance/tilt/toe-in, window opening, and cabin width.
- Add seat-view camera presets matching known reference-photo viewpoints.
- Add simple overlay/screenshot capture workflow for geometry QA.

**Accept**:
- every M1 geometry value used by the scene is traceable to `datum_sheet.md`;
- a seated VR user can reach every real command-pilot panel plane without impossible body motion;
- window and major panel edges align with seat-view reference imagery within the confidence of the source.

**M1 exit gate**: geometry/reach harness, XR/desktop interaction, and one real control circuit all pass before orbital work becomes the primary implementation focus.

**Gate status (2026-09-10)**: not passed. The reach harness and the control circuit pass on the desktop; XR interaction has never been exercised on hardware and the cabin datum is estimated except for the seat cant. Orbital work proceeded anyway under the desktop-parity rule. The debt is discharged by the headset sitting (#49) and the drawing transcription pass (gate ledger items 1 and 2).

---

## M2 — Orbital and attitude dynamics (4–6 weeks)

### M2A — Two-body propagator and truth-state API

**Status (PR #2)**: software-validated. `Vec3d`/`Orbit` in float64, RK4, `Mission` loader for Gemini IV insertion. PHYSICS test 1: < 1 mm after one orbit at 1 s steps.

- Float64 orbital state independent of Godot scene coordinates.
- RK4 fixed-step propagation.
- ECI/ECEF/LVLH conversion exercised through existing frame utilities.
- Mission-state loader for Gemini 4 insertion state.

**Accept**: PHYSICS test 1 passes: two-body one-orbit position error < 10 m versus analytic Kepler propagation.

### M2B — J2, mission time, and Earth-fixed geometry

**Status (PR #2)**: software-validated except PHYSICS test 7 (time-acceleration invariance), not implemented. J2, GMST, geodetic ground track. PHYSICS test 2: 0.6% of analytic over 3 days.

- J2 perturbation.
- Earth rotation/GMST from mission UTC.
- Ground-track conversion.
- Time acceleration remains deterministic and bounded by integration policy.

**Accept**: PHYSICS test 2 passes: three-day nodal regression is within 2% of the analytic Gemini-4 target; accelerated and real-time propagation agree within the documented numerical tolerance.

### M2C — Floating-origin world presenter

**Status (PR #2)**: done except reference-imagery alignment. `World` places Earth, Sun, Moon and stars around the fixed cabin at 1 unit = 1 km; dynamics never reads render coordinates (`test_world_presenter.gd`). Earth material and star field are procedural placeholders; a window-view preset exists in `tools/screenshot.tscn`.

- Earth presenter consumes truth state without mutating it.
- Floating-origin or scaled-far-world rendering kept outside dynamics.
- Stars, Sun, Moon, and lighting geometry added.
- Window-view validation camera added.

**Accept**:
- no orbital calculation consumes scaled/render-space coordinates;
- long coast produces no visible jitter in the cabin;
- Earth limb/terminator from the Gemini 4 seat view is plausibly aligned with reference imagery at a documented mission time.

### M2D — Attitude dynamics, ACE vertical slice, and FDAI

**Status (PR #2, refined in PR #4)**: software-validated at ACE level L1. Quaternion attitude, thruster table (RCS geometry `[sourced]` from NESC App. B since the calibration pass, OAMS `[derived]`/`[estimated]`), DIRECT / PULSE / RATE CMD, FDAI bound to `guid.att.lvlh`. PHYSICS test 5: 1°/s command settles at 0.98°/s with hysteresis. Historical fidelity (L2/L3) gated on sourced thruster and mass data.

- Quaternion attitude truth state and body rates.
- First sourced thruster table subset sufficient for one-axis testing.
- Direct and Rate Command control modes.
- FDAI consumes attitude state through bus/presenter bindings.

**Accept**: PHYSICS test 5 passes: commanded 1°/s pitch reaches and holds the target within documented deadband using the expected thruster count.

**M2 exit gate**: PHYSICS tests 1, 2, and 5 pass; orbit/attitude truth is demonstrably independent from rendering; FDAI follows the same truth state used by the propagator.

---

## M3 — Full cockpit geometry and control library (8–10 weeks) — GATE DEFERRED, DEBT CARRIED

### M3A — Control prefab library

**Status**: implemented (desktop and automated); XR hardware acceptance per VR_ACCEPTANCE.md not recorded. Toggle (2/3 position, guarded, lever-lock, momentary), rotary selector, momentary/latching pushbutton with integral lamp and optional hinged cover, push-pull circuit breaker (still in the library and tested, but no installed cockpit control uses it since the switch/breaker conversion: every drawn breaker is a `switch_breaker` lever), lamp with press-to-test, round gauge (one or two needles, named unit conversion, linear or Curve calibration, unpowered parking), numeric display (format, units, blank when unpowered), flag indicator. Each has desktop actuation, a fingertip direction rule, a bus binding and tests (`tests/unit/test_control_library.gd`). XR actuation untested on hardware.

Implement and test the reusable families before populating panels:
- toggle, guarded toggle, lever-lock and momentary switch;
- rotary selector;
- pushbutton;
- circuit breaker;
- indicator/lamp;
- analogue gauge/needle binding;
- numeric/flag display binding.

**Accept**: each control family has desktop interaction, XR interaction where applicable, bus binding, deterministic state, and automated tests.

### M3B — Data-driven panel generation

**Status**: implemented; every row is `status=placeholder` (COCKPIT_DATA_CONTRACT.md §7) because placement is confidence D. `assets/data/cockpit/controls.csv` is the only source of control placement (mm offsets in the panel plane, prefab type, params, bus channel, `spec_id` traced to COCKPIT_SPEC.md, source, confidence); `assets/data/cockpit/channels.csv` is the bus registry. `CockpitLayout` validates (duplicate ids, unknown panel/type, unregistered channel, off-panel coordinates, unknown params, bad confidence, spec id not in the spec) and generates nodes with `Label3D` lettering. Tests prove round-trip row → node → bus, that the fixture of malformed rows fails with one error each, and that every channel written at runtime is registered. All placements are still confidence D. Inventory reconciliation (after PR #6's `SC4_PANEL_EVIDENCE.md`): every row carries a `role` (historical / proxy / untraced / dev) validated by `CockpitLayout` and reported by `coverage()`; proxies (rate gauge, cabin-light toggle, meter selector, ΔV readout) and development helpers no longer count toward spec completeness, the altitude and OAMS-quantity instruments now match their spec rows (feet gauge, 0–100 %), and the ATT CONTROL selector carries the seven flown detents with HORIZ SCAN explicitly unimplemented. Inventory additions: the ELAPSED TIME clock (L_GET, `time.get_s` published by SimClock each step), the EVENT TIMER with its UP/DOWN, START/STOP/RESET and minute/ten-second thumbwheels (L_EVT_TIMER, driving the existing event-timer system), and the COMPUTER MODE selector with START COMP (C_COMP_MODE / C_START_COMP: the guidance system publishes the detent label and the start latch; ASC now includes a functional orbit-adjust subprogram with two explicit IVI readout proxies, while all complete computer modes remain unimplemented (COMPUTER_PROGRAMS.md)). Inventory completeness is 25 of 49 spec rows.

- Introduce authoritative `controls.csv` generated from/traceable to `COCKPIT_SPEC.md`.
- Generate control placement and lettering from data rather than hand placement.
- Add schema validation for duplicate IDs, invalid bus channels, impossible coordinates, and unknown control types.

**Accept**: every generated control can round-trip from source row → scene node → bus binding; malformed rows fail validation in CI.

### M3C — Historical panel geometry QA

**Status**: not started for geometry; the inventory prerequisite from `SC4_PANEL_EVIDENCE.md` is met (roles, completeness report, proxy and helper rows excluded, selector detents). Blocked on SEDR panel figures / SC-4-effective dimensioned interior sources for coordinates; 52-00005 and 52-00103 were ingested and inspected 2026-09-10 and carry no panel coordinates (52-00005 ruled out as panel-coordinate authority; 52-00103 is an external arrangement).

- Replace blockout planes with sourced panel geometry.
- Add orthographic overlay tooling against dimensioned drawings.
- Track confidence A/B/C per panel and measurement.

**Accept**: confidence-A panel overlay error is < 1 cm; no hand-tuned control placement exists where a sourced coordinate is available.

### M3D — Electrical system and breaker network

**Status**: electrical behavior implemented in the priority 4 PR stack; historical calibration remains open. The S/C-4 model has four 45 Ah main, three 15 Ah squib and six 400 Ah adapter batteries, four buses, two BUS-TIE paths, source-aware crew switching, adapter separation, AGE/UMB support, shared MAIN TEST loading, selected instrument feeds and opt-in synthetic breaker trips. The network accounts for demand versus delivered current and shares each squib battery's terminal resistance across its outputs. Depleted batteries retain selected feed paths without supplying current; invalid saved charge is rejected. Electrical, checkpoint and data-driven mission procedures exercise these behaviors. Internal resistances, load currents, test-load resistance and protection thresholds remain explicit estimates. See [priority 4 acceptance status](PRIORITY4_ELECTRICAL_STATUS.md) for implemented behavior, source-backed planning data and the exact historical calibration blockers. This status describes branch implementation, not a claim that the PR stack is merged.

- Replace the M1 demo electrical model with Gemini bus topology.
- Implement breakers, bus feeds, selected loads, undervoltage/off states, and instrument dependencies.
- Write checklist-derived procedure tests for power-up/power-down.

**Accept**: every applicable `COCKPIT_SPEC.md` row exists as a bound node; representative electrical procedures pass without scene-to-scene hard references.

**M3 exit gate**: cockpit is structurally complete, data-driven, and electrically functional enough that subsequent spacecraft systems can bind into stable controls instead of temporary UI.

**Gate status (2026-09-10)**: the binding half of the gate is met (M3A, M3B, M3D: 85 data-driven rows, 32 historical, 4 proxy, 30 untraced, 5 dev) and M4 bound into it without churn. The geometry half (M3C, < 1 cm overlay) is unstarted for want of SC-4 panel drawings; the QA tooling from #60 is ready for the day they are transcribed. Debt discharged by gate ledger item 2.

---

## M4 — Spacecraft systems and full Gemini 4 mission (8–12 weeks) — COMPLETE ON SOFTWARE TESTS

### M4A — OAMS/RCS propulsion and ACE modes

**Status**: implemented, software-validated at ACE level L1; RCS geometry `[sourced]`, masses/CG `[sourced]`, orbit inertias `[derived]`, OAMS geometry `[derived]`/`[estimated]`, ramp-up `[estimated]` (see the calibration paragraph). Thruster table complete for OAMS (8 attitude + 8 manoeuvre) and RCS rings A/B (8 each); first-order ramp-up (12 ms `[estimated]`) and tail-off (12 ms `[derived]` from the sourced 0.25 lbf·s minimum impulse) with sub-step valve timing, so pulse mode delivers the sourced bit; propellant bookkeeping per tank with regulated pressure; `MassProperties` from `assets/data/spacecraft/mass_properties.json` gives mass, CG and inertia per configuration (orbit / retro / reentry, selected by `seq.config`) plus propellant point masses, and configuration removes the OAMS. ACE modes DIRECT, PULSE, RATE CMD (now with hysteresis: 0.98°/s for 1°/s), RE-ENT RATE CMD (RCS only, wider deadband), RE-ENT (automatic bank to `guid.bank_cmd_deg`, pitch/yaw damped) and PLATFORM (attitude hold to `guid.platform.target`); HORIZ SCAN is a detent with no control law; RCS ring A/B selection. Regression per mode in `tests/unit/test_propulsion.gd`, including propellant use within 1% of ṁ·t and direct-mode acceleration within 2% of τ/I.

Calibration pass (after PR #6): the thruster table now carries the historical TCA identity, ring, thrust family (OAMS 8 × 25 + 6 × 100 + 2 × 85 lbf canted; RCS 2 × 8 × 25 lbf), minimum impulse in lbf·s and roll as the differential yaw jets (3+7 / 4+8), in structural coordinates about the Gemini body origin (`GeminiFrame`); the OAMS attitude-jet station and TCA 9/10 arm are `[derived]` from the Gemini IV TCA 9/10 torque case (THR-SC4-01, now a test), the other OAMS coordinates are still `[estimated]`, and the RCS ring A/B geometry is `[sourced]` from NESC-IB-22-05 App. B Tables B.1–B.3 (after PR #22), with the orbit inertias refitted to Table 5.1-VIII on that geometry and the A+B row held out as the check; the report's weight-and-balance lateral X is read port-positive (MR §5.1.4 roll sign), which put the launch CG starboard and closed the roll-sign residual. The RCS pulse chatter found on the way (a whole-step two-ring pulse plus tail-off exceeded the 0.2°/s PLATFORM deadband on the light re-entry module) is closed by sub-step valve timing: the ACE publishes the valve-open fraction of each step, the rate loops switch off inside the step, and the tail-off constant is derived from the sourced 0.25 lbf·s minimum impulse (THRUSTER_VALIDATION.md §8). The five Gemini IV flight cases THR-SC4-01..05 are a fixture (`thruster_flight_cases.json`) and harness with fault injection (`Dynamics.failed_thrusters`): 01 is asserted from the report; 02 compares every Table 5.1-VIII row on all three axes with the orbit inertias fitted to it (A+B row as the independent check); 03 is the sourced B-ring TCA 5 failure; 04 is structural; 05 awaits the individual firing observations. Mass properties come from the Gemini IV Mission Report §3.3 weight-and-balance rows (launch, retrograde, re-entry) through the legacy-axis conversion; the launch/orbit inertias are `[derived]` from the Table 5.1-VIII fit (I_yy = I_zz 6560, I_xx 2480 kg·m²), the retro and re-entry inertias and the propellant loads at each reference condition are `[estimated]` (the RETRO load, 113 kg, is the sourced motor impulse over the estimated Isp).

- Complete sourced thruster table.
- Propellant bookkeeping, minimum impulse behaviour, ramp/tail-off.
- Direct, Pulse, Rate Command, and re-entry rate modes.
- Mass/CG updates tied to configuration and propellant state.

**Accept**: attitude-control regression suite covers each ACE mode; propellant use and achieved body rates remain within documented tolerances.

### M4B — Mission sequencing and scripted launch

**Status**: implemented; software-validated for PHYSICS rows 6, 7 and 8; procedures pass at `structural` (launch) and `functional` (power-up, rate command). `MissionSequencer` runs the phase table in `mission.json` as transactions with latched one-shot events; `ascent.json` is a time-tagged Titan II GLV profile (`[estimated]` shape, final row `[derived]` to the documented insertion orbit) that drives `Dynamics` until SECO, when the propagator takes over continuously. `EventTimer` system. Every truth owner has `snapshot()/restore()`; `SimRuntime` writes and reads JSON checkpoints with two-phase restore, and a scenario test proves deterministic replay and that one-shot events never duplicate across a restore. `ProcedureRunner` executes JSON procedures (MISSION_PROCEDURE_TESTING.md schema: `set_control`, `press_control`, `pull_breaker`, `push_breaker`, `set_hand_controller`, `advance_time`, `wait_until`, `inject_mission_event`, `load_checkpoint`) through the real data-driven controls; seven Gemini IV procedures ship and run in CI at fidelity `structural` (their source locators are still TODO, so they do not claim documented causality) or `synthetic`. The retrofire GET (97:40:00.7), the motor order and times (1, 3, 2, 4 at +0 / 5.5 / 10.7 / 16.5 s) and the retro-section jettison (+46.3 s) are `[sourced]` from MR Table 5.1-X; the entry-interface altitude (400,000 ft) is programme convention; the ascent event times remain `[estimated]`.

- Mission state machine.
- Scripted Titan II ascent from time-tagged reference data.
- Event timer and mission phase transitions.
- Mission checkpoints/snapshots for rapid testing.

**Accept**: launch-to-insertion runs deterministically and hands off to the orbital propagator at the documented insertion state.

### M4C — Retrofire and entry interface

**Status**: implemented; PHYSICS row 3 software-validated (motor thrust `[sourced]` TE-385 2,580 lbf and burn `[derived]` 5.55 s after PR #24; ripple interval sourced from MR Table 5.1-X; Isp, retro attitude and tank load `[estimated]`, so the historical gate stays open). `assets/data/spacecraft/retro.json` + `retro.gd`: four motors fired by sequencer events in the Gemini IV order 1, 3, 2, 4 at 0 / 5.5 / 10.7 / 16.5 s (MR Table 5.1-X), force applied along body +X through `Dynamics`, the solid propellant burned from the RETRO tank, delta-v integrated (106 m/s, within 3 % of the NASM total-impulse cross-check; the earlier ~97 m/s figure had no locator). Phase transactions: `retro_prep` entry jettisons the equipment section (config `retro`), `retrofire` ripple-fires and jettisons the retro section at +46.3 s (config `reentry`, OAMS and retro gone), `coast_to_entry` → `reentry` at 400,000 ft with the `entry_interface` event. Manual RETRO FIRE or automatic at `retrofire_get_s` when armed in AUTO. ACE gains PLATFORM mode (attitude hold to `guid.platform.target`); `guidance.gd` provides the orbit-rate and retro-attitude targets and the RETRO ATT indication. Scenario tests: platform hold, retro alignment in ~40 s, sequence and jettisons, entry-interface time within 30 s of the analytic two-body prediction (530 s vs 544 s with the sourced motors), auto retrofire at TR, checkpoint mid-burn. Procedures `G4-RETRO-PREP-001` and `G4-RETRO-FIRE-001` (structural). Equipment-section separation is the crew's SEP ADAPT action, not a side effect of RETRO ARM; the real Gemini IV sequencing and its automatic backups remain unsourced.

- Retro sequencing and retro ΔV.
- Adapter/retro-section configuration changes.
- Entry-interface detection and atmospheric handoff.

**Accept**: PHYSICS test 3 passes: documented retro ΔV produces entry interface within ±30 s of the mission-report timeline.

### M4D — Re-entry, guidance, parachutes, splashdown

**Status**: source-backed crew sequencing with estimated aerodynamics. `Atmosphere`,
`Aero` and the RCS support the lifting-capability and flown rolling-entry
scenarios. Recovery now separates normal/emergency pilot initiation, MDF timing,
R&R separation, and reefed/disreefing/open drogue/main states. The cutter delays
are 16 s for the drogue, 6 s for the pilot, and 10 s for the main (SEDR 300 XII).
Drag areas, inflation ramps and canopy loads remain uncalibrated; pilot force
and R&R recoil/mass effects are omitted. HI ALT DROGUE, PARA/EMERG, LDG ATT and
post-splashdown PARA JETT remain crew actions; the 40K/10.6K lamps are cues only.
Both entry procedures wait for full main opening before LDG ATT. Mission data
version 8 preserves the new chronology and rejects older saves. See
[priority 6 scope and evidence](PRIORITY6_FLIGHT_SYSTEMS.md). ASC now has a
[functional orbit-adjust subprogram](COMPUTER_PROGRAMS.md), with sampled velocity
readouts and replay tests. The [offline OBC instruction runner](OBC_EXECUTION.md)
adds memory-image loading, instruction execution and exact integer replay, while
reporting that SC4's complete 6444909 C program is unavailable in the reviewed
sources. CTCH-UP/RNDZ were not flown on SC4. Full flown computer programs, validated Titan abort
trajectories and physical separation dynamics remain follow-on work. These
slices do not close historical or headset acceptance.

- Rotating atmosphere, drag/lift, bank steering.
- Re-entry RCS modes.
- Drogue, pilot, main, two-point suspension, splashdown state.
- Heating/plasma and comm-blackout presentation driven from physical proxies.

**Accept**: PHYSICS test 4 passes: lift-up versus lift-down footprint span is consistent with Gemini's documented control authority; parachute sequence reaches splashdown without state discontinuities.

### M4E — Gemini 4 procedure coverage

**Status**: implemented at `structural` fidelity. `tests/scenarios/test_full_mission.gd` flies Gemini IV from the pad to splashdown through the JSON procedures and the real controls (GET 36:50 with immediate retrofire on the sourced motors), writes versioned checkpoint fixtures at orbit coast, retro prep and entry interface (`assets/data/missions/gemini_4/checkpoints/`, provenance `simulation_checkpoint`), and proves a fresh runtime resumed from the entry-interface checkpoint reaches the same splashdown point and time. `ground_network.gd` computes ground-station coverage geometrically (station list `[described]`, 5° mask `[estimated]`) and delivers a GET/event-keyed CAPCOM script once per line, only in coverage, outside blackout and with the UHF on; the script lines are `synthetic` placeholders for the transcript (TRANS). Historical timing coverage is zero until sources carry locators; the real Gemini IV retrofire GET (97:40:00.7, MR Table 5.1-X) is only used by the AUTO retro path. `HistoricalComms` (`src/systems/comms.gd`, PR #8) is now a `SimRuntime` system alongside the ground network: it derives the current archived Carnarvon pass and any transcript-aligned exchange from GET (26 passes, 9 line-aligned exchanges, `audio_cues.csv` / `audio_lines.csv`), gates audibility on the powered UHF, publishes `comms.pass.*`, `comms.cue.*` and `comms.line.*`, carries no checkpoint state (derived, re-armed on restore), and is shown on the desktop HUD; the audio director plays a squelch on each window edge until archive audio is ingested.

- Encode mission/checklist procedures as automated scenario tests where practical.
- CAPCOM/script timing hooks exist even if final audio is not yet polished.
- Full mission can resume from checkpoints and run under time acceleration.

**Accept**: a complete Gemini 4 mission can be flown from pad to splashdown; all automated mission procedure tests pass.

**M4 exit gate**: one historically coherent mission is fully playable end-to-end before polish or variant missions become the priority.

**M4 status**: the machinery is complete and software-validated end to end (PHYSICS rows 1–8); "historically coherent" is not yet claimed: ascent, aero, chute, OAMS installation coordinates, the retro and re-entry inertias and most procedure timings are estimates or placeholders awaiting the reference library. Source-backed since the calibration pass: masses/CG (mission report, lateral X read port-positive), the electrical inventory (SEDR 300), the RCS geometry (NESC App. B), the retro motor performance (TE-385), the retrofire timeline (MR Table 5.1-X), the orbit inertias (fitted to MR Table 5.1-VIII with one row held out) and the minimum-impulse valve timing. The Gemini IV flown re-entry (manual, zero-lift rolling entry in RE-ENT RATE CMD, `procedures/entry_zero_lift_manual.json`, `mission.json` `reentry_flown`) is a scenario distinct from the nominal lifting capability (`entry_chutes.json`), landing between the lift-up and lift-down extremes; its −6.5°/s roll rate is `[sourced]` (MR) and the −0.4333 hand-controller fraction `[derived]` from the SEDR 300 rate-command law, while the crew switch sequence stays `[described]` until the checklist locators are filled. Station-keeping (after PRs #35, #38 and #40): the Table 4-IV burn program runs in free dynamics against an independently propagated stage II with the ACE flying the reported attitudes as waypoints through the command mixer (`test_stationkeeping_waypoint_attitude.gd`); the relative motion stays inside the report's 0.3-5.1 nmi envelope with a consistent +4 to +10 ft/s away bias, which points the next calibration at the initial separation relative state (SC4_STATIONKEEPING_DYNAMICS_DIAGNOSTIC.md).

---

## M5 — Polish, comfort, performance, and v1.0 (4–6 weeks) — OPEN, HARDWARE AND ASSET GATED

### M5A — Visual and audio pass

**Status**: partial, procedural. `src/presentation/cabin_materials.gd` is the shared material library: one instance per role (wall, bulkhead, panel face, seat, hatch, glass, bezel, lettering) with a provenance record per role naming the period photograph that justified the look, all `[estimated]` (`tests/unit/test_cabin_materials.gd` fails on a role without one). The blockout wall shader carries frame stringers and grime, panels are near-black satin, the glass has a cheap fresnel edge and one instance per pane for the plasma tint, panel lettering renders at 64 px with a dark outline (ART_PIPELINE §10), two warm panel floods follow the instrument-lighting load, and the environment tonemaps with ACES. The QA reach tint is opt-in (`qa_reach_tint`) and never ships. `src/presentation/audio_director.gd` synthesises every sound at runtime from bus events (switch, breaker, rotary and button clicks; thruster thumps on rising edges; retro ignition per motor; separation, chute and splashdown shocks; a Quindar tone on each new CAPCOM line; continuous rumble from retro thrust, ascent g and dynamic pressure; suit-fan hum while that load is on the bus; breathing effort above 3.5 g in launch and entry), counted rather than played when headless, with every mission event either mapped to a sound or listed as deliberately silent. `src/presentation/cabin_presentation.gd` lights instrument lettering and the panel floods from the instrument bus, tints and lights the windows from the plasma proxy, and flags thruster flicker. **Asset status reconciled 2026-09-22:** the manifest now has 19 targets, with seven material, four geometry and two soft-goods targets declared runtime-ready. Both installed seats, cushions and hanging restraints now have a reproducible native authoring path and reusable GLB, retaining estimated/photo-fit confidence. All 13 sound keys have runtime-consumed estimate recipes. See [estimated cockpit data delivery](ESTIMATED_COCKPIT_DATA.md). Historical dimensional calibration remains unresolved; historical audio covers all 26 scheduled passes (3 reel-derived, 23 exact Carnarvon copies), and physical foley/ambience recordings remain source-blocked. Archival playback now follows pause, same-pass checkpoint seeks and native-speed resumption after time acceleration. See [priority 5 assets and sound status](PRIORITY5_COCKPIT_ASSETS_AND_SOUND.md) for exact remaining work and the limits of manifest/automated evidence.

- Final materials, lighting, glass, labels, interior wear, Earth/space presentation.
- Switch/breaker/controller audio.
- Thruster, cabin, launch, re-entry, parachute, splashdown, and CAPCOM audio.

### M5B — Comfort and learning

**Status**: partial. `src/presentation/comfort.gd` (rides on the camera, never moves it): window vignette from body rate and re-entry dynamic pressure, optional stabilised-horizon ring aligned to LVLH, authentic mode that disables every aid (`V` / `H` keys on desktop). Interactive controls lock above 10× time acceleration (`SimClock.INTERACTIVE_MAX_RATE`, `sys.controls_locked`, tested). `src/mission/checklist_assist.gd` follows any procedure JSON as the crew works it and publishes the next control id and prompt (`C` cycles the mission procedures on the HUD). `src/presentation/wrist_menu.gd`: a palm-facing pushbutton panel on the left hand (camera-mounted and `M`-toggled on the desktop) for recentre, seated-height calibration (±1 cm steps applied on recenter, both rigs), vignette, horizon aid, authentic mode, checklist highlight, time rate, pause, next checklist, a confirmed phase jump (fresh flight at the pad, in orbit, or from the retro-prep / entry-interface mission checkpoints, with that phase's guide open; `tests/scenarios/test_main_scene.gd`) and a confirmed quit that lets the acceptance recorder write; choices persist in `user://comfort.json`. `src/presentation/checklist_highlight.gd` frames the next control of the followed procedure, off in authentic mode (`tests/unit/test_wrist_menu.gd`). `src/presentation/gaze_tooltip.gd` names the control under the gaze with its position after a 0.4 s dwell, off in authentic mode. `assets/data/tutorials/first_run.json` is a guided first run in the procedure format (`note` steps hold for a time, the rest follow the bus) loaded automatically on a first start and first in the `C` / CHECKLIST cycle (`tests/unit/test_gaze_tooltip_and_tutorial.gd`). On a tracked left hand the menu rides the palm joint and the gesture reads it; a fist never opens it. Open: the hardware pass of the menu's palm-facing gesture on controllers and tracked hands (VR_ACCEPTANCE.md).

- Wrist/palm menu.
- Recenter and seated-height calibration.
- Window vignette and optional stabilised-horizon aid.
- Checklist assist and tutorials.
- Authentic mode that disables assists.

### M5C — Performance and soak testing

**Status**: implemented headless; the hardware gate is open. `src/presentation/perf_monitor.gd` publishes frame time, draw calls, primitives, memory and the fixed-step cost against the ART_PIPELINE.md PC VR budgets (HUD line, `perf.over_budget`). `tests/scenarios/test_soak.gd`: a two-hour accelerated coast shows no channel or ticker growth, no measurable memory growth, orbital energy conserved to J2's periodic variation, stable checkpoint size, and a fixed-step cost of ~0.6 ms in GDScript (≈35× real time at 50 Hz). That cost is why the coast-step policy exists: with `sys.coast_ok` (no thrust, no aerodynamics, propagator active) and rate ≥ 100×, `SimClock` takes 1 s steps; 600 s at 1000× matches 1× to < 1 mm in 649 steps, and any thruster command returns to 0.02 s steps within the same step. Save/resume after a long coast is verified. Sustained 90 Hz on target hardware, frame-time spikes during interaction and the external tester pass remain manual (VR_ACCEPTANCE.md).

- Frame-time instrumentation.
- Draw-call/triangle/texture budgets enforced against `ART_PIPELINE.md`.
- Long-duration accelerated mission soak test for leaks/state drift.
- Save/resume checkpoint validation.

**Accept**:
- sustained 90 Hz on the chosen mid-range PC VR baseline in representative heavy scenes;
- no critical frame-time spikes during switch interaction, Earth rendering, re-entry, or parachute deployment;
- external tester comfort/interaction pass completed;
- release checklist green.

**M5 exit gate: v1.0 release.**

**Gate status (2026-09-10)**: not reachable from software. Of the accept list, sustained 90 Hz on the baseline PC, spike-free interaction and the external tester pass all need the XR Elite sitting; the release checklist needs produced assets (#62 pipeline: 0/6 PBR sets, 0/8 Blender assemblies, 0/26 CAPCOM cues). Named risk: the primary headset is standalone-capable, and if streaming through VIVE Hub proves the wrong daily path, the standalone Android build moves from v1.5 into M5C's performance gate.

**M5 status**: A, B and C are implemented as far as headless work allows; every remaining item needs the asset pipeline (sampled audio, final materials), the XR UI pass (wrist menu, calibration, tutorials) or a headset (frame pacing, comfort pass).

**OpenXR integration status (headless pass)**: the runtime is enabled in `project.godot` (`xr/openxr/enabled`, seated `LOCAL` reference space, no startup alert so the desktop fallback is silent), `scenes/main.gd` initialises OpenXR when a runtime answers and otherwise instantiates the desktop rig through the same `PlayerAnchor`; the session lifecycle is wired (`session_begun` sets the engine frame cap to the headset refresh and publishes `player.xr_session` / `player.xr_refresh_hz`, `session_focussed` / `session_visible` publish `player.xr_focus`, `session_stopping` clears them); the seated rig (`scenes/player/xr_rig.tscn`: `XROrigin3D`, `XRCamera3D`, two `XRController3D` with fingertip `Interactor` areas) recenters on session start, on the runtime's own recenter (`pose_recentered`) and on the B/Y button of either controller, and its heading formula is now tested headless (`tests/unit/test_xr_rig.gd`; the earlier formula put the user facing the aft bulkhead); the default OpenXR action map (`openxr_action_map.tres`) carries `primary`, `trigger`, `grip`, `menu_button`, `by_button` and the pose actions for the Touch, Index, Vive, WMR and Pico profiles; thumbsticks drive the attitude hand-controller channels (`hand_controller_input.gd`). Export presets for PC VR on Windows and Linux are checked in (`export_presets.cfg`). The headset gate itself is prepared: `HEADSET_RUN.md` walks the tester through the checklist and `VrAcceptanceRecorder` writes the acceptance tables with the objective rows' evidence filled from the bus (`tests/scenarios/test_vr_acceptance_recorder.gd` checks the record on the desktop rig). Still open and hardware-gated (VR_ACCEPTANCE.md): first run on a headset, the fingertip actuation pass on the dense panels, the wrist/palm menu, seated-height calibration UI, hand tracking on real hands (`TrackedHand` builds the procedural hand mesh, fingertip touch and pinch/point-and-pinch actuation, tested headless with a synthetic tracker in `tests/unit/test_hand_tracking.gd`; the attitude hand controller is grabbed with the controller grip or a tracked fist (`Grabber`, `scenes/controls/hand_controller.gd`, tested headless in `tests/unit/test_grab_interaction.gd`); the manoeuvre T-handle is grabbed the same way and fires the OAMS translation TCAs through `src/systems/maneuver_control.gd` (`tests/unit/test_maneuver_control.gd`); the wrist menu rides a tracked left palm and opens on its palm-facing gesture, never on a fist (`tests/unit/test_wrist_menu.gd`)), the standalone XR Elite export (v1.5), and the 90 Hz frame-pacing record. Primary headset: HTC Vive XR Elite via VIVE Hub streaming and SteamVR; its Vive Focus 3 controller profile is bound in the action map and pinned by `tests/unit/test_openxr_action_map.gd`, and the wrist menu also toggles on the left Menu button because the palm-gesture axis is unverified on those controllers. Grab interaction is native (`Grabber`), so `godot-xr-tools` is no longer needed for it. Controller haptics pulse on a fingertip actuation, a grab and the stick breakout / T-handle detents (`src/interaction/haptics.gd`, `tests/unit/test_haptics.gd`); how they feel is acceptance row A9. Breakers open only by a deliberate pinch-and-pull (tracked pinch or controller trigger at the fingertip, 1 cm out), never by a fingertip brush (`tests/unit/test_breaker_pull.gd`, A5). Rotary selectors are grabbed (pinch or grip) and twisted through their detents with hysteresis and a pulse per step (`tests/unit/test_rotary_twist.gd`, A6). The command pilot's hatch handle unlatches by a two-stage grip (pull out, hold 1 s) and relatches by pushing back; it is the handle only, the leaf opens with the v2.0 EVA work (`tests/unit/test_hatch_handle.gd`).

---

## v1.5 — Reliability, accessibility, and mission variants

- Fault injection and emergency procedures.
- Abort modes and ejection sequence.
- Standalone XR Elite (Android, HTC OpenXR vendor plugin) performance/build target. Promoted into M5 if the streaming path fails the M5 accept rows (see M5 gate status).
- Gemini 3 and Gemini 7 variants through data/config differences rather than forks.
- Expanded accessibility: remappable desktop controls, seated reach assists, captions/transcripts for CAPCOM.
- Scenario browser for launch, orbit, retrofire, re-entry, and emergency training starts.

**Gate**: variants reuse core systems without mission-specific code branching where data can express the difference.

---

## v2.0 — Rendezvous, docking, EVA, multiplayer

### v2.0A — Gemini 6/7 rendezvous
- target vehicle/orbit state;
- radar and relative-motion displays;
- closing-rate and terminal-phase manoeuvres;
- rendezvous training scenarios.

### v2.0B — Agena docking
- Gemini 8/10–12 mission variants;
- docking target dynamics and docking mechanism;
- coupled-vehicle attitude/orbit state.

### v2.0C — EVA
- right-hatch EVA path;
- tether dynamics and handholds;
- external spacecraft interaction.

### v2.0D — Two-crew multiplayer
- authoritative simulation state separated from local XR presentation;
- command-pilot/pilot role ownership;
- synchronized control events and mission state;
- latency-safe interaction rules.

**Gate**: rendezvous/docking physics and two-crew synchronization must remain deterministic enough to replay a recorded control-event stream and obtain the same simulation outcome within documented tolerances.

---

## Continuous validation tracks

These run across milestones rather than waiting for the end:

1. **Reference debt** — every `[estimated]` value has an owner/source target and is removed as evidence becomes available.
2. **Regression** — CI runs unit, integration, data-schema, and deterministic simulation tests.
3. **VR hardware** — one repeatable headset acceptance pass covers recentering, reach, controller/hand actuation, haptics, and comfort.
4. **Performance** — representative cabin/orbit/re-entry benchmark scenes are profiled from M2 onward, not only in M5.
5. **Historical QA** — geometry screenshots, instrument readings, and mission timings are compared against cited references and retained as review artifacts where practical.
6. **Save/replay readiness** — simulation truth should be serializable/checkpointable from M2 onward so long missions and later multiplayer do not require architectural rewrites.

**Track status (2026-09-10)**: reference debt, regression and save/replay are healthy (tag tables and checkpoint replay are enforced by tests). Historical QA is partial: seat-view renders are CI artifacts but no comparison against cited imagery has been made. Performance is weak: a perf monitor and a headless soak exist, no profile on target hardware. VR hardware is absent: zero acceptance passes recorded.
