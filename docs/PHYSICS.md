# Flight Dynamics Model

This document defines the simulation's dynamics contract. It separates four things that must not be conflated:

1. **Model definition** — equations, state, frames, integration, and system boundaries.
2. **Reference parameters** — physical constants and Gemini-specific values, each traceable to a source.
3. **Validation targets** — independent tests with explicit tolerances.
4. **Implementation status** — what the current code demonstrably passes.

A passing test does not upgrade an estimated input into historical fact. Parameter confidence follows `docs/REFERENCE_POLICY.md` and `reference/datum_sheet.md`.

## 1. Frames and conventions

| Frame | Definition | Use |
|---|---|---|
| ECI | Earth-centred inertial, J2000 equator/equinox | Propagation state |
| ECEF | Earth-fixed, rotates with Earth (GMST from mission date) | Ground track, station coverage, Earth rendering |
| LVLH | Local vertical / local horizontal: +Z toward nadir, +X along velocity, +Y completes right-hand | Orbital attitude reference, retro attitude |
| Body | Gemini spacecraft axes: +X out the nose, +Z crew-down, +Y toward the pilot seat | Thruster geometry, hand controller |
| Godot presentation | −Z forward, +Y up | Rendering only; never used as dynamics truth |

**Gemini body-axis gate:** confirm signs and handedness against the applicable Familiarization Manual material before sourced thruster geometry is accepted. Record the resolved convention and locator in the datum sheet. Code and data that depend on a provisional convention must remain tagged accordingly.

Attitude truth is stored as a unit quaternion `q_body_from_eci`. Angular rate truth is `omega_body` in rad/s.

### Frame-boundary rule

No dynamics API accepts an unqualified `Vector3` whose frame is ambiguous. Public parameters and bus channels include the frame in the name where ambiguity is possible (`pos_eci`, `vel_ecef`, `force_body`, etc.). Presentation code performs the final conversion into Godot coordinates.

## 2. State and numerical representation

State vector:

```text
r_eci  (3)   position, m
v_eci  (3)   velocity, m/s
q      (4)   attitude quaternion
omega  (3)   body rates, rad/s
m      (1)   total mass, kg
m_oams, m_rcs_a, m_rcs_b   propellant masses, kg
```

GDScript `float` is 64-bit, but Godot `Vector3` storage may not be. Orbital truth therefore uses a double-precision representation (`Vec3d`, packed float64 values, or equivalent). Conversion to `Vector3` occurs only at the presentation boundary.

### Fixed-step contract

- `SimClock` owns simulation time.
- Dynamics integrates fixed simulation steps independent of render rate.
- Render interpolation must never feed back into truth state.
- Time acceleration may increase coast-step size only within validated bounds.
- Thrusting, attitude transients, retrofire, and re-entry use the smaller validated step.

Baseline integrator: RK4. Current intended sub-step guidance is approximately 0.02 s during thrusting/re-entry and up to 1 s during coast, but these are **implementation parameters**, not historical data. Change them only with convergence tests.

Implemented policy: `SimClock` steps 0.02 s normally and 1.0 s only when all of the following hold: `Dynamics` published `sys.coast_ok` at the end of the previous step (propagator active, no thrust, no aerodynamics, every thruster idle, ACE not in an autonomous mode), the rate is ≥ 100×, no command channel (`ctl.*`, tracked by `Bus.command_epoch`) has changed since that step, and the step would not cross the next scheduled mission event or transition GET (`seq.next_event_get_s`, published by the sequencer; the clock lands exactly on it). The step that carries a new command, a mission event or a retrofire is therefore always a fine step; the earlier wording "returns to 0.02 s in the same step" was not guaranteed by the first implementation because the step length was chosen from the previous step's state. Validation row 7 covers the agreement and `test_soak.gd` records the tick lengths.

### Numerical acceptance

Every integrator or step-size change must run the validation matrix at two step sizes. A result that changes materially when the step is halved is not converged enough to claim validation.

## 3. Forces and torques

### 3.1 Gravity

Point mass plus J2:

```text
a = -mu r / |r|^3 + a_J2(r)
mu = 3.986004418e14 m^3/s^2
J2 = 1.08263e-3
R_e = 6378137 m
```

Earth constants are environmental reference data and should cite the chosen geodetic source in `REFERENCE_SOURCES.md`.

J2 is required for multi-day Gemini ground-track fidelity. The implementation must allow J2 to be disabled so the two-body solution can be validated independently.

### 3.2 Thrusters

Thruster data lives in `assets/data/spacecraft/thrusters.csv` or its successor data format. Per thruster:

