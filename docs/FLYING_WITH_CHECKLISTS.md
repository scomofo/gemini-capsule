# Flying with the checklist

You start in a practice orbit with the spacecraft powered. On desktop,
**Step only** keeps the current instruction visible while you look for a
control. Choose **Full list** to bring the checklist and audio controls back.
The **Flight checklist** panel opens on the right. Start with **Cockpit
familiarization** to learn the controls without starting a retrofire sequence.
The checklist observes what you do; choosing a checklist does not operate the
spacecraft or change its mission phase.

## Starting on the launch pad

The normal start is already in orbit. If you select **Prelaunch: electrical
power** there, the phase warning means you need a different starting scenario;
it is not a check you can acknowledge with Continue.

1. Press **C** and choose **Prelaunch: electrical power**.
2. Choose **Start on launch pad**. Save with **F5** first if you want to keep
   the current flight.
3. Confirm **Start new flight**, or choose **Keep current flight** to cancel.
4. The spacecraft restarts on the pad with power off and the checklist open.
   Begin with **SECT 1 PWR — ON**, using **Find control** as needed.
5. Finish that checklist, then choose **Launch and insertion** in the same
   flight. Follow its steps and press **T** when instructed to start liftoff.

A new flight resets spacecraft systems, fuel and event history. It preserves
your saved checkpoint and comfort preferences. **Restart this checklist**
only restarts guidance against the current spacecraft state. Orbit checklists
also offer **Start practice orbit** when their starting conditions are unmet.

## Your first sitting

1. Press **P** if you want to stop mission time while reading. Press it again
   when ready to operate the spacecraft; checklist conditions update as the
   simulation runs.
2. Read the opening notes. Click **Continue** or press **N** at your own pace.
3. At **MAIN BATT 1 — OFF**, choose **Find control**. The desktop view turns
   and magnifies from your current seat position. The green ring identifies
   the switch, and **Current** reports its actual setting.
4. Use the plain mouse wheel to choose the requested position. MAIN BATT 1
   has **TEST / OFF / ON** positions (ON at the top), so a click may require another click to
   cycle to the requested setting. Then restore **ON** when prompted.
5. Continue through cabin lighting, PULSE and RATE CMD. **K** commands positive
   pitch; **I** commands negative pitch. Release the keys when told to let the
   attitude controller settle the rate.
6. Choose another guide from the list. Check its starting conditions before
   proceeding. **C** hides or reopens the panel; **Shift+C** selects the next guide.

## Reading and operating controls on desktop

| Input | What it does |
|---|---|
| **Find control** | Aims at the current checklist control and opens its name, current position and available positions |
| **Z** | Inspects the control under the pointer, or magnifies the current view if there is no interactive target; press again to return |
| **Shift + wheel** | Adjusts magnification from the normal view to about **9.5×**; never flips a control |
| **Esc** | Restores the view from before inspection; a second press releases captured mouse look |
| **R** | Recenters at the design eye and resets zoom |
| **Right-click** | Toggles mouse look; captured mode uses the screen centre as the pointer |
| **Left-click / plain wheel** | Cycles / increments or decrements the actual control, including while zoomed |
| **Shift + I/K, J/L, U/O** | Fine 10% attitude input; ordinary keys give full input |
| **F2** | Shows or hides full telemetry |

Free zoom also works on gauges and passive lettering that have no clickable
target. Zoom changes the desktop camera's field of view; it does not move the
spacecraft, translate the camera or operate a switch. The control reader's
PRESSED/RELEASED state describes a momentary button, not the subsystem's
activation or confirmation lamp.

Drag the checklist's left edge to resize it. The contents scroll independently
of the cockpit; scrolling over the panel does not operate the switches behind
it. Use **Hide** when you need the full view.

## Choose a guide

| Guide | Starting point and purpose |
|---|---|
| Cockpit familiarization | Default powered orbit start; learn navigation, zoom, switches and attitude input |
| Prelaunch: electrical power | Cold pad start; choose **Start on launch pad** and confirm if your flight is already in orbit |
| Launch and insertion | Pad, after configuring electrical power; press **T** when the guide requests liftoff |
| Orbit: rate-command practice | Orbit coast; hold **Shift+K** for the requested 20 simulated seconds, then release all attitude keys |
| Retro preparation | Orbit coast; configure RCS and prepare separation/retro controls |
| Retrofire | Orbit coast; includes its own preparation through entry interface |
| Entry and parachutes | Orbit coast; a complete preparation, retrofire and landing sequence |
| Oxygen high-rate check | Orbit coast with the specified initial oxygen routing |
| Computer orbit adjustment | Orbit coast with a powered guidance computer |
| Emergency drills | Orbit coast with an explicit start for each simulated fault |

These are individually selectable simulator procedures. In particular,
**Retrofire** and **Entry and parachutes** include their own orbit preparation;
they are not continuation pages for a flight that has already reached reentry.
The panel displays unmet starting conditions instead of silently advancing.
Waits require the actual indicated condition or elapsed simulation time.
**Continue** acknowledges a note or the displayed training prompt. It cannot bypass a physical step.

