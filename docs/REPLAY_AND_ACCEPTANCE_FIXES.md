# Replay and acceptance corrections — 2026-09-22

This repair follows the assessment of `eda78441f0486b91b3431651eb97f7dcb1099150`.
It corrects reproducible software defects while leaving physical headset
acceptance open for the owner.

## Save/resume

- ACE snapshots now include the previous rate for each axis. That history
  affects sub-step valve cutoff near a rate-command threshold. Previously,
  restoring into an already advanced runtime could change the next thruster
  duty from 0.50 to approximately 0.556 for identical inputs.
- Guidance snapshots include the previous START COMP contact. Pending presses
  survive restore; already-consumed presses do not fire again on power return.
- Guidance publication does not evaluate START or briefly publish an invented
  running indication during restoration.
- The checkpoint validator checks the optional history fields before mutation:
  finite numeric rates for exactly pitch/yaw/roll, and a boolean START history.

Mission data remains version 7. For old saves without this history, ACE uses
the restored current rates as a deterministic no-trend starting point, and
Guidance synchronizes the held START contact. This preserves loadability and
prevents dependence on discarded future state. It cannot reconstruct a previous
step or pending edge that an old save never recorded. New saves retain both.

Liftoff now resets GET before publishing the event, so listeners and checkpoints
record liftoff at GET zero. All three shipped checkpoint fixtures were
regenerated through the mission scenario. Existing user saves keep their
recorded event history; this repair does not rewrite their historical timestamps.

## Menu and headset evidence

- Menu/HIDE dismissal suppresses the palm gesture until the hand turns away.
  The Menu button can explicitly reopen the menu immediately; pinned menus
  still stay open when the palm turns away.
- Recenter evidence compares the tracked eye with the requested height-calibrated
  target. Raw head offset, intentional height and residual error are recorded
  separately. A real calibration error still fails.
- The command-pilot touch target is ACE POWER on the pedestal. MAIN BATT 1
  remains in its source-guided right-seat position. Tests verify that touching
  the battery cannot satisfy the ACE POWER check.
- Acceptance report format 2 includes every S/R/A/C row individually and blank
  build/headset/runtime fields. Automated evidence never fills the human Pass
  column. JSON consumers should use `ace_power` instead of `main_batt_1` and
  use `residual_m` for calibration error.
- HEADSET_RUN and VR_ACCEPTANCE now agree on the control, menu dismissal,
  calibrated eye, and complete row coverage. README's old repository-name and
  missing-screenshot statements were corrected.

## Validation

- Godot 4.4.1: all five new replay/liftoff regressions failed before the repair
  and pass after it. Tests exercise existing and fresh runtime restores,
  consumed and pending inputs, legacy fallback, and event-listener timing.
- Final focused run: **33 tests / 921 assertions passed**, including malformed
  history rejection, menu gesture/button interaction, real Main-scene recorder
  wiring, synthetic XR poses, and compilation of every configured GUT script.
- Mission regression run: **14 tests / 208 assertions passed**, including
  pad-to-splashdown, checkpoint regeneration, resumed entry, launch handoff,
  and replay. The final Guidance publication cleanup was additionally covered
  by the focused restore tests; it does not alter ordinary tick output.
- Python suite: **170 of 171 passed**. The asset-pipeline test fails on
  unavailable Git LFS payloads; the same failure was reproduced on the
  unmodified baseline. No source test was skipped or weakened.

These are software tests using synthetic input. No headset sitting, on-device
Quest run, comfort acceptance, or historical geometry promotion is claimed.

Subsequent feature work is documented separately: the
[CB8-14 timer implementation](CB8_14_TIMER_IMPLEMENTATION.md) provides the
dedicated feed and live-liftoff start, and the
[abort and sequence-feed pass](ABORT_AND_SEQUENCE_FEEDS.md) implements functional
shutdown/abort and 19 protected sequence paths. Those notes record their own
validation and remaining fidelity limits; the repair test counts above apply
to the original repair revision.