```text
id
system (OAMS/RCS_A/RCS_B)
position_body (m)
direction_body (unit vector)
thrust (N)
isp (s)
minimum impulse / valve timing fields
source locator
confidence
```

Force and torque:

```text
F = sum(thrust_i * dir_i * on_i)
tau = sum((pos_i - cg) x (thrust_i * dir_i * on_i))
```

Propellant depletion:

```text
mdot = F / (Isp * g0)
```

**Critical rule:** estimated thruster positions may exercise software, but they cannot satisfy historical attitude-response acceptance. Tests that depend only on symmetry or algebra may run with estimates; tests claiming Gemini response require sourced geometry/thrust data.

Rate-command mode uses on/off thrusting with a deadband. Pulse mode fires a minimum impulse per qualified controller deflection. Valve rise/tail-off may be approximated until sourced transient data is available, but the approximation must be tagged.

Current implementation (`src/dynamics/dynamics.gd`, `src/systems/ace.gd`): first-order ramp-up 12 ms `[estimated]` and tail-off 12 ms `[derived]` so that a minimum-impulse command (10 ms valve time) integrates to the sourced 0.25 lbf·s; the ACE publishes the valve-open fraction of each 20 ms step (`prop.thruster.<id>.duty`) and Dynamics ramps toward that fraction, so pulse mode delivers the 10 ms bit and the rate loops emulate the analog switch-off inside the step (the valve stays open only as long as the previous step's measured rate change says the error needs to reach the hysteresis threshold). Rate-command loop fires above the deadband and holds until the error is inside a quarter of it (`hysteresis`), `[estimated]` pending the FAM §6 rate-gyro loop description.

Thruster data (`assets/data/spacecraft/thrusters.csv`, `ThrusterTable`): positions are structural coordinates in the `GeminiFrame` body frame (origin = legacy Gemini structural origin, 13.44 in aft of the LV mating plane), and torque is always `(pos - cg_current) × F`; each row carries the historical TCA number, ring, the ACE groups it answers (roll is the differential use of the yaw jets, 3+7 right / 4+8 left, THRUSTER_VALIDATION.md §3), thrust family (OAMS 8 × 25 lbf attitude, 6 × 100 lbf + 2 × 85 lbf canted translation; RCS 2 rings × 8 × 25 lbf) and minimum impulse in lbf·s (0.25 / 21.3 / 25, NESC-IB-22-05 App. B) with source, confidence and status per row. The RCS ring A/B positions and force vectors are `[sourced]` from NESC-IB-22-05 App. B Tables B.1–B.3 (`reference/nesc_gemini_thruster_geometry.json`; App. B states they come from the Gemini propulsion-system specification): ring A at station 188.77 in, ring B at 183.17 in, jets at (±14.9, ±12.31) in with each 25 lbf jet canted into 24.835 / 2.865 lbf components, converted inches → metres with no axis permutation because the NESC frame is the `GeminiFrame` body frame; the command map is Table B.7 (+pitch 5,6 / −pitch 1,2 / +yaw 3,4 / −yaw 7,8 / +roll 3,7 / −roll 4,8, +yaw = nose right about +Z), which reversed the yaw sign of the earlier estimated table. The OAMS attitude-jet station and the TCA 9/10 vertical arm are `[derived]` from the Gemini IV TCA 9/10 torque case (334 / 340 ft·lbf, `test_gemini_iv_tca_9_10_torque_case`); the other OAMS coordinates remain `[estimated]`. NESC Tables B.4–B.5 (engineering estimates, per App. B) put the attitude jets at x = 20 in and TCA 9/10 at z = ∓54.7 in, which would give about 456 ft·lbf for the TCA 10 case instead of the reported 340, so the two OAMS sources disagree and the derived values stand until a dimensioned installation source resolves it. The 0.25 lbf·s attitude minimum impulse is a 10 ms valve time, shorter than the 20 ms step; the ACE's sub-step valve timing delivers it (`test_minimum_impulse_command_delivers_the_sourced_impulse`).

### 3.3 Mass properties

Mass, centre of gravity, and inertia are configuration-dependent:

- launch,
- orbital with adapter,
- after equipment-section separation,
- after retro-section separation / re-entry module.

Published mass and CG data outrank geometry-derived estimates. Inertia may be estimated from geometry only while tagged `[estimated]`. A derived inertia tensor may validate software stability but cannot be used to claim historically accurate rate response.

Retro-motor propellant is a `RETRO` tank (113 kg `[estimated]`: the runtime total impulse of four sourced TE-385 motors, 2,580 lbf `[sourced]` × 5.55 s `[derived]` midpoint of the 5.4–5.7 s range, over the estimated 230 s Isp) consumed by `Dynamics` from `retro.mass_flow_kg_s` during the burn, so the retrograde reference row is the pre-burn mass and the burn itself lowers the mass. Current implementation: `assets/data/spacecraft/mass_properties.json` carries, per configuration, the Gemini IV Mission Report §3.3 weight-and-balance row (weight in lb, CG in legacy Gemini inches) as a `reference` condition together with the propellant assumed loaded at that condition; `MassProperties` converts it through `GeminiFrame` (legacy +Z → body +X, +X → +Y, +Y → −Z; origin 13.44 in aft of the mating plane, GEMINI_COORDINATE_MAPPING.md) and subtracts the propellant point masses to obtain the runtime dry mass and dry CG, so the total at the reference condition reproduces the report exactly (`test_mass_properties_reference_conditions`). Launch/orbit 7,879.05 lb, retrograde 5,432.44 lb, re-entry (0.05 g) 4,725.71 lb; the re-entry CG sits 1.58 in toward the crew's feet (+Z), which is the offset that trims the blunt body. The report's weight-and-balance lateral X is read positive to port (`[derived]`, GEMINI_COORDINATE_MAPPING.md: MR §5.1.4's negative roll from TCAs 4+8 fixes the report's roll sign, and Table 5.1-VIII then requires the launch CG 1.29 in starboard), so the rows are kept verbatim in `cg_report_in` and only the lateral sign is reversed into `cg_legacy_in`. Tank positions and the propellant load at each reference condition are `[estimated]`. Retro and re-entry inertias are `[estimated]`; the launch/orbit inertias are `[derived]` by fitting the Gemini IV RCS system-test accelerations (MR Table 5.1-VIII, flown at GET 96:35:40 with the adapter attached) with the sourced NESC RCS geometry (`inertia_provenance` in the data file, THRUSTER_VALIDATION.md §7): I_yy = I_zz = 6560 kg·m², I_xx = 2480 kg·m² (the single-jet row about the starboard launch CG), with the A+B row held out as the check. A fitted inertia stands only as long as the geometry it was fitted with.

### 3.4 Aerodynamics (re-entry)

Below the selected entry-atmosphere threshold, apply drag and lift:

```text
q_dyn = 0.5 * rho(h) * |v_rel|^2
F_drag = -q_dyn * S * C_D * vhat_rel
F_lift = q_dyn * S * C_L * lhat
```

where atmosphere rotation is included:

```text
v_rel = v_eci - omega_earth x r_eci
```

Reference area is based on the heat-shield diameter. Aerodynamic coefficients, L/D, trim angle and atmosphere model must carry source/confidence metadata. If Mach-dependent Gemini data is unavailable, an interim simplified model is allowed but must be visibly marked as such in code and acceptance results.

Lift direction is controlled through bank/roll. v1.0 may use a simplified bank-command law while the exact Gemini guidance law remains out of scope, but the UI and documentation must not describe the stand-in as the historical onboard law.

Current stand-in (`src/systems/guidance.gd`, not the historical onboard law): with COMPUTER MODE at RE-ENT, the computer powered and running (START COMP latched) and ATT CONTROL at RE-ENT, `guid.bank_cmd_deg` commands full lift (bank 0) and `guid.bank_cmd_valid` is true; the ACE rolls to it. `ctl.guid.bank_mode`, a test/dev channel with no cockpit control, overrides the command (0 LIFT UP, 1 HALF 60, 2 LIFT DOWN 180) for the footprint cases. In any other state RE-ENT only damps roll.

Heating is not a coupled thermal model in v1.0. Plasma glow and communications blackout may use a documented proxy, with thresholds treated as presentation/system parameters unless sourced.

Current implementation (`src/dynamics/aero.gd`, `assets/data/spacecraft/aero.json`): no L/D is prescribed. The body carries an axial force `C_A` (1.35 `[estimated]`) along its axis and a normal force `C_Nα·sin α` (0.31/rad `[estimated]`) opposing the lateral flow, both acting at an estimated pressure-centre station 1.0 m nose-ward of the re-entry CG; the moment of these about the actual CG from `mass_properties.json` trims the blunt body at `sin α_trim = C_A·z_cg / (C_Nα·(x_cp − x_cg))`, which with the mission-report 1.58 in offset gives 10.1° (MR §5.1 reports about 10° at maximum heating; `tests/unit/test_aero_trim.gd`), and the lift at trim follows from the force resultant: about 0.13 L/D toward body +Z, the heavy (feet) side. That replaces the earlier prescribed 0.2 and the assumption that lift pointed toward −Z; the trimmed body lifts toward its CG-offset side, and the bank angle and the ACE bank-loop sign are now derived from the computed lift direction. Pitch/yaw rate damping (0.08 per rad/s, scaled by q·S·d) `[estimated]`; the RE-ENT rate-command deadband is 2°/s `[estimated]` because a body trimmed at ~10° and rolled at the flown 6.5°/s puts a steady ~1.1°/s coning component on the pitch/yaw gyros, and a narrower deadband makes the ACE fight the trim moment it cannot overcome (the RCS emptied by 60 km in that configuration); reference area from the 90 in heat shield; heating proxy √ρ·v³ with `[estimated]` thresholds for blackout and plasma; chutes as drag area with inflation ramps, suppressing body lift and moment. Still an interim model: the coefficients and cp station are estimates chosen to reproduce the reported trim, not a Mach table, so the aero stays `[estimated]` and row 4 remains software validation.

### 3.5 Parachutes

Parachute phases are event-driven and include drogue, pilot/main deployment, inflation ramp, suspension transition, and splashdown termination. Deployment altitudes/timings must be mission/configuration data rather than constants embedded in scene scripts.

### 3.6 Launch

Titan II ascent is scripted, not six-DOF simulated. A time-tagged reference profile drives altitude, velocity, flight-path angle and acceleration until orbital insertion. The propagator takes over at a defined insertion state.

The handoff must be testable: the first propagated state after insertion must be continuous with the scripted state within explicit tolerances.

## 4. Environment and ephemeris

- Earth rotation: GMST or equivalent from mission epoch.
- Sun direction: validated low-precision ephemeris adequate for lighting/horizon-sensor use.
- Moon: same accuracy philosophy unless a mission-specific visual comparison needs more.
- Ground stations: geodetic coordinates plus minimum elevation, with coverage computed geometrically.

Environment calculations publish truth in documented frames. Rendering scale is a presentation concern only.

## 5. Attitude control electronics (ACE)

Target modes:

| Mode | Behaviour |
|---|---|
| Direct | Controller deflection commands thrusters directly |
| Pulse | One qualified minimum impulse per deflection event |
| Rate Command | Controller maps to target body rate; feedback loop controls thrusters |
| Re-entry Rate Command | RCS-only rate command with re-entry characteristics |
| Re-entry | Automatic roll/bank command with pitch/yaw damping |
| Horizon Scan | Horizon-referenced pitch/roll behaviour, yaw manual |
| Platform | IMU/reference-platform attitude hold |

The logic reads bus channels such as `ctl.hand_controller.*`, `ctl.ace.mode`, `guid.imu.*`, and `guid.horizon.*`, and publishes thruster commands. The exact channel catalog is authoritative, not this prose example.

### ACE fidelity ladder

- **L0 — logic only:** correct mode transitions and command routing.
- **L1 — response shape:** stable, sensible response with estimated mass/thruster data.
- **L2 — sourced response:** uses sourced thruster geometry, thrust and mass properties.
- **L3 — historical response:** rate/deadband/transient behaviour matches documented Gemini evidence within defined tolerance.

A PR must state which level it achieves.

## 6. Validation matrix

Validation tests must report inputs, step size, expected result, measured result, tolerance, and parameter-confidence prerequisites. Do not replace acceptance criteria with a bare `passes` label.

| # | Test | Pass criterion | Historical prerequisites | Current evidence |
|---|---|---|---|---|
| 1 | Two-body orbit, no J2, 1 orbit | Position error < 10 m vs independent analytic Kepler solution | none beyond standard constants | software-validated: `tests/unit/test_orbit.gd`, RK4 at 1 s steps, error < 1 mm after one Gemini IV orbit |
| 2 | J2 nodal regression, 3 days near Gemini 4 orbit | Within 2% of independent secular-rate calculation | orbit definition; Earth constants | software-validated: `tests/unit/test_orbit.gd`, RK4 at 10 s steps, −22.49° simulated vs −22.36° analytic (0.6%) |
| 3 | Retrofire delta-V / entry interface | Sourced retro event produces entry-interface timing within +/-30 s of mission reference | retro thrust/timing, mass, mission trajectory | software-validated: `tests/scenarios/test_retrofire.gd`; the Gemini IV sequence (MR Table 5.1-X timing, TE-385 2,580 lbf `[sourced]` × 5.55 s `[derived]`, retrograde mass from MR §3.3) gives 106 m/s, within 3 % of the rocket equation on the propellant burned and of the NASM total-impulse cross-check over the mean burn mass; entry interface at 121.92 km reached 530 s after retro-section jettison vs 544 s from a two-body prediction on the post-burn elements (J2 accounts for the difference); historical gate open until a Gemini IV retro Δv or burn trace is sourced (the earlier ~97 m/s figure carried no locator) |
| 4 | Re-entry footprint | Lift-up/lift-down spread consistent with sourced Gemini capability/reference cases | aerodynamic model and entry state | software-validated: `tests/scenarios/test_reentry.gd`; from the simulated retrofire state on the sourced TE-385 motors, full lift-up and full lift-down splash 740 km apart, lift-down the harder entry (4.3 g vs 14.4 g peak); chute sequence reaches splashdown with no state discontinuity; the Gemini IV flown zero-lift rolling entry lands between the two extremes at 9.1 g peak. Lift follows from the CG-offset trim (~0.13 L/D at the reported ~10°) rather than a prescribed 0.2, so the footprint is narrower than the first estimate; coefficients, cp station and chute areas are `[estimated]`, the flown roll rate is `[sourced]`; the sourced footprint comparison is the historical gate |
| 5 | Rate command | Commanded rate achieved and maintained within sourced ACE tolerance | sourced thruster/mass/ACE parameters for historical claim | software-validated at ACE level L1: `tests/unit/test_attitude_control.gd` and `test_propulsion.gd`, 1°/s command settles at 0.98°/s (deadband 0.2°/s, hysteresis 0.25) with estimated thruster geometry and mass; historical fidelity gated on sourced data |
| 6 | Insertion handoff | Scripted launch -> orbit transition continuous within defined position/velocity tolerance | sourced insertion state/profile | software-validated: `tests/scenarios/test_launch_and_checkpoint.gd`; scripted state at SECO gives 162.0 × 281.5 km, i 32.57° (profile shape `[estimated]`); first propagated step continuous in position and speed to 1e-3 |
| 7 | Time-acceleration invariance | Coast result at accelerated stepping stays within agreed error of 1x reference | validated coast step policy | software-validated: with the coast-step policy, 600 s at 1000× (649 mixed 1 s / 0.02 s steps) matches the 1× result to < 1 mm; the first tick after a new command and the first retrofire tick are 0.02 s while the approach is coasted coarsely, and auto retrofire fires on its GET (`test_soak.gd`, tick lengths recorded from `SimClock.ticked`) |
| 8 | Deterministic replay | Same initial state + inputs + fixed-step settings reproduce truth state within deterministic tolerance | serialized state contract | software-validated: JSON checkpoint at T1, run to T2, fresh runtime restored from the JSON and run to T2 agrees in position, velocity, attitude, rates, propellant and battery charge to 1e-6 relative |

### Status vocabulary

Use only these terms in PRs and docs:

- **not implemented** — no executable path.
- **implemented, unvalidated** — code exists; target not independently checked.
- **software-validated** — numerical/logic target passes, but historical inputs may still be estimated.
- **historically validated** — required inputs are sourced and the result meets the historical acceptance tolerance.
- **hardware-validated** — where applicable, behaviour was also confirmed on target VR hardware.

## 7. Parameter and placeholder discipline

Every mission/vehicle parameter that can materially affect a validation result must be classifiable as:

- `sourced` — primary/approved source with locator;
- `derived` — reproducible calculation from sourced values;
- `estimated` — intentional placeholder;
- `tuned` — selected to match a target; must never be disguised as sourced.

`tuned` values require special scrutiny: document what was tuned, against which reference, and whether the tuning compromises independent validation.

Hard-coded estimated historical values in dynamics scripts are prohibited. Put them in mission/spacecraft data with confidence metadata.

## 8. Determinism, save state and replay

From M2 onward, truth state must be serializable without serializing the render tree. Minimum checkpoint payload:

- mission identifier and version,
- GET / simulation epoch,
- orbital state,
- attitude/rates,
- masses/propellant,
- system states that affect future truth,
- deterministic event/sequence state,
- simulation settings that affect integration.

A restored checkpoint must not depend on the player's current head pose or presentation transforms.

## 9. PR acceptance checklist for dynamics changes

A dynamics PR is not complete until it states:

- which model section changed;
- which parameters changed and their confidence/source locators;
- which validation rows are affected;
- test step sizes and tolerances;
- whether results are software-validated or historically validated;
- whether serialization/replay compatibility changed;
- whether presentation-only code was kept out of truth calculations.

When a change improves a test result by altering both the model and the expected reference, reviewers must verify that the reference remains independent.
