# Gemini IV station-keeping free-dynamics diagnostic

This note records the first independent station-keeping residual pattern from PR #38 and the controlled RATE-CMD experiment in PR #40. It is a diagnosis record, not a source-data fixture and not an acceptance specification.

## Baseline provenance

- Run: PR #38, `test_translation_only_free_run_records_source_residuals_without_fitting`
- Accepted head: `28c6847159dfdcdb36054641e503bfea1ed21e8c`
- Historical observations: `reference/gemini4_stationkeeping_relative_motion_checkpoints.json`
- Spacecraft attitude: initialized once from the explicitly approximate separation snapshot, then free dynamics only
- Translation: 74 resolved Table 4-IV component windows, exact fractional overlap at 20 ms edges
- Stage II: independently propagated from reported apsides, but with the direct-start angular orientation inherited from the estimated mission fixture; no historical relative-state fit
- TCA 9 policy: explicit `assume_failed`

## PR #38 printed residuals

| GET | Sim range | Sim range rate | Sim LOS-normal speed | Body rate roll/pitch/yaw | Residual to reported observation |
|---|---:|---:|---:|---:|---|
| 00:09:21 | 0.315 nmi | +7.80 ft/s | 4.90 ft/s | +0.01 / -2.08 / +1.89 deg/s | range +114 ft; range rate +6.30 ft/s |
| 00:30:25 | 3.784 nmi | +36.39 ft/s | 1.98 ft/s | -0.46 / +1.91 / -4.24 deg/s | range +17,889 ft; range rate +29.89 ft/s |
| 00:35:58 | 6.130 nmi | +50.70 ft/s | 14.89 ft/s | -2.34 / -25.32 / +17.60 deg/s | range rate +53.10 ft/s (history is -2.4 ft/s closing) |
| 00:52:00 | 15.643 nmi | +61.50 ft/s | 83.09 ft/s | -2.08 / -45.05 / -7.46 deg/s | range +93,248 ft; normal speed +75.09 ft/s |
| 01:05:30 | 23.058 nmi | +48.36 ft/s | 143.92 ft/s | -2.65 / -46.11 / -31.66 deg/s | range +130,379 ft; range rate +31.36 ft/s |

## Baseline diagnosis

The baseline made **live attitude control during translation** the first debt to isolate, rather than fitting the initial spacecraft/stage-II relative state immediately.

The initial-state model is still provisional and must eventually be reconstructed, but it does not explain the shape of the baseline miss by itself:

1. At the first checkpoint the simulated range is only 114 ft high. That is much too close for a position offset alone to explain the later 20+ nmi divergence.
2. The first range-rate residual is +6.30 ft/s. If that bias simply persisted from 00:09:21 to 00:30:25, it would add about 7,963 ft of range error. The observed range residual at 00:30:25 is 17,889 ft, leaving roughly 9,900 ft of additional divergence generated after the first checkpoint.
3. The error grows with the maneuver sequence rather than as a smooth initial-condition offset. Between 00:30:25 and 00:35:58, the historical thrust sequence should cancel the outward rate and establish 2.4 ft/s closing. The free run instead accelerates to 50.7 ft/s away.
4. Body rates grow from roughly 2 deg/s early to tens of deg/s. By 00:35:58 the vehicle is at about -25 deg/s pitch and +18 deg/s yaw; by 00:52 it is near -45 deg/s pitch. Translation forces are therefore being applied in rapidly rotating, historically wrong directions.
5. Gemini IV Mission Report §7.1.2.8.2 explicitly states that rate command was used during translation thrusting and provided excellent damping/control. The translation-only baseline intentionally omitted that control path.

That justified a controlled test before changing any initial relative-state parameter.

## Command-mixing rule

ACE and the historical replay cannot both independently own `prop.thruster.<id>.cmd/duty`; whichever SYSTEMS ticker runs last would erase the other producer.

The validation seam is:

1. ACE runs first and records its own per-thruster valve duty before any scenario overlay.
2. The station-keeping harness computes the historical translation duty for the same 20 ms interval.
3. For a physical jet used by both, final duty is `max(ace_duty, historical_translation_duty)`.
4. ACE commands on non-overlapping jets are left untouched.
5. Historical translation duty is never reduced by the controller.

