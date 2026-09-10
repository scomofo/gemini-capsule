# Headset run guide (issue #49)

How to run the headset gate in `VR_ACCEPTANCE.md` and get a record you can
paste into the issue. One sitting, roughly twenty minutes.

## Before you sit down

- Godot **4.4.1** standard build, the same zip CI downloads.
- An OpenXR runtime set as the system default:
  - **HTC Vive XR Elite (the primary headset)**: install VIVE Hub on the
    PC and SteamVR. Connect the headset by USB-C cable (preferred for the
    frame-pacing rows) or Wi-Fi streaming, start streaming from the
    headset's VIVE Hub app, and set SteamVR as the OpenXR runtime
    (*SteamVR → Settings → Developer → Set SteamVR as OpenXR runtime*).
    Godot then sees the Vive Focus 3 controller profile, which the action
    map binds: Y or B recentres, thumbsticks fly, the left Menu button
    opens the wrist menu.
  - **Quest 2/3/Pro via Link or Air Link**: Meta Quest Link app installed,
    headset connected, and in the Link app *Settings → General → OpenXR
    Runtime → Set Meta Quest Link as active*.
  - **Any other SteamVR headset**: SteamVR installed and set as the OpenXR
    runtime as above.
- Sit in the chair you will test in. The rig is seated (`LOCAL` reference
  space); recentering puts your head on the command pilot's design eye.

## Run it

From the editor: open the project, press Play. The console prints
`Main: OpenXR initialised` and then `Main: OpenXR session begun (90 Hz)`
(or your headset's refresh). If it prints `no OpenXR runtime, using
desktop rig` the runtime is not active, see above.

Or export with the *PC VR (Windows)* / *PC VR (Linux)* preset and run
the executable.

The mission starts in orbit coast with the spacecraft powered (batteries,
cabin lights, ACE, RATE CMD) so the panels are lit and the controls
respond immediately.

## Controls in the headset

| Input | Action |
|---|---|
| B or Y on either controller | Recentre on the design eye |
| Left Menu button | Wrist menu on/off (also opens when the left palm faces you) |
| Fingertip (the small box at the controller tip) crossing a switch lever | Flip the switch; hover does nothing |
| Right thumbstick | Attitude hand controller pitch (forward = nose down) and yaw |
| Left thumbstick X | Roll |
| Turn the left palm toward your face | Wrist menu: recentre, eye height ±1 cm, vignette, horizon, authentic, highlight, rate, pause, checklist. If the gesture does not trigger on your controller, note it on the acceptance record and use the Menu button |

## Work the checklist

Do these in order; the objective rows record themselves.

1. **S1/S2**: put the headset on, confirm you are in the cabin, not a
   black eye. Focus is recorded when the runtime hands the app input.
2. **S3**: press B/Y to recentre. The design-eye marker (small sphere at
   the seat) should be at your eyes and the centre panel straight ahead.
3. **S4**: stand up and sit down. The cabin must not drag with you.
4. **A1**: find MAIN BATT 1 on the left switch panel. Hover a fingertip
   over it without crossing the lever: nothing should happen. Then push
   the fingertip down through the lever (OFF), then up through it (ON).
   The bus lamp beside it follows.
5. **A2**: same with the other controller.
6. **A3**: ACE POWER is already on and ATT CONTROL is at RATE CMD.
   Deflect the right stick fully forward for a couple of seconds; the FDAI
   ball pitches and the rates line on the HUD moves.
7. **A4**: left stick fully to one side; the ball rolls and you do not
   translate.
8. **A5/A6**: pull a circuit breaker on the left breaker panel; step the
   ATT CONTROL rotary one detent and back.
9. **C-rows**: coast for ten minutes at 1x. `V` on the keyboard toggles
   the vignette, `H` the horizon aid, `]` raises the time rate (controls
   lock above 10x).
10. **S5**: take the headset off, then close the window (not kill).

## Get the record

On session end or window close the sim writes two files:

```
user://vr_acceptance/<utc-timestamp>.json
user://vr_acceptance/<utc-timestamp>.md
```

`user://` is `%APPDATA%\Godot\app_userdata\Gemini Capsule\` on Windows,
`~/.local/share/godot/app_userdata/Gemini Capsule/` on Linux,
`~/Library/Application Support/Godot/app_userdata/Gemini Capsule/` on
macOS.

The `.md` file is the `VR_ACCEPTANCE.md` tables with the evidence column
filled from the bus: rig type, time to session, recenter residual on the
eye point, reference space and origin drift, clean stop, whether MAIN
BATT 1 was flipped by a fingertip crossing, stick deflection and body-rate
response in RATE CMD, and frame pacing against the headset refresh. Rows
marked `tester` are yours: fill Pass/Fail, add the headset, runtime and
date at the top, and paste the whole thing as a comment on #49. Any Fail
row becomes its own issue.

Evidence is evidence, not a verdict. `evidence: pass` on A1 means the
switch flipped after a fingertip crossing; that it did *not* flip on hover
is still your observation.
