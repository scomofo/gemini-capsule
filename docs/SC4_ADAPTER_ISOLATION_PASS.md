# SC-4 adapter interface isolation

SEP OAMS LINES and SEP ELECT now affect the modeled adapter services before
SEP ADAPT removes the equipment section. All 106 cockpit entries retain their
existing positions and interaction types.

## Source and behavior

SEDR 300 Vol I, IV 4-18 and 4-55 describes the normal sequence. SEP OAMS LINES
fires the propellant-line guillotine and pyro switches that open the powered
wires across Z70. SEP ELECT fires the remaining wire guillotines. SEP ADAPT
cuts the structural attachment. IV 4-38–40 describes the related abort sequence;
this pass does not implement abort initiation or salvo retrofire.

| Accepted crew action | Modeled consequence |
|---|---|
| SEP OAMS LINES | Adapter power interface opens and aggregate OAMS command/supply availability ends. The separate upper-wire event and structural attachment are retained. |
| SEP ELECT | Adapter electrical interface opens, even without a preceding SEP OAMS LINES event. No propellant-line event or structural separation is invented. |
| SEP ADAPT | Existing structural/configuration change removes equipment-section mass and retains loss of adapter services. |

The existing RETRO PWR/Common Control/squib feed acceptance rules still apply.
TR−30 is a crew cue rather than a new timer interlock. The mission sequencer
owns the permanent events; current switch positions and lamp power do not
undo a pyrotechnic action.

## Electrical and propulsion consequences

All six SC-4 adapter batteries stop supplying cabin buses when either interface
cut has fired. Their charge and internal open-circuit voltage remain in the
state, but their current becomes zero. Following SEP ELECT or structural
separation, the cabin meter reads zero on the adapter positions because the
wiring is unavailable. Between SEP OAMS LINES and SEP ELECT the existing
open-circuit voltage display is retained: the individual sensing path through
the hot-wire pyro switches is not resolved, and this is a model assumption.
Main and squib batteries remain usable. Operating an adapter switch, bus tie
or OAMS breaker cannot reconnect the severed interface.

ACE discards queued OAMS pulses and stops issuing new OAMS requests. Dynamics
also enforces the cut at the actuator, so direct command writers and old saved
valve levels cannot bypass it. Force, torque, fuel use, valve levels and firing
indications stop on the event's integration step. RCS and retro availability
remain governed by their existing controls and carried configuration.

The OAMS implementation uses an **aggregate interface abstraction**. This is
not a transcription of every engine's individual feed, wire bundle or residual
line volume. Closing the modeled interface immediately removes modeled thrust;
sub-step residual chamber blowdown, trapped propellant, partial pyro failures
and individual cable continuity are not simulated. The existing regulator
pressure channel remains tank pressure, not proof of connected engine supply.
The subsequent [RCS activation pass](SC4_RCS_ACTIVATION_PASS.md) gates both
rings on one-shot isolation. Individual RCS hardware remains incomplete.

Electrical event callbacks re-solve at zero elapsed time, so a separation event
or checkpoint restore cannot consume extra battery charge. New telemetry is
`elec.adapter.interface_connected` and `prop.<system>.available`; the latter
means carried and interface-connected, not a fuel/pressure guarantee.

## State and verification

Mission data remains version 7: this change consumes separation history already
required and saved by that format, with no new required owner fields. Older v7
snapshots are accepted and have availability recomputed from their event history.
Snapshots from before an event remain replayable. Regenerating the three shipped
checkpoints through the full mission produces identical files; the existing
normal procedure already transfers away from adapter power before separation.
Entry-to-splashdown replay still matches within its existing tolerances.

Integrated tests operate the actual installed controls and cover acceptance
power/arm rules, pending versus consumed commands, all sixteen OAMS actuators,
ACE and direct requests, all six adapter batteries, metering, preserved adapter
mass, retained RCS/retro availability, irreversible cuts and sparse checkpoint
restoration. Existing attitude-control, propulsion, electrical, sequence and
checkpoint regressions remain part of validation. No new geometry or headset
acceptance is claimed.

Godot 4.4.1 validation: 105 focused tests / 2,225 assertions; 13 attitude-control
tests / 91 assertions; and 5 full-mission/reference tests / 165 assertions pass.
After refining the distinction between hot-wire opening and upper-wire cutting,
the eight new isolation tests pass again with 155 assertions. The 23 focused
Python datum/provenance/preflight checks also pass.
