# Electrical demand and delivered current

Priority 4 follow-up to the battery-test and synthetic overload implementations.
Previously bus amperage reported requested load current even with no connected
source, and could exceed the current available from a collapsed source network.
Protection also ignored every zero-voltage bus, including a source delivering
fault current into an overload.

## Implemented accounting

- `elec.bus.<bus>.amps` and the bus ammeter now report delivered current.
  An unpowered, source-disconnected bus reads zero amps.
- `elec.bus.<bus>.demand_amps` preserves requested demand. For tied buses,
  both totals appear once on the existing island-root bus; other members read
  zero current totals. These remain island totals, not individual feeder meters.
- `elec.load.<id>.amps` reports allocated delivered current;
  `.demand_amps` reports the requested current after switch/breaker/inhibit gates.
- When the Thevenin solution has positive voltage, delivered current satisfies
  demand. When voltage clamps at zero, the solver sums available net source
  current and scales branch delivery proportionally to demand. No sources means
  zero delivery. Signed battery currents retain the existing reverse-current
  rules. Source/branch current balance and battery discharge remain consistent.
- Opt-in synthetic protection compares delivered branch current to its rating,
  including at zero bus voltage. Excess demand alone cannot trigger a breaker
  when actual allocated current is below its rating. Opening an overloaded
  branch can restore the other loads' bus voltage within the same tick.

Current at zero voltage is not evidence that a device operates: load `powered`
still requires the existing minimum bus voltage. Battery charge accounting uses
source current for the elapsed step, then any trip is recalculated without a
second charge decrement. The update adds only derived telemetry, no save fields.

## Model boundary

This is current conservation within the existing simplified model, not new
historical calibration. Proportional allocation at collapse is an explicit
simulator approximation; real electronics may shut down, fold back or oscillate.
No short impedance, constant-power converter, arc, wiring heat, physical current
limiter or battery-damage behavior is inferred. Multi-output battery voltage-sag
coupling is implemented in the [shared-source follow-up](SHARED_SQUIB_SOURCE_MODEL.md).
Actual breaker identities/ratings/trip curves and battery-test/source/load
calibration remain open. Synthetic protection remains disabled by default.

Checks cover disconnected meters, demand/delivery separation, zero-voltage source
and branch current balance, discharge, collapse trip/recovery, insufficient
current to trip, tied-bus counting, and the existing electrical/checkpoint/
platform/cockpit overload regressions.