This is an OR/union of simultaneous valve-open requests, not additive thrust or duplicated propellant flow.

## Centered RATE-CMD controlled comparison

Focused GitHub Actions run `34425774771` executed all three station-keeping diagnostic tests successfully. The controlled run uses centered OAMS RATE CMD and stops at the 00:35:58 checkpoint. It does **not** invent the crew's hand-controller history or reset attitude to the reported Table 4-IV gimbal rows.

| GET | Translation-only body-rate magnitude | RATE-CMD body-rate magnitude | Translation-only range-rate residual | RATE-CMD range-rate residual | RATE-CMD OAMS delta |
|---|---:|---:|---:|---:|---:|
| 00:09:21 | 2.81 deg/s | 0.086 deg/s | +6.30 ft/s | +8.59 ft/s | -0.09 kg |
| 00:30:25 | 4.67 deg/s | 0.320 deg/s | +29.89 ft/s | +30.06 ft/s | -0.27 kg |
| 00:35:58 | 30.92 deg/s | 0.214 deg/s | +53.10 ft/s | +51.03 ft/s | -0.95 kg |

Raw controlled samples:

| GET | Range | Range rate | LOS-normal speed | Body rate roll/pitch/yaw | Residual |
|---|---:|---:|---:|---:|---|
| 00:09:21 | 0.328 nmi | +10.09 ft/s | 3.48 ft/s | 0.00 / -0.07 / +0.05 deg/s | range +193 ft; range rate +8.59 ft/s |
| 00:30:25 | 3.830 nmi | +36.56 ft/s | 2.20 ft/s | -0.04 / +0.29 / +0.13 deg/s | range +18,170 ft; range rate +30.06 ft/s |
| 00:35:58 | 6.117 nmi | +48.63 ft/s | 13.16 ft/s | -0.04 / -0.09 / +0.19 deg/s | range rate +51.03 ft/s |

## Refined diagnosis

The controlled run cleanly separates the debts:

- **Live RATE-CMD damping is real and necessary.** It removes 93-99% of the body-rate magnitude at the sampled checkpoints and prevents the translation-only tumble. The extra OAMS consumption confirms that the controller is actively correcting rather than merely changing bookkeeping.
- **Centered RATE CMD does not materially repair the relative trajectory.** At 00:30:25 the range-rate residual changes from +29.89 to +30.06 ft/s; at 00:35:58 it improves only from +53.10 to +51.03 ft/s, about 3.9%. The range residual at 00:30:25 actually changes from +17,889 to +18,170 ft.
- Therefore the runaway body rates were a serious physics defect, but they were **not the dominant source of the relative-motion residual through 00:35:58**.

This does **not** make the initial spacecraft/stage-II state the immediate next thing to fit. Centered RATE CMD intentionally holds near-zero rates around the initial attitude, whereas the source ledger shows deliberate, large attitude changes before and during the later translation maneuvers. The flown RATE-CMD mode was a crew-commanded rate system, not an attitude hold at the separation orientation.

The next control-side debt is therefore the **historical commanded-attitude trajectory**: reconstruct the crew's deliberate maneuver between the source attitude snapshots and let RATE CMD fly that trajectory through the same command mixer. The source gimbal rows should be comparison/waypoint evidence, not state resets.

Only after that free, live-controlled replay should the exact separation spacecraft/stage-II relative-state vector be estimated from the postflight reconstruction. If a waypoint-driven RATE-CMD run keeps body rates bounded and still leaves the same approximately +30 to +50 ft/s range-rate residual, then the initial relative state becomes the dominant remaining calibration debt.

## Waypoint-driven attitude run (third diagnostic)

