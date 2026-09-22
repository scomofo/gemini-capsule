# Platform power and attitude indication

This slice closes the software dependency gap between the existing PLATFORM
power control, ATT IND breaker, guidance references, and FDAI display. It builds
on the abort/sequence-feed implementation; cabin calibration remains the next
product milestone and is not promoted by these changes.

## Behavior

- The existing `platform` electrical load must be powered and a Dynamics attitude
  must be available before guidance publishes a valid platform target or a
  retro-attitude-achieved indication. Missing power/reference clears the target
  and attitude error to `null`, and clears `guid.retro_att_ok` to false.
- ACE PLATFORM and the modeled automatic RE-ENT bank-control capability require
  that reference. Loss inhibits new commands and cancels outstanding ACE valve
  commands, including during checkpoint publication. Physical thruster tail-off
  remains the Dynamics actuator model's responsibility.
- DIRECT, PULSE, RATE CMD, and RE-ENT RATE CMD remain available without platform
  power, subject to their existing ACE power, propulsion, and configuration gates.
- The FDAI consumes `guid.indicator.attitude`, not perfect `guid.att.lvlh` truth.
  Guidance samples attitude at its fixed POWER_GUIDANCE tick only while both the
  platform and ATT IND loads are powered. Either loss holds the last sample and
  exposes the OFF flag through `guid.indicator.valid`.
- Opening ATT IND alone does not disable steering. Restoring power resumes
  sampling/steering on the next fixed tick. No new alignment action is required
  by this simplified model.
- The prelaunch and retro-prep procedures explicitly power PLATFORM and verify
  reference availability. This is simulator procedure coverage, not a claim of
  exact historical checklist order.

## Save/resume

Guidance saves the held quaternion as optional `indicated_attitude` (x/y/z/w).
Malformed, nonfinite, and zero-length samples are rejected before mutation.
Publication does not sample attitude or consume a START edge. Old saves seed the
missing sample once from restored Dynamics attitude; they cannot reconstruct an
unrecorded historical instrument position. Their powered-off state stays invalid.
Sparse snapshots also restore the visible PLATFORM switch and platform/ATT IND
breakers from their command channels.

## Fidelity boundary

The existing electrical load table supplies the power contract. PLATFORM switch
identity, aggregate breaker labels/ratings, load currents and thresholds are
still proxies/estimated values; this change does not invent historical wiring.
The hold-last display and OFF-on-reference-loss behavior are explicit simulator
abstractions, not a validated account of Gemini gyro spin-down, servo coast,
startup alignment, drift or separate AC supplies. The powered reference remains
ideal LVLH/Dynamics attitude. Full retro bias, rate/error needles, HORIZ SCAN,
and onboard computer programs remain separate work.

## Validation

Godot 4.4.1 headless: **101 tests / 2,267 assertions passed**
(65 focused / 1,797 assertions; 36 integration / 470 assertions).
The integration run regenerated all three normal-mission checkpoint fixtures.

Focused coverage includes switch/breaker/main-bus loss, power recovery, independent
ATT IND failure, installed cockpit ball/flag wiring, manual-mode availability,
pending valve cancellation, missing reference, held-display replay into existing
and fresh runtimes, legacy saves, sparse physical controls, and atomic rejection
of invalid samples. Regression runs include attitude/propulsion, checkpoint input
history, cockpit inventory, electrical procedures, retro alignment, re-entry,
and the pad-to-splashdown/checkpoint mission ladder.
