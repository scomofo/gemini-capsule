# External power and reverse-current protection

Priority 4 electrical-fidelity implementation, following the platform/indicator
and cabin-evidence work. This is a bounded implementation of ground supply and
protected battery outputs; battery-test loading and breaker trip calibration
remain calibration gaps; the follow-up [battery-test load model](BATTERY_TEST_LOAD.md)
implements the test circuit with explicitly estimated resistance.

## Evidence and behavior

Primary source: [SEDR 300 Volume I](https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf),
Section V, Figure 5-4 (S/C 3 and 4, printed p. 5-6), pp. 5-10–12 and 5-17–18.

| Source-backed behavior | Runtime implementation |
| --- | --- |
| External prelaunch supply conserves spacecraft batteries (5-10). | Opt-in scenario command `ctl.ground.external_power`; supplies Main and Common Control buses while on the pad. Disconnected batteries retain their charge. |
| SQUIB 1/2 UMB selects external supply for the squib buses (5-10, Fig. 5-4). | Each OAMS squib AGE feed requires that switch's UMB detent (0); OFF removes that feed, ON selects the battery. Main BUS-TIE remains an alternate path. |
| Umbilicals disconnect approximately T−2.9 s; launch movement provides a backup (5-11). | External power is available only in `prelaunch` with GET < −2.9 s and no liftoff event. Early injected liftoff immediately removes it. |
| Adapter outputs have reverse-current diodes (5-17, Fig. 5-4). | Ideal-diode active-set solution removes adapter outputs that would absorb current, then recalculates bus voltage and source sharing. |
| Each squib battery feeds Common Control through a protection diode (5-12). | Reverse blocking applies to its Common Control output; no diode is invented on its separate OAMS output. |

Main battery outputs are not assigned invented protection diodes. Reverse current
can still appear in their telemetry, but cannot replenish usable primary-battery
capacity. Reverse-current heating, damage and battery chemistry are not modeled.

## Scenario use and replay

`assets/data/missions/gemini_4/procedures/ground_power.json` is an executable
**synthetic** scenario for the existing ProcedureRunner: enable ground supply,
exercise UMB/OFF/ON, connect a main battery, advance through disconnect and inject
liftoff. It is not a historical crew checklist. The headless procedure suite
loads it automatically. No fictional cockpit switch is added.

The command defaults off, preserving existing battery-only starts and saved
missions. Enable `ctl.ground.external_power` in a prelaunch scenario to opt in.
`elec.external.connected` reports supply availability and `elec.external.amps`
reports combined AGE output current. The command, mission phase, elapsed time
and liftoff history already persist in checkpoints; restoration derives power
availability from those owners without advancing time or charge. Restoring a
pre-disconnect checkpoint intentionally returns to the earlier connected state.

## Analog limits and remaining work

- AGE 29.3 V and 0.01 ohm effective output resistance are explicit tuning values,
  not sourced equipment specifications. AGE output reverse blocking is a
  simulator boundary assumption. Independent AGE outputs use the same tuning;
  tied outputs are counted once per island. Individual connectors, solenoids,
  lanyards and remote arming relays are not simulated.
- Battery resistance, continuous load currents, undervoltage thresholds, diode
  forward drop and discharge curves still require calibration. The solver uses
  independent output-bus approximations for a multi-output squib battery and
  accumulates its current once for charge accounting. Cross-output voltage sag
  coupling remains unresolved. The [current-balance follow-up](ELECTRICAL_CURRENT_BALANCE.md)
  separates demand from delivery at collapse; calibrated brownout behavior is
  still unresolved.
- The manual establishes BT + MAIN TEST current indication (5-18), but the
  reviewed source does not establish the test load resistance. The existing
  [follow-up load model](BATTERY_TEST_LOAD.md) replaces the zero-current placeholder
  with an explicitly estimated shared resistance; no test-load calibration is claimed.
- Nine older generic breaker identities/ratings remain source-pending. Breaker
  opening still gates its configured load. The [synthetic overload follow-up](BREAKER_OVERLOAD_SCENARIOS.md)
  adds opt-in threshold opening and bounded fault loads; historical thermal
  trips and trip curves remain unimplemented. Source-traced logic feeds retain their
  existing behavior.

## Verification

Electrical tests cover conserved charge under AGE, independent UMB selection,
OFF/ON handover, the −2.9 s boundary, flight rejection, diode isolation, network
current balance and non-recharging primary batteries. Runtime replay tests cover
both sides of disconnect, fresh-runtime restoration and early liftoff. Regression
coverage includes adapter separation, platform/indicator behavior, checkpoint
validation, test-script compilation and the data-driven procedure suite.

The broader procedure run also exposed missing platform power in the standalone
`entry_chutes`, `entry_zero_lift_manual` and `retrofire` setups. Each now powers
the platform before selecting PLATFORM mode, as required by the earlier platform
availability implementation.
