# SC-4 RCS isolation activation

The installed RCS telelight now opens the modeled pressure, fuel and oxidizer
isolation paths for both re-entry-control rings. Before activation, neither
ACE nor a direct thruster request can produce RCS force, torque or fuel use.
Fresh launch and direct-orbit runtimes start unactivated. The control inventory
and geometry remain unchanged at 106 entries.

## Physical activation and confirmation

SEDR 300 Vol I Fig. 4-5 (IV 4-14 / PDF 87) and IV 4-16 (PDF 89) show four
firing relays and a separate K11-5 latching auxiliary relay. XI 11-67/11-69
(PDF 458/460) describes the normally closed one-shot isolation valves.

| Condition | Physical isolation | Green confirmation latch |
|---|---|---|
| RCS contact held, RETRO PWR armed, either modeled retro squib feed powered | Opens both rings | Sets only if Common Control is also powered |
| Common Control absent during an otherwise powered press | Opens both rings | Remains unset |
| Required power/arm returns while the button remains held | Activation can occur | Sets when its required feeds are present |
| Common Control returns after the button was released | Remains open | Does not set until another powered press |
| RETRO PWR or electrical power removed after successful activation | Remains open | An already-set K11-5 latch remains set |

TR−5 supplies the normal amber cue; it does not gate the firing circuit. MAIN
and SEQ LIGHTS still govern visible lamp emission. Green records the auxiliary
relay latch, not measured successful opening of every physical valve.

The model accepts either redundant squib feed for both rings. The prose and
coil wiring identify K11-7/8 with bus 1 and K11-9/10 with bus 2, but the lower
ignition rail in Fig. 4-5 is also printed RETRO BUS #1. This discrepancy is
recorded explicitly; either-feed operation is the bounded redundancy
interpretation. The individual ACME CNTL breaker is not mapped; Common Control
remains the modeled confirmation-feed boundary.

## Control and model limits

Sheet 3 (III 3-23 / PDF 65) distinguishes upper PROPELLANT A/B ON/OFF controls
from lower CONTROL POWER A/B ACME/OFF/DIRECT selectors. The existing
`ctl.prop.rcs_a/b` controls remain ACE ring-enable proxies. This pass does not
invent a reversible valve model for the upper switches or claim they are the
lower ACME selectors. Ring OFF does not reverse spent isolation pyros.

`SequenceControl.rcs_isolation_open` owns physical activation;
`latched.rcs` owns K11-5 confirmation. `seq.rcs_activated` now reports the
physical state. ACE discards pulses queued against unopened isolation, and
Dynamics independently blocks all sixteen RCS actuators and clears stale valve
levels. Existing OAMS behavior is unaffected by RCS activation.

All three isolation packages in each ring open ideally within the accepted
simulation step. Individual squib failures, pressure-rise transients, exact
pyro delays and valve-position sensors are not modeled. The separate abort
activation path remains pending with the abort dynamics work.

## Procedures and saved state

The four retro/entry procedures now arm RETRO PWR and press the actual RCS
control before requesting RCS-based attitude alignment. Their previous order
could align the vehicle with an unactivated system. Retro-rocket squib arming
remains a separate later step. No procedure writes system truth directly.

Mission data remains version 7. New saves retain a separately validated
optional `rcs_isolation_open` boolean. Older v7 saves infer physical activation
from their existing `latched.rcs` value; no activation is invented when both
are absent or false. Saves made under the older permissive actuator model now
obey their saved activation state.

Restore first reloads owner state, then publishes SequenceControl and ACE,
then reconciles Dynamics availability without advancing time or fuel. This
preserves valid active RCS valve levels and pending pulses while clearing
stale state behind unopened isolation. It also republishes firing indicators
immediately, without stepping the saved valve transient. The three shipped checkpoints are
regenerated through the corrected mission procedure and entry replay.

Validation includes actual installed controls, separate squib/Common Control
supplies, held-contact restoration, both rings, direct actuator requests,
physical-versus-indicated state, legacy saves and active checkpoint replay.
Standalone physics tests explicitly initialize activated test fixtures;
production runtime defaults remain unactivated. Desktop tests do not establish
headset acceptance or new historical flight-law fidelity.

The local validation runs pass:

- 12 new RCS tests / 455 assertions, including immediate restored indications.
- 105 focused regression tests / 2,230 assertions.
- 50 propulsion, attitude, breaker, adapter, retrofire and manual-entry tests /
  420 assertions (some overlap with the focused regression run).
- 5 data-procedure tests / 22 assertions, executing all nine procedures.
- 5 full-mission/reference tests / 167 assertions, including checkpoint
  regeneration and resumed entry through splashdown.
- 23 Python datum/provenance/preflight checks.