During a wait, check **Current step** on desktop or the reading card in VR.
Scheduled events show time remaining in simulation minutes and seconds.
For events that depend on the flight, the guide shows a live measurement or
elapsed time. The desktop bar tracks progress toward the current target.
For example, before radio blackout the percentage measures heating relative
to the blackout threshold. Once blackout begins, the guide tracks how long
it has lasted alongside the acceleration and altitude checks.

If a saved **AUTHENTIC** setting hides the panel on startup, press **C** or
click **Checklist [C]** at the bottom right. An explicit request opens the
checklist even in Authentic mode; the other comfort aids stay disabled.
**Shift+C** opens the next guide. **N** acknowledges prompts only while the
checklist is visible. Click inside the running game first if keyboard focus
is still in the editor or another window.

**P** pauses; **[ / ]** changes the time rate. Flight controls lock above 10×,
but the wrist menu remains usable to reduce the rate. **F5** saves the flight;
**F9** loads it and restarts the selected guide against the restored state.
Guide progress is not part of the flight checkpoint.

## Emergency drills

Start from powered orbital coast and save with **F5** if you want to return
to your current flight. Select an emergency from the list. At 1× or 10×,
choose **Start drill [N]** or wrist **CONTINUE** on the visible prompt.
Changing guides or restarting the checklist leaves an active fault in
place. Reopen its guide to resume. At **Clear fault [N]**, use the same
key or wrist button to end the simulated disturbance.

| Drill | What to observe and do |
|---|---|
| OAMS thruster runaway | Keep the sticks neutral and observe the rate change. Select DIRECT, clear the simulated torque and return to RATE CMD. Angular velocity can persist after clearance. |
| Main bus overload | Watch the ACME INV lever trip OFF. Clear the simulated overload and move ACME INV back ON to restore power. Only the affected branch gains automatic protection for this exercise. |
| Cabin pressure leak | Watch the training gauge fall, press O2 HI RATE and confirm the routing change. Clear the fault, then pull and release O2 HI RATE RECOCK. |

These are synthetic simulator exercises. The leak gauge starts at 5 psia,
drops at the scripted 0.08 psi per simulation second and resets when the
fault is cleared. The gauge is independent of the oxygen routing model.
The drills make no claim to reproduce historical emergency procedures.
The response timer follows mission time and freezes while paused.

## In a headset

The checklist appears as a large reading card. Open the left wrist menu with
the controller's **Menu** button or the palm-facing gesture:

- **CHECKLIST** shows or hides the card.
- **NEXT GUIDE** selects the next named checklist.
- **CONTINUE** acknowledges a note or confirms the visible training prompt.
- **READ CTRL** enlarges the name, live state and positions of the control you
  have looked at long enough to show its tooltip; otherwise it reads the
  current checklist target.
- **START FLT** offers a new flight when the selected checklist's starting
  conditions are unmet. Read the warning, then press **START FLT** again to
  confirm. **CANCEL** keeps your current flight.
- **PHASE >** picks where **JUMP** goes: the pad, orbit, retro preparation or
  entry interface. Press **JUMP**, then **JUMP** again within 5 seconds, to
  start a fresh flight there with that phase's checklist open. Retro
  preparation and entry interface start from the mission's saved checkpoints.
- **QUIT**, then **QUIT** again within 5 seconds, ends the session and writes
  the headset acceptance record.

Operate the actual cockpit switches with the other hand. The reading card
does not alter tracked head pose, headset field of view or flight state.
**CHECKLIST** and **NEXT GUIDE** also open the reading card in Authentic mode.
Choosing **AUTHENTIC** hides the helpers initially; explicitly requesting the
checklist brings back that reading aid without changing the saved preference.

Desktop rendering and interaction tests cover this feature. Headset text size,
comfort, reach and controller-specific gestures still need the hardware checks
in [VR_ACCEPTANCE.md](VR_ACCEPTANCE.md).

## Repeatable desktop review

Run `godot --xr-mode off --path . tools/guide_readability.tscn -- output_directory`
with a display. It exercises C / Shift+C with both keyboard event formats,
opens the guide in Authentic mode through its key and visible button, clicks
the actual Continue and Find buttons, checks that inspection does not send
control commands, and captures the guide at 1280×720
and 1024×600, magnified controls, starting-condition warnings and a desktop
preview of the XR reading card.
Add `--headless` to run the same input checks without producing screenshots.
The harness also checks cancelling and confirming a pad start, checkpoint
preservation, completion of the prelaunch checklist, keyboard liftoff, and
starting a fresh orbit flight through the wrist-menu callbacks.

## Mission audio

Open **C** and scroll to **MISSION AUDIO** in the full guide. Pick a
**Historical radio clip** and press **Play clip** or **Stop clip**. The guide
shows what triggers that exchange. Automatic playback starts enabled and
requires a powered UHF radio at 1× outside blackout. You can switch it off
and still play any clip manually.

In VR, use **CALLS** to toggle automatic playback, **CLIP >** to cycle through
the exchanges and **PLAY CLIP** to listen. The checklist card shows the title.
The separate **ARCHIVE** button plays the 3:57 sample. See
[Earth view and mission audio](EARTH_AND_MISSION_AUDIO.md) for the trigger
list and scheduled playback.
