# Gemini IV station-keeping free-dynamics diagnostic

This note records the first independent station-keeping residual pattern from PR #38 and the next controlled experiment. It is a diagnosis record, not a source-data fixture and not an acceptance specification.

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

## Diagnosis

The dominant next debt is **live attitude control during translation**, not the initial spacecraft/stage-II relative state.

The initial-state model is still provisional and must eventually be reconstructed, but it does not explain the shape of this miss:

1. At the first checkpoint the simulated range is only 114 ft high. That is much too close for an initial relative-state error to explain the later 20+ nmi divergence by itself.
2. The first range-rate residual is +6.30 ft/s. If that bias simply persisted from 00:09:21 to 00:30:25, it would add about 7,963 ft of range error. The observed range residual at 00:30:25 is 17,889 ft, leaving roughly 9,900 ft of additional divergence generated after the first checkpoint.
3. The error grows with the maneuver sequence rather than as a smooth initial-condition offset. Between 00:30:25 and 00:35:58, the historical thrust sequence should cancel the outward rate and establish 2.4 ft/s closing. The free run instead accelerates to 50.7 ft/s away.
4. Body rates grow from roughly 2 deg/s early to tens of deg/s. By 00:35:58 the vehicle is at about -25 deg/s pitch and +18 deg/s yaw; by 00:52 it is near -45 deg/s pitch. Translation forces are therefore being applied in rapidly rotating, historically wrong directions.
5. Gemini IV Mission Report §7.1.2.8.2 explicitly states that rate command was used during translation thrusting and provided excellent damping/control. The translation-only baseline intentionally omitted that control path.

Therefore the next experiment must preserve the source Table 4-IV translation firings while allowing the real ACE rate-command loop to add attitude-correction firings through thruster physics. It must not reset attitude to the source rows.

## Command-mixing rule

ACE and the historical replay cannot both independently own `prop.thruster.<id>.cmd/duty`; whichever SYSTEMS ticker runs last would erase the other producer.

The validation seam is:

1. ACE runs first and records its own per-thruster valve duty before any scenario overlay.
2. The station-keeping harness computes the historical translation duty for the same 20 ms interval.
3. For a physical jet used by both, final duty is `max(ace_duty, historical_translation_duty)`.
4. ACE commands on non-overlapping jets are left untouched.
5. Historical translation duty is never reduced by the controller.

This is an OR/union of simultaneous valve-open requests, not additive thrust or duplicated propellant flow.

## First controlled comparison boundary

The first controlled run uses centered OAMS RATE CMD and stops at the 00:35:58 checkpoint. It intentionally does **not** invent the crew's hand-controller history or use the reported Table 4-IV attitudes as state resets.

That means this experiment answers one narrow question: does restoring the historically documented live rate damping remove the runaway tumble and the maneuver-correlated divergence?

If body rates collapse but relative-motion residuals remain large, the next control debt is the crew's deliberate attitude maneuver history / source-attitude waypoint reconstruction. Only after that control-side experiment should the exact separation relative-state vector be fitted from the postflight reconstruction.
