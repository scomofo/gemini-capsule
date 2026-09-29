# Headset sitting: one-page run sheet

A condensed companion to [HEADSET_RUN.md](HEADSET_RUN.md) and
[VR_ACCEPTANCE.md](VR_ACCEPTANCE.md). Those two stay authoritative; this
sheet only orders the work and lists what to capture so a single sitting
closes as many rows as possible. It records nothing by itself: the gate is
passed only when the tester's filled acceptance record is pasted on #49.

## Day before (desktop, ~15 min)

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
| 10-18 | Reach and cabin: panels, unreachable pilot-side plates, windows, clipping | R1-R4, S4 |
| 18-28 | Actuation: ACE POWER, RATE CMD pitch/roll, SUIT FANS lever, rotary, hand controller, T-handle, haptics | A1-A9 |
| 28-40 | Comfort: vignette, horizon aid, >10x lock, 10 min coast at 1x | C1-C5 |
| 40-45 | Overlay open/close, headset removal and replace, quit via wrist menu (twice) | S5 |

Do the coast (C5) while filling in notes for earlier rows; it costs no extra time.

## Capture checklist

- [ ] Two seat-view captures: panels forward, and window with Earth limb (headset photo is acceptable).
- [ ] Headset, controllers, runtime, requested refresh rate, Godot version, date, commit.
- [ ] Palm gesture on controllers: works / does not. Same on a bare tracked hand, if tried.
- [ ] Worst frame-pacing scene or control cluster, and whether a hitch changed a control state.
- [ ] Any control needing repeated leaning, wrist contortion or panel penetration (treat as a geometry bug).
- [ ] Which haptic kinds were felt (touch, grab, detent) and whether the strength was comfortable (A9).
- [ ] Discomfort recorded separately for world motion, frame pacing, latency, peripheral effects, reach.
- [ ] Quit with the wrist menu's QUIT (twice) so the recorder writes `user://vr_acceptance/<utc>.md` and `.json`.

## After the sitting

1. Copy the `.md` and `.json` off the machine (paths in HEADSET_RUN.md "Get the record").
2. Fill every `tester` row Pass/Fail and add the header lines.
3. Paste the record as a comment on #49.
4. File each Fail row as its own issue, not as a footnote.
5. Tick the M1B hardware debt in the ROADMAP gate ledger only once the record is posted.

## Known limits to state up front

- Optical hand-tracking actuation is not covered by the recorder's objective rows; note hand results separately.
- Standalone XR Elite is v1.5, not this gate.
- A desktop run cannot pass S5 or the frame-pacing rows.
- Passing this sitting does not close M1C: cabin dimensions are still estimated (see
  [M1C_NEXT_STEPS.md](M1C_NEXT_STEPS.md)). Reach rows R1-R3 are therefore judged against the
  current estimated geometry; record any exception rather than adjusting the cabin to fit.
