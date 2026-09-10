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
