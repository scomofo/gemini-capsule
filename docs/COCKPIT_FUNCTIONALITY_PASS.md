# Cockpit functionality pass

This pass connects additional installed controls to simulated outcomes. The
inventory now contains 106 entries: 91 inputs and 15 displays. The follow-on
[oxygen/recovery pass](SC4_OXYGEN_RECOVERY_PASS.md) adds mechanical RECOCK and
connects oxygen routing and recovery actions. A mapped input is
not a claim that its entire historical subsystem is simulated.

The subsequent [adapter isolation pass](SC4_ADAPTER_ISOLATION_PASS.md) connects
SEP OAMS LINES and SEP ELECT to adapter power and aggregate OAMS availability.
The [RCS activation pass](SC4_RCS_ACTIVATION_PASS.md) then makes one-shot
isolation activation a prerequisite for re-entry thruster output.

## Newly connected chains

| Installed control | Action and observable result | Source and model boundary |
|---|---|---|
| Overhead TCA 1–16 breakers | Opening a breaker (lever down) inhibits that OAMS thruster's force, torque, propellant consumption and firing indication. Closing it (lever up) restores availability to existing commands. ACE and direct timeline requests use the same actuator gate. | FAM III Fig. 3-5 sheet 4, p. 3-24 identifies individual heads; existing thruster data supplies TCA identities. Ideal circuit isolation; no thermal trip, amperage, coil current or complete feed-network model. |
| BOOST–INSERT and SEP SPCFT | ARM enables the separate BIA squib and common-control feeds. During normal insertion after SECO, pressing SEP SPCFT with a powered squib path commands booster separation; green follows the separation event with the sensor feed powered. Separation is no longer an automatic phase-entry event. | FAM IV 4-10–12, 4-45–47, 4-53. The procedure calls for about 20 seconds after SECO; this is not implemented as an electrical timer lock. The event is an idealized confirmation, not a simulated two-of-three, two-inch sensor mechanism. The subsequent [abort pass](ABORT_AND_SEQUENCE_FEEDS.md) adds the separate Z70 chain and manual post-cutoff separation. |
| SEQ LIGHTS | DIM/BRIGHT changes illuminated telelight emission while preserving cue colours and printed legends. Loss of MAIN power darkens the lenses without clearing sequence state. | FAM IV 4-44–47. DIM emission is provisionally 25% of BRIGHT. Normal-feed CB6-1 is now mapped by the sequence-feed pass. |
| SEQ LIGHTS TEST | Powered AMBER and RED & GREEN testing remains full bright regardless of DIM. SEP SPCFT is green-only: AMBER adds no light and does not extinguish a valid normal green. | FAM IV Fig. 4-4 and 4-44–47. Test has a separate feed contract, with the normal path now protected by CB6-1; the dedicated test breaker remains unmapped. |
| Event timer controls | Start, stop, reset, count direction and preset work only with MAIN power. Power loss stops the drive; restored power requires a fresh START. Checkpoints preserve pending versus already-consumed button edges. | FAM IV 4-43 establishes MAIN through EVENT TIMER CB8-14. CB8-14 is now an explicit protected feed with live-liftoff start (see CB8_14_TIMER_IMPLEMENTATION.md). Retained setting and fresh-start restoration are explicit model assumptions. Existing buttons/thumbwheels remain presentation proxies. |
| O2 HI RATE / RECOCK | Opens high-rate routing and disconnects the modeled fan; mechanical RECOCK restores routing while its powered contact resets electrical latches. Green follows the post-TR−5 latch. | Follow-on pass: FAM IV Fig. 4-5; VI Fig. 6-8, 6-27–29 and 6-41–43. Nominal demand is modeled; reservoir/pressure physics remain unimplemented. |

The 16 live overhead heads replace their passive counterparts at exactly the
same provisional presentation coordinates. Later passes made seven more heads
and CTR LIGHT live; the remaining 40 lever heads, guard,
rails, group legends and four remaining tethered handles remain passive geometry.
Moving levers with printed TCA numerals below them identify the new controls
(they were round push-pull caps until sheet 4 was reread as lever
switch/breakers); no unsupported current rating is printed. SEDR 300 never gives the ON direction for the overhead; "up relative to the head's own legend = closed/ON" is inferred from the T/M AC head (ON printed above, OFF below) and the side panels' "closed (up) position". Source identity does not promote their dimensional confidence:
the CSV rows remain confidence D / placeholder.

