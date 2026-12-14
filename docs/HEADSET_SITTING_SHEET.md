# Headset sitting: one-page run sheet

A condensed companion to [HEADSET_RUN.md](HEADSET_RUN.md) and
[VR_ACCEPTANCE.md](VR_ACCEPTANCE.md). Those two stay authoritative; this
sheet only orders the work and lists what to capture so a single sitting
closes as many rows as possible. It records nothing by itself: the gate is
passed only when the tester's filled acceptance record is pasted on #49.

## Before the sitting

- [ ] `python3 tools/preflight.py` passes (Godot 4.4.1, Git LFS materialised, tests).
- [ ] Note the commit: `git rev-parse --short HEAD`. It goes at the top of the record.
- [ ] Export the *PC VR (Windows)* or *(Linux)* preset, or confirm the editor runs the project.
- [ ] Headset side: VIVE Hub + SteamVR installed, SteamVR set as the OpenXR runtime,
      USB-C cable connected (preferred for the frame-pacing rows), controllers charged.
- [ ] Decide the seated chair. Keep it the same for the whole sitting.
- [ ] Optional second tester of a materially different seated height (VR_ACCEPTANCE
      "Recenter and body-size checks" asks for two heights when possible).

## Time budget (~45 min including setup)

| Min | Block | Rows |
|---|---|---|
| 0-5 | Launch, confirm console prints `OpenXR initialised` and `session begun (N Hz)` | S1, S2 |
| 5-10 | Recentre, eye-height offset, wrist menu, palm gesture | S3, S6 |
| 10-18 | Stand and sit without recentering. Check the fixed cabin, panel reach, pilot-side plates, windows and clipping | R1–R4, S4 |
| 18-22 | OAMS CONTROL POWER **ATT → OFF → ATT** by controller tip. Set PLATFORM to **SEF**, check the FDAI OFF flag clears, test RATE CMD pitch and roll | A1–A4 |
| 22-28 | SUIT FANS 1, ATT CONTROL rotary, console stick, then left T-handle with OAMS CONTROL POWER at **MANUVR & ATT**. Restore **ATT**. Record touch, grab and detent pulses | A5–A9 |
| 28-40 | Comfort: vignette, horizon aid, >10x lock, 10 min coast at 1x | C1-C5 |
| 40-45 | Open and close the overlay, remove and replace the headset, check focus recovery and end the session through the runtime | S5 |

Do the coast (C5) while filling in notes for earlier rows; it costs no extra time.

## Capture checklist

- [ ] Two seat-view captures: panels forward, and window with Earth limb (headset photo is acceptable).
- [ ] Headset, controllers, runtime, requested refresh rate, Godot version, date, commit.
- [ ] Palm gesture on controllers and, if available, separate results for tracked palm, touch, pinch, twist and fist grabs.
- [ ] Worst frame-pacing scene or control cluster, and whether a hitch changed a control state.
- [ ] Any control needing repeated leaning, wrist contortion or panel penetration (treat as a geometry bug).
- [ ] Which haptic kinds were felt (touch, grab, detent) and whether the strength was comfortable (A9).
- [ ] Discomfort recorded separately for world motion, frame pacing, latency, peripheral effects, reach.
- [ ] Retrieve `user://vr_acceptance/<utc>.md` and `.json`. Check S4 for focused XR, only `SITTING` and no origin drift.
- [ ] Check S5 for `session_stopping_seen` after XR startup. Wrist **QUIT** twice or a window close can write a record without a confirmed session stop.

## After the sitting

1. Copy the `.md` and `.json` off the machine (paths in HEADSET_RUN.md "Get the record").
2. Add the header and judge every row from the observations. Repeat missing checks before claiming a pass.
3. Paste the record as a comment on #49.
4. File each failed row as its own issue.
5. Close the M1B hardware gate only after a completed passing record is posted.

## Known limits to state up front

- Optical hand-tracking actuation is not covered by the recorder's objective rows; note hand results separately.
- Standalone XR Elite is v1.5, not this gate.
- Desktop runs cannot establish headset acceptance, including S4, S5 and frame pacing.
- Passing this sitting does not close M1C: cabin dimensions are still estimated (see
  [M1C_NEXT_STEPS.md](M1C_NEXT_STEPS.md)). Reach rows R1-R3 are therefore judged against the
  current estimated geometry; record any exception rather than adjusting the cabin to fit.
