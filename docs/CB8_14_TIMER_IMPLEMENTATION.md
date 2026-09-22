# CB8-14 event timer implementation

## Source and scope

SEDR 300 Volume I, Section IV, printed page 4-43, “EVENT TIMER Circuit
Breaker” identifies Main Bus -> CB8-14 -> event timer and K3-11 contact B.
The liftoff signal closes the contact and starts counting time since liftoff.
The local source is `reference/FAM/SEDR300-VOL1.pdf`; the public scan is
https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf.
This is qualitative functional evidence for the Gemini sequence system,
not a calibrated timer motor or relay model.

## Implemented path

- `electrical.json` declares a dedicated logical feed through CB8-14.
  Electrical publishes its powered state and voltage; the untraced INSTR
  breaker is independent. No additional current or breaker rating is invented.
- The cockpit exposes `CbEventTimer`, and the timer display uses that feed.
  The breaker location remains an estimated placement in the existing fixture;
  the control's rating is unknown (`rated_amps=0`).
- Both runtime construction paths connect newly fired liftoff events to the
  timer. The callback resolves live electrical contacts without advancing
  charge, resets the counter to zero, and starts count-up.
- An open CB8-14 or dead main bus prevents automatic start. Opening the
  breaker stops the drive and retains the reading. Manual START, STOP,
  RESET and preset/countdown controls remain structural proxies.
- A new optional boolean `liftoff_count_up` preserves the automatic count
  direction across checkpoints. Older v7 saves default to their existing
  manual direction, without reconstructing missing timer history. Malformed
  values are rejected before any runtime mutation. Sparse checkpoints keep
  the installed breaker handle aligned with the saved command.

## Explicit model boundaries

The runtime represents the liftoff contact as a one-shot signal, not a
persistent electrical relay simulation. Missed liftoff while unpowered is
not replayed when power returns; restored/direct-start historical event flags
also do not start the timer. Contact dwell, delayed-power pickup, and detailed
relay recovery remain unmodelled. Zeroing on liftoff and retaining the value
on power loss are explicit idealizations. Manual START or RESET returns to
the selected structural UP/DOWN mode. The existing digital display blanks
when its feed is lost; physical mechanical numeral visibility is not modelled.

## Remaining systems work

This closes the bounded CB8-14 feed and live-liftoff path. It does not close:

1. ABORT CONTROL: SHUTDOWN must interrupt the active launch engine and leave
   the scripted nominal ascent. ABORT must implement source-backed separation,
   RCS activation and simultaneous retrofire, with checkpointable flight state.
2. Broader electrical topology: BIA, boost-cutoff, retro, landing and oxygen
   circuits still need individual documented breaker/contact paths. Generic
   bus checks are not evidence that those paths have been implemented.
3. Hardware acceptance, cabin placement calibration, relay timing and
   component-level electrical fidelity.

The abort source starting points are SEDR 300 IV 4-43 (BOOST CUTOFF feeds),
IV 4-52 (handle semantics) and the mode-specific sequences/figures. These
must be traced through dynamics and pyro paths before claiming completion.

## Automated validation

Godot 4.4.1 headless: 65 tests / 1,777 assertions passed across timer power,
cockpit layout, checkpoint input history/validation, test-script compilation,
electrical procedures, tick ordering, and launch/checkpoint scenarios.
Coverage includes powered and inhibited liftoff, dedicated breaker isolation,
manual controls, count-up despite the structural DOWN selector, both runtime
construction paths, sparse physical-control restore, legacy saves, malformed
optional state, replay, duplicate events, and display feed wiring.
This is automated software evidence; no headset or relay hardware was tested.