## Using the controls

On desktop, aim at a control and left-click to operate it. The wheel selects
a direction; for an overhead lever switch/breaker, wheel-up puts the lever up
(closed) and wheel-down puts it down (open), relative to its own legend. Hover text retains
the full TCA identity. Fingertip crossing is supported by the existing XR input
path, but this pass has not been validated on headset hardware. Controls lock
above 10× time acceleration.

For insertion, follow the revised launch checklist: arm BOOST–INSERT, wait for
SECO and the approximately 20-second procedural interval, then press SEP SPCFT.
The launch profile is still prescribed rather than a simulated launch-vehicle
engine stack. Existing post-insertion checkpoints start after separation.

## Remaining functional boundaries

| Controls or subsystem | Current behavior and remaining work |
|---|---|
| Main and adapter battery controls, bus ties | Supply topology and estimated loads are modeled. MAIN TEST has voltage but no verified test-load current; SQUIB 1/2 UMB has no external supply model. |
| Nine older generic breakers | Gate configured electrical loads; labels/ratings are source-pending. CbSequencer does not yet gate sequence commands. No automatic thermal trip model. |
| Cabin lighting and UHF | Working binary floodlight and receiver/audio proxies; not the complete historical rheostats or voice-control centre. |
| ACE power, source, ring selection and attitude controls | Existing attitude laws drive actual thrusters. PLATFORM and automatic RE-ENT now require platform power/reference; manual modes remain independent. HORIZ SCAN remains disabled; alignment/drift are not modeled. Section VIII is missing from the supplied manual. |
| Computer mode and START COMP | Powered mode/start state and indication only; no flight-computer programs. |
| ATT IND breaker | Loss holds the checkpointed FDAI sample and shows OFF. Platform-reference loss also invalidates the display; recovery resumes sampling. Servo coast and full retro bias remain unmodeled. |
| IND RETRO ATT | Selection and indication latch; full FDAI retro bias remains incomplete. |
| RCS activation | Opens both rings' modeled one-shot isolation; physical availability and powered green confirmation are separate. Upper ring controls remain ACE enable proxies; individual valve failures and lower ACME selectors remain unmodeled. |
| O2 HI RATE | Valve routing, RECOCK, fan relay logic and nominal demand now work. Pressure, delivered flow, reservoir depletion and automatic low-pressure initiation remain pending. |
| SEP OAMS LINES / SEP ELECT | Accepted events now disconnect adapter battery feeds and aggregate OAMS availability before structural separation. Individual wire/line topology, trapped fluid and partial pyro failures remain unmodeled. |
| SEP ADAPT / retro controls | Existing armed event, configuration/mass change, retrofire and jettison paths work; separation sensing is idealized. |
| Landing controls | Main drogue/parachute/hang paths use simplified recovery dynamics. EMERG now starts its timed pilot/main path; PARA JETT releases carrying/suspension forces. Pilot-only drag and detailed pyrotechnics/disreefing remain pending. |
| ABORT CONTROL | SHUTDOWN and ABORT consequences, independent RCS/Z70 feeds and salvo firing are implemented; validated Titan trajectories, ejection seats and detailed separation physics remain pending. See ABORT_AND_SEQUENCE_FEEDS.md. |
| Remaining overhead, side, centre and pilot equipment | Source-guided appearance; individual controls require transcription and matching subsystem behavior before activation. |

## Compatibility and validation

Mission data version 6 introduced crew-commanded launch separation; version 7
adds the ECS state owner and emergency recovery semantics. Older mission
snapshots are rejected explicitly; shipped
checkpoints are regenerated through the updated procedures. Timer and sequence
button edge histories are optional within the existing checkpoint schema:
when absent, held inputs are synchronized so restore cannot invent another
press. A telelight's saved command, physical cap and release state also restore
together; restoring a held input does not emit a new activation.

Validation covers installed controls through physical interaction, electrical
state, dynamics/mission outcome and checkpoint restore. Geometry probes retain
all existing cabin visibility checks and cover all 106 entries, with only the
two already documented LeftConsole seat-occlusion exceptions. The dense new
breaker targets are checked with actual physics rays from both seated eyes.
Desktop verification is not a Quest performance or hardware-input claim.

See [platform power and attitude indication](PLATFORM_POWER_AND_ATTITUDE.md) for the power dependencies, save/resume contract and fidelity limits.
