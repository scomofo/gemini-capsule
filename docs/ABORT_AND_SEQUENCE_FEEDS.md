# SC-4 abort consequences and sequence feeds

## Runtime behavior

SHUTDOWN has a maintained contact through either protected BIA common-control
path. It latches engine cutoff, stops scripted ascent at the current state,
and enters `launch_shutdown`; returning the handle to NORMAL cannot relight
the engine or restart the nominal BECO/SECO schedule. The existing spacecraft
propagator then coasts that state. Mode III may proceed by crew SEP SPCFT and
the normal retrograde controls, without teleporting to the mission's insertion
orbit or time.

The handle-driven flight branch is supported during launch, crew-shutdown
coast and unseparated insertion. ABORT is a separate maintained BIA squib contact. On SC-4, K3-38/K3-88 bypass
RETRO PWR to arm the retro squib/common-control buses; they do not arm LANDING.
The implemented chain is:

1. Powered RCS control opens both rings' isolation packages.
2. The RCS interlock and a protected retro-sequence feed permit Z70 separation:
   OAMS lines, electrical interfaces, and equipment adapter are disconnected.
   This does not report the normal Z13 `sep_booster` event.
3. The protected AUTO common-control feed commands salvo firing. Each motor
   still requires its own RETRO SQUIB ARM switch and a live retro squib supply.
   With all four armed, all four ignition timestamps match. A SAFE motor is
   not ignited by the old nominal staggered schedule.
4. Actual motor forces and mass flow enter Dynamics. Crew JETT RETRO leads to
   the existing re-entry/recovery path. It remains a manual action, with the
   modeled 45-second cue or the documented 7-second mode I-II interval when
   abort was initiated at 15,000–25,000 ft. LANDING still requires its own ARM.

Partial failures stay partial: loss of boost-cutoff feeds does not disable an
independent abort squib command; lost RCS feeds block the separation interlock;
lost retro-sequence feeds can leave RCS activated without separating; lost
AUTO/common-control power can leave the spacecraft separated without retrofire.
Restoring a maintained abort contact's supply can continue the sequence.
Normal momentary controls retain their existing fresh-edge requirement.

## Source-to-runtime mapping

Primary source: `reference/FAM/SEDR300-VOL1.pdf`, SEDR 300 Volume I, SC-4.
Public scan: https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf.
Abort topology is Fig. 4-10, printed p. 4-35, with descriptions pp. 4-36–41;
handle semantics are p. 4-52. Fig. 4-5 pp. 4-14–15 distinguishes SC-3/4 oxygen
logic from the later SC-7 circuit. Breaker numbers were checked against page
images: notably the OCR text's “CB4-B” is **CB4-3**, not CB4-8.

`sequence_feeds.json` holds the traceable topology; `sequence_feeds.gd` evaluates
live bus, ARM, and breaker state. Electrical and SequenceControl publish the
same feed truth. Normal lamps use CB6-1; lamp-test power retains the prior
separate Main Bus proxy (its dedicated breaker is not implemented here).

| Feed | Source bus | ARM contact | Breaker/designation | Source locator |
|---|---|---|---|---|
| `boost_cutoff_1` | common_control | bia | CB3-8 | SEDR 300 Vol I IV 4-43 |
| `boost_cutoff_2` | common_control | bia | CB3-21 | SEDR 300 Vol I IV 4-43 |
| `boost_insert_1` | oams_squib_1 | bia | CB3-1 | SEDR 300 Vol I IV 4-45 |
| `boost_insert_2` | oams_squib_2 | bia | CB3-11 | SEDR 300 Vol I IV 4-46 |
| `retro_seq_1` | oams_squib_1 | retro | CB4-3 | SEDR 300 Vol I IV 4-46 |
| `retro_seq_2` | oams_squib_2 | retro | CB4-28 | SEDR 300 Vol I IV 4-46 |
| `retro_auto` | common_control | retro | CB4-1 | SEDR 300 Vol I IV 4-43 |
| `retro_man` | common_control | retro | CB4-2 | SEDR 300 Vol I IV 4-43 |
| `tr5` | common_control | none | CB8-16 | SEDR 300 Vol I IV 4-44 |
| `seq_lights` | main | none | CB6-1 | SEDR 300 Vol I IV 4-44 |
| `seq_lights_control` | common_control | none | CB1-13 | SEDR 300 Vol I IV 4-44 |
| `para_control` | common_control | landing | CB5-80 | SEDR 300 Vol I IV 4-45 |
| `att_ind_retro` | common_control | retro | CB12-7 | SEDR 300 Vol I IV 4-45 |
| `landing_seq_1` | oams_squib_1 | landing | CB5-2 | SEDR 300 Vol I IV 4-46 |
| `landing_seq_2` | oams_squib_2 | landing | CB5-33 | SEDR 300 Vol I IV 4-46 |
| `o2_hi_rate` | common_control | none | O2 HI RATE | SEDR 300 Vol I IV Fig 4-5 pp4-14..15 (SC-3/4 circuit) |
| `rcs_squib_1` | oams_squib_1 | retro | RCS SQUIB 1 | SEDR 300 Vol I IV Fig 4-5 pp4-14..15 (SC-3/4 circuit) |
| `rcs_squib_2` | oams_squib_2 | retro | RCS SQUIB 2 | SEDR 300 Vol I IV Fig 4-5 pp4-14..15 (SC-3/4 circuit) |
| `acme_control` | common_control | none | ACME CNTL | SEDR 300 Vol I IV Fig 4-5 pp4-14..15 (SC-3/4 circuit) |