Run: `tests/scenarios/test_stationkeeping_waypoint_attitude.gd`, `test_waypoint_rate_command_flies_source_attitudes_through_the_mixer`. Same harness, same initial state, same `assume_failed` TCA-9 policy and the same command mixer as the centred RATE-CMD run. The one change is the control target: the ACE is in PLATFORM mode (its attitude-hold loop over the rate loop, the stand-in for the crew steering in RATE CMD to the attitude the report records at each burn) and every second the target is the next Table 4-IV row's attitude: the reported gimbal triplet through the sourced Y-Z-X transform on the ORB-RATE reference anchored at the 00:20:00 alignment, or BEF against the instantaneous LVLH for the five prose rows. The attitude truth is never written after the explicit initial snapshot; the ACE has to fly there with the OAMS attitude jets, and its duty is mixed with the historical translation by `max()` as before.

| GET | Range | Range rate | LOS-normal speed | Body rate roll/pitch/yaw | Residual to reported observation |
|---|---:|---:|---:|---:|---|
| 00:09:21 | 0.299 nmi | +5.23 ft/s | 2.63 ft/s | -0.13 / +0.11 / -0.11 deg/s | range +19 ft; range rate +3.73 ft/s |
| 00:30:25 | 1.202 nmi | +10.64 ft/s | 0.16 ft/s | -0.10 / +0.25 / +0.05 deg/s | range +2,201 ft; range rate +4.14 ft/s |
| 00:35:58 | 1.629 nmi | +6.88 ft/s | 3.59 ft/s | +0.10 / +0.05 / -0.03 deg/s | range rate +9.28 ft/s (history is -2.4 ft/s closing) |
| 00:52:00 | 2.482 nmi | +8.34 ft/s | 19.91 ft/s | -0.04 / -0.10 / 0.00 deg/s | range +13,280 ft; normal speed +11.91 ft/s |
| 01:05:30 | 4.411 nmi | +27.33 ft/s | 31.64 ft/s | +0.02 / -0.07 / -0.07 deg/s | range +17,082 ft; range rate +10.33 ft/s |

Attitude tracking at the sampled burn starts: mean 0.8 deg, worst 4.6 deg from the reported attitude; OAMS used 25.1 kg over the 71 rows (translation plus steering), against 190 kg loaded.

Comparison with the two earlier runs, range-rate residual at the three shared checkpoints:

| GET | Translation only | Centred RATE CMD | Waypoint RATE CMD |
|---|---:|---:|---:|
| 00:09:21 | +6.30 ft/s | +8.59 ft/s | +3.73 ft/s |
| 00:30:25 | +29.89 ft/s | +30.06 ft/s | +4.14 ft/s |
| 00:35:58 | +53.10 ft/s | +51.03 ft/s | +9.28 ft/s |

## Diagnosis after the waypoint run

- **The commanded-attitude trajectory was the dominant control-side debt**, as the refined diagnosis predicted. Flying the reported attitudes removes about 85 % of the range-rate residual at 00:30:25 and 00:35:58, and the whole run now stays inside the report's 0.3-5.1 nmi station-keeping envelope (0.30 nmi at the first checkpoint, 4.41 nmi at the last).
- **What remains is small and consistent in sign.** The model is +4 to +10 ft/s more "away" than the report at every rated checkpoint, and 1.2 nmi instead of 0.84 nmi at 00:30:25. At 00:35:58 the report has the sequence establishing 2.4 ft/s closing; the model still opens at 6.9 ft/s. A persistent away bias of this size from the first checkpoint onward is the signature of an initial relative-state error, not of a control defect.
- **The initial separation relative state is therefore now the dominant remaining calibration debt**, exactly the condition the refined diagnosis set for it: the stage II carries the mission fixture's estimated direct-start orientation and no separation impulse (the report's 2-3 ft/s of unknown direction), and the spacecraft's separation Δv comes only from the first ledger burn. That reconstruction should come from the report's postflight simulation context (corrected IGS insertion vector, 6-7 ft/s initial separation velocity), not from fitting the checkpoints.
- Secondary items still visible: the closest-approach normal speed at 00:52 (19.9 vs 8.0 ft/s) and the growth after 00:52, which the crew's manual flying between rows and the TCA-9 assumption both feed.

No acceptance thresholds are defined by this run either; the assertions in the test are controller integrity only (body rates bounded, the ACE at the reported attitude before the burns).
