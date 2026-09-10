# Gemini IV station-keeping free-dynamics diagnostic

This note records the independent station-keeping residual progression from PR #38, the controlled RATE-CMD experiment in PR #40, and the source-attitude waypoint experiment in PR #41. It is a diagnosis record, not a source-data fixture and not an acceptance specification.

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

## PR #40 command-mixing rule

ACE and the historical replay cannot both independently own `prop.thruster.<id>.cmd/duty`; whichever SYSTEMS ticker runs last would erase the other producer.

The merged validation seam is:

1. ACE runs first and records its own per-thruster valve duty before any scenario overlay.
2. The station-keeping harness computes the historical translation duty for the same 20 ms interval.
3. For a physical jet used by both, final duty is `max(ace_duty, historical_translation_duty)`.
4. ACE commands on non-overlapping jets are left untouched.
5. Historical translation duty is never reduced by the controller.

This is an OR/union of simultaneous valve-open requests, not additive thrust or duplicated propellant flow.

## PR #40 centered RATE-CMD comparison

Focused GitHub Actions run `34425774771` executed all three station-keeping diagnostics successfully. The controlled run used centered OAMS RATE CMD and stopped at the 00:35:58 checkpoint. It did **not** invent the crew's hand-controller history or reset attitude to the reported Table 4-IV gimbal rows.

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

Centered RATE CMD proved that damping was real and necessary but was not the dominant trajectory error: it removed the tumble while leaving almost all of the relative-motion residual.

## PR #41 source-attitude waypoint flight

The next experiment keeps the merged PR #40 mixer and real ACE, but replaces centered hand-controller input with a deliberately conservative reconstruction from the source attitude ledger:

- source attitudes are **targets only**, never truth-state writes;
- before the first platform alignment, the sourced BEF constraints are used directly;
- the 00:20:00 first-BEF-alignment LVLH reference is captured from the independently evolving orbit;
- post-alignment numeric rows use the already source-backed Gemini `Ry(pitch) * Rz(yaw) * Rx(outer_roll)` transform and 246.4 deg/hr ORB-RATE reference;
- between source rows, the requested RATE-CMD body rate is the shortest-rotation attitude error divided by time remaining, clipped by ACE's existing source-backed full-scale rates;
- during a historical translation window, the row attitude remains the target while the source translation firing and ACE correction firings are physically mixed by PR #40.

This is not a claim about the exact flown hand-controller timeline. It is a bounded reconstruction experiment asking whether physically flying the sourced attitudes explains the trajectory.

Focused run `34427884448` produced:

| GET | Range | Range rate | LOS-normal speed | Body rate roll/pitch/yaw | Residual |
|---|---:|---:|---:|---:|---|
| 00:09:21 | 0.303 nmi | +5.37 ft/s | 2.56 ft/s | +1.77 / +1.27 / +1.30 deg/s | range +40 ft; range rate +3.87 ft/s |
| 00:30:25 | 1.201 nmi | +10.62 ft/s | 0.34 ft/s | -1.49 / +0.27 / +0.79 deg/s | range +2,194 ft; range rate +4.12 ft/s |
| 00:35:58 | 1.625 nmi | +6.79 ft/s | 2.84 ft/s | +1.87 / +1.15 / -1.11 deg/s | range rate +9.19 ft/s |

The improvement is decisive. Compared with centered RATE CMD, the 00:35:58 range-rate residual falls from +51.03 to +9.19 ft/s. Compared with the original translation-only run, it falls from +53.10 to +9.19 ft/s. The missing commanded-attitude trajectory was therefore the dominant source of the large maneuver-correlated divergence.

Pre-burn attitude errors through GT4-SK-011 were:

`0.00, 0.06, 0.41, 0.10, 0.13, 0.07, 0.07, 0.11, 6.93, 0.36, 0.11 deg`.

Ten of the first eleven source attitudes are reached within 0.41 deg. GT4-SK-009 is the single clear outlier.

## Rejected zero-terminal-rate variant

A follow-up diagnostic changed the time-to-go law to `2 * attitude_error / time_remaining` so the ideal commanded-rate profile would approach zero at each waypoint. It was rejected rather than promoted:

- GT4-SK-009 remained 6.97 deg off, essentially unchanged from 6.93 deg;
- 00:35:58 range-rate residual improved only from +9.19 to +8.58 ft/s;
- OAMS remaining at 00:35:58 fell from 176.05 kg in the conservative waypoint run to 94.88 kg.

The extra control activity therefore did not resolve the outlier and consumed an implausibly large fraction of the OAMS load. The conservative average-rate law is retained until a better source constrains crew maneuver timing.

## GT4-SK-008/009 TCA-16 control-authority split

GT4-SK-008 begins at GET 1824.923 with an `Up` firing lasting 3.45 s. The source TCA identity map resolves `Up` to OAMS TCA 16. GT4-SK-009 begins at 1828.873, only 0.50 s after that first TCA-16 burn ends, and its sourced attitude differs only modestly from GT4-SK-008.

The persistent ~7 deg miss is consistent with a separate current-model geometry limitation:

- runtime TCA-16 is a single 100 lbf maneuver jet whose position is explicitly `estimated`;
- near this event the current model puts the spacecraft CG near body X = 2.68 m;
- with the current estimated TCA-16 location, its pitch moment is roughly +546 N m;
- the full opposing OAMS 25-lbf pitch pair supplies only roughly -453 N m;
- the current-model authority ratio is therefore about 1.20, leaving roughly +93 N m unopposed even when the attitude pair is fully firing.

That makes a several-degree attitude excursion during a 3.45 s TCA-16 firing physically expected **in the current model**. It is not evidence that the source attitude row is wrong. Because TCA-16 placement is still estimated, this is geometry debt rather than a quantity to tune from the station-keeping result.

The clean direct source remains McDonnell Specification Control Drawing **52-52701 Rev F, Model 133P Orbit Attitude and Maneuver System**. A dimensioned installation source can resolve the maneuver-TCA location/thrust-line question without fitting geometry to this trajectory.

## Residual decomposition and next calibration boundary

The waypoint run now separates the remaining debts rather than combining them:

1. **Initial relative-state debt is visible before the TCA-16 outlier.** Range-rate residual is +3.87 ft/s at 00:09:21 and +4.12 ft/s at 00:30:25. Once the source attitude trajectory is flown, that bias is nearly stationary across more than 21 minutes instead of growing from +6.3 to +29.9 ft/s. This makes the provisional spacecraft/stage-II relative state a legitimate next calibration target for the **pre-TCA-16 window**.
2. **A local TCA-16 geometry/control-authority debt appears after 00:30:25.** By 00:35:58 the residual has increased to +9.19 ft/s, while GT4-SK-009 is the one large attitude-tracking outlier. Do not use that later residual to fit the initial state until the maneuver-thruster geometry is independently constrained.
3. **Do not tune OAMS geometry to make station-keeping pass.** The current TCA-16 coordinates are estimated and the repository already identifies 52-52701 Rev F as the preferred independent installation source.

Therefore two next steps can proceed without contaminating each other:

- reconstruct/fit only the early spacecraft/stage-II relative state using source separation evidence and pre-TCA-16 relative-motion observations; and
- continue independent OAMS installation-geometry research, especially 52-52701 Rev F, before interpreting the post-00:30:25 residual as a trajectory-state error.