The four Fig. 4-5 feeds are identified by their printed circuit names, without
inventing breaker numbers. Opening O2 HI RATE blocks electrical selection/reset
while mechanical RECOCK still works; CB8-16 separately controls TR-5 transfer.
Opening RCS control feeds blocks activation without undoing already fired pyros.
ACME CNTL supplies the confirmation latch. CB1-13 supplies BTRY PWR green; main
battery switch position alone no longer invents confirmation without its source.
CB5-80 and CB6-1 govern barostat indication, while the landing squib feeds govern
crew chute commands. Common Control is not an invented series interlock in
squib-only separation or landing commands.

## Cockpit, persistence, and compatibility

Nineteen live breakers (`CbSeqFeed1`–`CbSeqFeed19`) expose the mapped feeds.
Their placement remains estimated in the structural panel fixture. Unknown
ratings remain zero/unprinted; this is not a thermal breaker-trip model.
Both runtime construction paths use these owners. Sparse/older v7 checkpoints
restore absent breakers closed and synchronize installed handles with saved
command values. Abort commands, accepted one-shot events, motor ignition GETs,
and the 7/45-second jettison interval survive save/load. Optional interval values
are validated before mutation. Old saves do not synthesize an earlier abort.

## Fidelity boundaries

This is a functional abort simulation, not a validated Titan abort trajectory.
The launch profile remains prescribed until cutoff/separation. The post-cutoff
attached-vehicle coast uses spacecraft-only mass and the existing propagator:
Titan mass, attached-stack aerodynamics, engine tail-off, separation impulse,
collision/clearance and ejection-seat abort mode I are not modeled. Aerodynamics
of the attached retro module are also not calibrated. No altitude gate is
invented for handle actuation; the low-altitude jettison distinction changes
only the documented procedure timing.

Relay operation and successful Z70 pyros are idealized; individual downstream
fuses, thermal/current transients, sensor voting/delays and wiring failures
inside that chain are not represented. The handle's SHUTDOWN contact is
modeled as maintained through the ABORT detent. Nominal existing motor data
supplies salvo thrust/burns, not a new abort-specific thrust calibration.
Computer re-entry-program loading is not implemented. The older aggregate
ACE/computer/platform/fan load breakers remain explicitly untraced; this work
maps the sequence circuits above, not every wire in the spacecraft.

Physical headset acceptance and historically calibrated cabin placement remain
separate gates.

## Validation

Godot 4.4.1 headless: **133 tests / 3,334 assertions passed**.

- Focused suite: 97 tests / 2,944 assertions, including 18 new abort/feed
  tests plus launch separation, cockpit contracts, checkpoint validation,
  script compilation, RCS, indication, oxygen and recovery regressions.
- Integration suite: 36 tests / 390 assertions covering electrical and
  oxygen procedures, the normal pad-to-splashdown scenario and resumed entry,
  launch/checkpoint continuity, nominal/automatic retrofire, and mid-burn
  restore. The three normal-mission checkpoint fixtures were regenerated.
- Tests distinguish the 7-second and 45-second manual jettison cases, partial
  power failures, individual motor SAFE states, both redundant shutdown feeds,
  actual thrust/propellant effects, pending commands, fresh-runtime replay,
  installed breaker operation and sparse control restore.
- Export presets already include JSON/CSV data, including the new feed table.
  Whitespace validation passes. Full CI and headset acceptance are separate
  from these local results; no hardware or historical abort-flight validation
  is claimed.
