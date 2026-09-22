# Shared squib-battery voltage sag

Priority 4 circuit-model follow-up. Squib batteries 1 and 2 each have one internal
resistance and one terminal voltage, shared by their OAMS and protected Common
Control outputs. The previous per-island solve duplicated the source resistance
and failed to transmit load-induced sag from one output to the other.

## Circuit and solver

The existing source topology is based on SEDR 300 Vol I Fig. 5-4 (S/C 3/4) and
Section V p. 5-12: each of these batteries feeds its OAMS squib bus and feeds
Common Control through a protection diode. The new solver preserves that topology
with ideal zero-drop diodes and the existing estimated battery resistances.

`electrical_network.gd` identifies the unprotected source terminal and replaces
its duplicate protected source with a diode connection into Common Control.
It enumerates the possible states of the two distinct diode paths (at most four),
solves each connected group as parallel physical sources, and accepts a state
only when conducting paths carry nonnegative forward current and blocked paths
have no forward voltage. Tied parallel paths are coalesced, so individual ideal
wire currents need not be invented. Each physical battery is counted once.

This is scoped to the configured S/C-4 star topology, not a general-purpose circuit
solver. A future topology with additional destinations or diode loops needs a new
solver contract. `elec.network.valid` reports whether a consistent state was found;
no valid state produces an error and zero network delivery rather than silently
publishing a contradictory solution. Numerical tolerance is 1e-8, not a physical
diode drop. State selection is recomputed from inputs, with no iteration history
or added checkpoint state.

With only squib battery 1 active, a 10 A synthetic OAMS load plus the 0.5 A Common
Control load produces 10.5 A battery current and 28.46 V on both outputs using the
estimated 29.3 V / 0.08 ohm parameters. Enabling a separate healthy squib battery
3 can support Common Control at 29.26 V while battery 1 remains at 28.5 V under its
10 A load: its Common Control diode blocks reverse feed into the loaded output.
Opening that OAMS load removes its contribution to shared sag.

## Preserved behavior and limits

Crew source switching, adapter reverse protection, independent AGE outputs,
bus ties, MAIN TEST loading, synthetic breaker opening, charge accounting and
checkpoint schema retain their roles. An AGE output is still an independently
modeled regulator for each original island, aggregated in external-current
telemetry; coupled diode groups do not invent shared AGE source impedance.
Current demand versus delivery and the proportional collapse approximation from
`ELECTRICAL_CURRENT_BALANCE.md` remain in force. Battery charge is decremented once
from total source current. Source `.volts` retains its existing open-circuit
meaning; bus voltages reflect loaded terminal voltage.

This closes the duplicated-source/shared-sag implementation gap. It does not
calibrate resistance, diode forward drop, load currents, battery discharge curves,
empty-cell electrochemistry or fault energy. Empty batteries contribute no source
current, but retain crew-selected terminal/diode paths so another supply can feed
Common Control through a bus tie. OFF still removes the selected path. The solver
prefers blocked zero-current diodes to avoid assigning cathode voltage to a
floating, depleted terminal. Checkpoints reject charge outside 0..rated capacity
before changing live state. Historical breaker ratings
and thermal curves, battery-test resistance and broader analog calibration remain
priority 4 source/physics work. Headset acceptance remains separate.

Validation includes analytical shared-load voltage/current, reverse blocking,
load removal, both bus ties, current-limited collapse, all 32 source/tie switch
combinations, and existing electrical, checkpoint, platform and cockpit overload
regressions. Mission procedures exercise the replacement solver through actual
crew controls.
