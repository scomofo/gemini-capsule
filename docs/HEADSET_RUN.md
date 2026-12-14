# Headset run guide (issue #49)

Allow about 45 minutes including setup and the ten-minute coast. Use the
[sitting sheet](HEADSET_SITTING_SHEET.md) to collect evidence for every
row of [VR hardware acceptance](VR_ACCEPTANCE.md).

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
- Sit in the chair you will test in. The project requests seated `LOCAL`
  space. Check the runtime mode and cabin stability in S4.

## Run it

From the editor: open the project, press Play. The console prints
`Main: OpenXR initialised` and then `Main: OpenXR session begun (90 Hz)`
(or your headset's refresh). If it prints `no OpenXR runtime, using
desktop rig` the runtime is not active, see above.

Or export with the *PC VR (Windows)* / *PC VR (Linux)* preset and run
the executable.

Use a fresh orbit coast start at **1×**. The adapter sections and stacks
supply the main bus. The re-entry MAIN BATTERIES start OFF. The pedestal
starts with **OAMS CONTROL POWER** at **ATT**, **ATT CONTROL** at **RATE CMD**
and **PLATFORM** at **OFF**. Leave the right-side battery bank alone.
Use wrist **CHECKLIST** to hide the familiarization card if it obscures the
view. These checks use the orbit preset, independent of the tutorial.

## Controls in the headset

| Input | Action |
|---|---|
| B or Y on either controller | Recentre on the design eye |
| Left Menu button | Wrist menu on/off (also opens when the left palm faces you) |
| Fingertip (the small box at the controller tip) crossing a switch lever | Flip the switch; hover does nothing |
| Trigger or grip on a rotary knob, twist the wrist | Step the selector between detents. Regrip to turn farther |
| Grip the handle on your hatch overhead, pull it down ~3 cm and hold 1 s | Unlatch the hatch handle (push back up to relatch). The hatch itself does not open yet |
| Controller tip on a switch/breaker lever, squeeze the trigger and move ~1 cm along the throw | The lever latches OFF or ON. Follow the lever's local markings on inverted overhead rows. With hand tracking, pinch with thumb and index |
| Grip on the console attitude stick | Move forward for nose down, right for right roll, twist clockwise for right yaw |
| Left grip on the T-handle beside the left knee | Move along a translation axis with OAMS CONTROL POWER at MANUVR & ATT |
| Right thumbstick | Attitude hand controller pitch (forward = nose down) and yaw |
| Left thumbstick X | Roll |
| Turn the left palm toward your face | Wrist menu: recentre, eye height ±1 cm, vignette, horizon, authentic, highlight, rate, pause, checklist, phase jump (PHASE > then JUMP twice: pad, orbit, retro prep, entry) and QUIT (twice; writes the acceptance record). With hand tracking the menu rides the tracked palm; a fist does not open it. If the gesture does not trigger on your controller, note it on the acceptance record and use the Menu button |

## Work the checklist

Work through these checks in order. Use controllers for A1–A9 and note
the pulses you feel as you go. If the runtime supports optical hands,
repeat the finger crossing, pinch, twist and fist grabs with the controllers
set down. Each tracked hand takes over from its controller. Record those
results separately, including any untested gestures. Bare hands have no
haptics.

1. **S1/S2** — Put the headset on and confirm both eyes show the cabin.
   Record the commit/build, headset/controllers, OpenXR runtime and refresh.
2. **S3** — Press B/Y to recentre. Start with zero eye-height offset, then
   try the wrist menu's eye-height adjustment and recentre again. Confirm
   the requested calibrated eye position without moving cabin geometry.
   The recorder measures error from that target and records the offset separately.
3. **S6** — Open and close the wrist menu with the left Menu button. If the
   palm gesture works, dismiss with Menu/HIDE while still facing the palm
   toward yourself: it must stay closed. Turn the palm away and back to
   rearm it. A controller without a usable palm gesture can use Menu;
   record that controller limitation explicitly. If hand tracking is on,
   put the controllers down and repeat with the bare left hand: the menu
   should appear just off the palm, and closing the hand into a fist must
   not open it. The record's S6 row lists what opened the menu.
4. **S4 / R1–R4** — Stand and sit without recentering. The cabin must stay
   fixed. Check that the recorded runtime modes contain only `SITTING` in
   the focused XR session, with no origin drift. From the command-pilot seat,
   check panel reach, appropriately unreachable pilot-side panels, window
   alignment and clipping, and primary switches without desktop movement.
   Record each row separately.
5. **A1/A2** — Keep both sticks neutral. Find **OAMS CONTROL POWER** on
   the centre pedestal. Hover without crossing the lever and verify the
   setting stays at **ATT**. Cross down one detent to **OFF**, then up one
   to **ATT**. Repeat with the other controller tip and finish at **ATT**.
6. **A3** — Turn the pedestal **PLATFORM** selector through **CAGE** to
   **SEF**. Leave **AC POWER** at **IGS** and the left **ATT IND** at
   **WITH FDI**. Check the attitude indicator's OFF flag clears.
   With **OAMS CONTROL POWER** at **ATT** and **ATT CONTROL** at **RATE CMD**,
   briefly push the right thumbstick forward past halfway. Confirm the
   flight director attitude indicator (FDAI) pitches nose down and the
   pitch rate responds. Release and let the rate settle.
7. **A4** — Move the left thumbstick sideways past halfway and release.
   Verify roll response without player translation.
8. **A5/A6** — Pinch the overhead **SUIT FANS 1** lever (tooltip **SUIT FAN 1**),
   throw it OFF and release. Verify it stays OFF and the fan stops. Pinch
   again to restore ON. Grip and twist **ATT CONTROL** one detent from
   **RATE CMD** to **DIRECT** and back. A slight wobble must leave it still.
9. **A7** — Grip the console stick and move it past half travel. Check
   pitch, roll and twist against the table above. Thumbsticks must have
   no effect while held. Release and check that it springs to centre.
10. **A8** — Move **OAMS CONTROL POWER** up to **MANUVR & ATT**. Keep
    **OAMS PROP** ON and the overhead **OAMS CNTL PROP** breaker closed.
    Grab the T-handle with the left hand. Check for no command at neutral,
    then move forward, aft, left, right, up and down, centring between
    directions. Release and verify that translation commands stop. Restore
    **OAMS CONTROL POWER** to **ATT**. Compare the record with your observations.
11. **A9** — Record whether you felt a touch pulse on a switch crossing,
    a grab pulse on the stick or T-handle and a detent pulse on breakout
    or an axis change. Note comfort for each kind.
12. **C1–C5** — Check the fixed cabin, vignette and optional horizon aid.
    Above 10×, attitude input must lock. Return to 1× and coast for ten
    minutes. Record comfort, visible hitches and frame pacing separately.
13. **S5** — Open and close the runtime overlay, then remove and replace
    the headset. Verify there are no unintended commands on return.
    End the session through the OpenXR runtime and confirm clean shutdown.
    If you use wrist **QUIT** twice or close the window, check whether the
    record actually captured `session_stopping` after session start. A close
    request alone leaves that event unverified.

## Get the record

Look for the matching Markdown and JSON files after the session ends.

```
user://vr_acceptance/<utc-timestamp>.json
user://vr_acceptance/<utc-timestamp>.md
```

`user://` is `%APPDATA%\Godot\app_userdata\Gemini Capsule\` on Windows,
`~/.local/share/godot/app_userdata/Gemini Capsule/` on Linux,
`~/Library/Application Support/Godot/app_userdata/Gemini Capsule/` on
macOS.

Use the path printed by `VrAcceptanceRecorder` if the timestamp has a
numeric suffix. An OpenXR stop received after a close request updates the
same pair. Keep the final raw JSON. Review the Markdown measurements and
complete **every** verdict from the headset observations. A recorded A1
touch cannot establish that hovering had no effect. Similarly, body rates
alone cannot confirm visible FDAI motion, and pulse counts cannot confirm
what you felt. Mark missing observations unverified and repeat them before
claiming a pass. Add the build, hardware, runtime, date and two seat views,
then paste the completed record on [#49](https://github.com/scomofo/gemini-capsule/issues/49).
File each failed row as a separate issue.
