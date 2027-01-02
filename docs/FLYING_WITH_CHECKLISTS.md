# Flying with the checklist

You start in a practice orbit with the spacecraft powered. On desktop,
**Step only** keeps the current instruction visible while you look for a
control. Choose **Full list** to bring the menus back. Start with **Cockpit
familiarization** in the **Flight guide** panel on the right. Selecting a
checklist leaves the spacecraft controls and mission phase unchanged.

## Choose your assistance level

Use the right-hand menu at the top of the guide or the **Assistance** wrist tab.

| Mode | How it works |
|---|---|
| **Guided** | Mission Control offers hints and accelerates eligible waits to 10×. It returns to 1× for the next crew action. |
| **Assisted** | The default. Choose **Hint** or **10× until next step** as needed. |
| **Authentic** | Hides automatic aids and suppresses action-triggered clips. Press **C** to open the guide yourself. |

Mission Control reads the local spacecraft state. If a command fails, look for
an amber explanation on the current step. **Locate control** points out a
missing prerequisite. For example, a rejected retrofire can lead you to the
specific unarmed squib. The reader and tooltips flag controls whose hardware
effects are unmodeled. **Help [F1]** restores the fading shortcut line.

## Checking retrofire

In Guided and Assisted modes, look at the upper left during retro preparation
or above the reading card in VR. The status stays visible when you hide the
guide. Open **Checks** or **C → Retrofire** for the full list. On the wrist,
use **Assistance → RETRO CHECKS** and **PREV / NEXT**.

| Status | Crew action |
|---|---|
| **RETROFIRE INHIBITED** | Check the named electrical condition. **Locate** points to the switch or breaker. All four squibs must be armed. |
| **RETROFIRE HOLD** | Review the unfinished crew checks, including RCS power, alignment and separation. The manual circuit is live and the button can still fire. |
| **RETROFIRE READY** | Follow the current checklist step. For manual firing, lift the guard and press **MAN FIRE RETRO**. |
| **AUTO RETRO ARMED** | Watch the scheduled ignition countdown. An active timer can fire with the manual breaker open. Review any amber crew warning. |

At the manual firing step, **Find control** follows the missing check and
returns to **MAN FIRE RETRO** when it clears. Opening the report or locating
a control leaves that control untouched. If automatic power fails before
ignition, check the manual prompt again.

The automatic timer follows the historical mission clock at about
**GET 97:40:01**. A short training flight can reach retro preparation
many hours earlier. The normal full-flight checklist uses manual firing.

## Starting on the launch pad

1. In the practice orbit, save with **F5** if you want to keep this flight.
2. Open **C → Checklist** and choose **Full flight · Pad to splashdown**.
3. Choose **Start on launch pad** and confirm **Start new flight**, or choose
   **Keep current flight** to cancel.
4. Begin with **SECT 1 PWR — ON**. Use **Find control** as needed.
5. Press **T** or wrist **START FLT** when prompted for liftoff. Stay on this
   guide through launch, separation, retro preparation, retrofire, reentry,
   splashdown and parachute release. This is a short practice flight.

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
| Full flight · Pad to splashdown | Start on the pad or resume a flown mission at its current phase |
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

Standalone practice guides remain available. From practice orbit, **Retrofire**
and **Entry and parachutes** include the necessary preparation. Later in flight
they use the live phase and recorded one-shot events to join the sequence.
The retro preparation jump starts at **MAN FIRE RETRO**. The entry jump
starts with **RETRO PWR — SAFE**.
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

**P** pauses. **[ / ]** changes the time rate. **Cancel 10×** or wrist
**WAIT** stops a guided fast-forward. Pausing, hiding the checklist or taking
the sticks also interrupts it. Guided waits respect action audio, manual rate
changes and active faults. Flight controls lock above 10×, and the wrist menu
remains available to slow down.

## Follow the mission and retry a phase

Switch views with the first menu. **Back to checklist** returns to your step.

- **Timeline** shows completed events with their Ground Elapsed Time (GET),
  the next condition or scheduled countdown, and remaining milestones.
  It records the start, end and duration of radio blackout. Descent estimates
  use the current descent rate and can change as the capsule slows.
- **Systems** shows live electrical, oxygen and propulsion paths. Green
  indicates active parts. Click a marked box to inspect the corresponding
  cockpit control. The diagram never operates a switch.
- **Debrief** shows fuel use, peak acceleration, attitude rates, measured
  retro alignment, fault response and up to 32 recent rejected commands.
  Compare ignition, motor intervals, retro jettison and splashdown with Gemini IV. The landing
  distance uses the mission file’s approximate reference point. Practice
  flights follow a different ground track from the historical mission.

**F5** saves the flight and guide position. **F9** restores them together.
Older saves use the restored spacecraft state to determine the current step.
Separate automatic checkpoints capture launch, orbital coast, retro preparation,
coast to entry, reentry, drogue descent and main parachute descent. There is
one slot per phase. In **Debrief**, cycle through **Previous save**, choose
**Retry** for the named phase and confirm to replace the current flight.
The manual save stays available.

## Emergency drills

For a surprise exercise, choose **Arm surprise fault** in **Debrief** during
normal orbital coast, or **SURPRISE FAULT** on the **Assistance** wrist tab.
The option starts off. It schedules one eligible fault after 30–120 seconds
of mission time. Press the same button to cancel before it starts. When the
fault occurs the clock returns to 1× and the emergency checklist opens.
F5 also saves an armed surprise. If you open another guide during recovery,
choose **Resume emergency drill** in Debrief. Finish the recovery steps to
resume the interrupted guide.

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
the controller's **Menu** button or the palm-facing gesture. **Flight** holds
time, phase, report and retry controls. **PREV / NEXT** pages through the
timeline and debrief or switches between systems diagrams. Press **SYSTEMS**
again to highlight the next component and read its cockpit setting. **SAVE >** cycles
checkpoints and two presses of **RETRY** restore one. **Assistance** holds
guide and training controls, **Audio** holds radio controls, and **Settings**
holds comfort controls and quit.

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

For a complete flight after importing the project, run the optional scenario
below. It drives the current crew actions, checks 10× waits and 1× handoffs,
restores a launch save and retries reentry. It uses separate temporary saves
and disables automatic radio clips for this headless run.

```sh
godot --headless --xr-mode off --path . -s addons/gut/gut_cmdln.gd -gdir= -gtest=res://tools/test_guided_flight.gd -gexit
```

## Mission audio

Open **C → Audio** to toggle **Subtitles** or **Replay last**. Pick a
**Historical radio clip** and press **Play clip** or **Stop clip**. The guide
shows what triggers that exchange. Automatic playback starts enabled and
requires a powered UHF radio at 1× outside blackout. You can switch it off
and still play any clip manually.

Selected exchanges on all 26 recordings have timed captions, including all
nine clips. See the [listening guide](RADIO_CAPTIONS.md) for timestamps.

In VR, use **CALLS** to toggle automatic playback, **CLIP >** to cycle through
the exchanges and **PLAY CLIP** to listen. The checklist card shows the title.
The separate **ARCHIVE** button plays the 3:57 sample. See
[Earth view and mission audio](EARTH_AND_MISSION_AUDIO.md) for the trigger
list and scheduled playback.
