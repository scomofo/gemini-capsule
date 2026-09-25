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
| Trigger or grip on a rotary knob, twist the wrist | Step the selector one detent per ~20° of twist; regrip to go past a wrist's reach |
| Grip the handle on your hatch overhead, pull it down ~3 cm and hold 1 s | Unlatch the hatch handle (push back up to relatch). The hatch itself does not open yet |
| Fingertip on a lever switch/breaker's tip, squeeze the trigger, move ~1 cm down or up the throw | Throw the lever OFF (down) or ON (up); it stays there when you let go. With hand tracking, pinch the lever with thumb and index instead |
| Right thumbstick | Attitude hand controller pitch (forward = nose down) and yaw |
| Left thumbstick X | Roll |
| Turn the left palm toward your face | Wrist menu: recentre, eye height ±1 cm, vignette, horizon, authentic, highlight, rate, pause, checklist, phase jump (PHASE > then JUMP twice: pad, orbit, retro prep, entry) and QUIT (twice; writes the acceptance record). With hand tracking the menu rides the tracked palm; a fist does not open it. If the gesture does not trigger on your controller, note it on the acceptance record and use the Menu button |

## Work the checklist

Do these in order; the objective rows record themselves.

1. **S1/S2**: put the headset on and confirm both eyes show the cabin.
   Record the commit/build, headset/controllers, OpenXR runtime and refresh.
2. **S3**: press B/Y to recentre. Start with zero eye-height offset, then
   try the wrist menu's eye-height adjustment and recentre again. Confirm
   the requested calibrated eye position without moving cabin geometry.
   The recorder measures error from that target and records the offset separately.
3. **S6**: open and close the wrist menu with the left Menu button. If the
   palm gesture works, dismiss with Menu/HIDE while still facing the palm
   toward yourself: it must stay closed. Turn the palm away and back to
   rearm it. A controller without a usable palm gesture can use Menu;
   record that controller limitation explicitly. If hand tracking is on,
   put the controllers down and repeat with the bare left hand: the menu
   should appear just off the palm, and closing the hand into a fist must
   not open it. The record's S6 row lists what opened the menu.
4. **S4 / R1–R4**: stand/sit to check that the cabin does not follow your
   head. From the command-pilot seat, check reachable panels, appropriately
   unreachable pilot-side panels, window alignment/clipping and use of
   primary switches without desktop head movement. Record each row separately.
5. **A1/A2**: keep both sticks neutral. Find **ACE POWER on the centre
   pedestal**, which starts ON in the orbital preset. Hover the controller
   tip without crossing the lever: nothing should happen. Cross downward
   to OFF, then upward to ON; repeat using the other controller and finish
   ON. Optical hand-tracking actuation is not implemented; record that as
   a limitation, not a passed hand test. MAIN BATT 1 is on the pilot's right
   switch bank and is not this command-pilot near-touch target.
6. **A3**: with ACE POWER ON and ATT CONTROL at RATE CMD, deflect the right
   stick forward briefly; confirm the FDAI pitches and the HUD rates respond.
7. **A4**: use the left stick to roll; the player position must remain fixed.
8. **A5/A6**: pinch the overhead SUIT FANS 1 lever, throw it OFF (the
   fan stops), release, then throw it back ON; step ATT CONTROL one detent
   and back. Return controls to the orbital configuration.
9. **C1–C5**: check the fixed cabin, vignette and optional horizon aid;
   above 10×, attitude input must lock. Return to 1× and coast for ten
   minutes. Record comfort, visible hitches and frame pacing individually.
10. **S5 / focus recovery**: open/close the runtime overlay and remove/replace
    the headset; verify there are no unintended control commands on return.
    Close normally and collect the evidence. A desktop run cannot pass these
    physical session observations.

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
eye point, reference space and origin drift, clean stop, whether ACE
POWER was flipped by a fingertip crossing, stick deflection and body-rate
response in RATE CMD, and frame pacing against the headset refresh. Rows
marked `tester` are yours: fill Pass/Fail, add the headset, runtime and
date at the top, and paste the whole thing as a comment on #49. Any Fail
row becomes its own issue.

Evidence is evidence, not a verdict. `evidence: pass` on A1 means the
switch flipped after a fingertip crossing; that it did *not* flip on hover
is still your observation.
