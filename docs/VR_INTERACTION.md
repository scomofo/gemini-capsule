# VR Interaction Design

## 1. Platform

- **OpenXR** through Godot's built-in OpenXR plugin (no vendor SDK).
- Target 1: PC VR at 90 Hz. Primary headset: **HTC Vive XR Elite**
  streamed through VIVE Hub with SteamVR as the OpenXR runtime; its
  controllers use the Vive Focus 3 OpenXR profile, which the shipped
  action map binds (`tests/unit/test_openxr_action_map.gd`). Quest 2/3/Pro
  via Link, Index, Vive and Pico via streaming also work through the same
  map.
- Target 2 (v1.5): standalone on the XR Elite via the Godot Android export
  with the HTC OpenXR vendor plugin (Godot OpenXR Vendors), hand tracking
  and passthrough (used only for a "museum" mode). `XR_EXT_hand_tracking`
  is enabled in `project.godot`, and hand tracking is built for both PC VR
  and standalone (see §2).
- The project requests seated `XR_REFERENCE_SPACE_TYPE_LOCAL` with
  `xr/openxr/reference_space=0` in Godot 4.4.1. S4 checks the active
  runtime's `get_play_area_mode()` for `XR_PLAY_AREA_SITTING` and monitors
  origin drift. Session start, the runtime recenter gesture, B/Y and the
  wrist menu recenter action align the tracked head with the command
  pilot's design eye and the cabin's forward axis. Any saved eye-height
  offset applies to that target.
- Session: the simulation keeps running when the headset is doffed or the
  app loses focus (it is a mission clock, not a game loop); `player.xr_focus`
  tells the presentation layer to hold interactive input. The engine frame
  cap follows the headset refresh reported at session start.

## 2. Input

Use `godot-xr-tools` for hands, pickup, and pointer, extended with a
custom `SwitchInteractable` set because panel switches need precise,
constrained, snap-to-detent behaviour that generic grab does not provide.

Supported inputs, in priority order:
1. Motion controllers (Touch, Index, Vive wands) via the OpenXR action
   map: `grip`, `trigger`, `primary` (menu), thumbstick for the desktop
   fallback of hand-controller inputs.
2. Hand tracking (OpenXR `XR_EXT_hand_tracking`): pinch to actuate
   switches; point-and-pinch for far objects. Implemented in
   `src/interaction/tracked_hand.gd`, one `TrackedHand` per side on the XR
   rig, reading Godot's `XRHandTracker` (`/user/hand_tracker/left|right`):
   - The hand mesh is procedural: a sphere per joint and a capsule per
     bone, drawn semi-transparent. It needs no skinned art asset.
   - An `Interactor` rides on the index fingertip, so a tracked finger
     crosses switches exactly like a controller fingertip.
   - Pinching the thumb tip to the index tip actuates a control. The pinch
     closes below 1.5 cm and opens above 3 cm, so tracking jitter does not
     re-trigger it. A pinch acts on the control whose touch volume holds
     the pinch point, or else on the control the hand points at within
     1.5 m (the ray runs from the palm along wrist to index knuckle).
   - The control stays held until the pinch opens, so momentary switches
     and buttons spring back on release. Pinch obeys the same
     time-acceleration lock as every other input.
   - While a hand is tracked, that side's controller fingertip and mesh
     stand down. They return when tracking drops.
   - The rig publishes `player.hand_tracking.<side>`, `player.pinch.<side>`,
     `player.pinch_actuations` and `player.last_pinch_channel`.
   - Headless tests drive a synthetic tracker
     (`tests/unit/test_hand_tracking.gd`). Tracking quality, the
     thresholds on real hands and pinch on the dense panels are headset
     rows (VR_ACCEPTANCE.md).
   - A fist (middle, ring and little fingertips curled to the palm) grabs:
     see "Grabbing the hand controllers" below. A fist never pinches.
   - The wrist menu's palm gesture works on a tracked left hand. While
     that hand is tracked the menu rides 5 cm off the palm, facing out of
     it with its lettering up along the fingers. It opens when the palm
     joint faces the head, using the same show and hide thresholds as the
     controller gesture. A fist never opens it (a fist is a grab). A palm
     joint dropout holds the menu where it was, and when tracking drops
     the menu returns to the controller. `present.menu.opened_by` records
     what opened it (`tracked_palm`, `palm`, `button` or `key`).
3. Desktop uses clicks and the mouse wheel for panel controls and the
   keyboard for attitude and translation.

## 3. Interaction model for panel controls

Use direct contact for the headset reach and interaction checks.
An optical point-and-pinch can reach some distant controls. Record
reach limitations separately even when a fallback works.

| Control | Near action | Other input |
|---|---|---|
| Toggle switch | Cross the lever in the desired direction. Momentary switches spring back on release. Guarded switches require lifting the guard first. Lever-lock switches require unlocking before movement. | Click cycles. Scroll for a directional step. |
| Rotary switch | Grab and twist the wrist to step between detents. | Click cycles. Scroll for a directional step. |
| Pushbutton | Push through the button face; haptic pulse + click audio. A guarded button (hinged flip cover) takes its first push to lift the cover and presses only with it up; a finger drawn across the face flips the cover shut. | Click lifts the cover, then presses; wheel-up closes the cover. |
| Push-pull circuit breaker (library only) | Push to close, pinch and pull to open. | Click toggles. |
| Lever switch/breaker | Finger through the lever as a toggle, or pinch the lever and throw it up (ON) or down (OFF). | Click toggles. |
| Attitude hand controller | Grip the stick. Move forward for nose down, right for right roll, twist clockwise for right yaw. | Right thumbstick for pitch/yaw, left thumbstick for roll. Desktop I/K, J/L, U/O. |
| Manoeuvre controller (T-handle) | Grip with the left hand and move along the translation axes. | Desktop Alt with I/K, J/L, U/O. |
| Hatch handle | Grip, pull 3 cm and hold for 1 s to unlatch. Push back to relatch. The hatch itself stays closed. | Direct grip only. |

### Grabbing the hand controllers

Both are built: the attitude hand controller
(`scenes/controls/hand_controller.gd`) and the manoeuvre T-handle
(`scenes/controls/maneuver_controller.gd`).

- **Where:** the stick stands on the centre console between the crew's
  legs, just aft of the pedestal's lower edge (`CabinDatum.hand_controller_mount`,
  `[estimated]` from the NASA-HIST-DIAG cabin equipment figure). The grip
  is within the command pilot's datum reach.
- **Grabbing:** each hand carries a `Grabber` (`src/interaction/grabber.gd`).
  A controller grabs when its grip is squeezed past 0.7 and lets go below
  0.3; its grabber tracks the `grip_pose`, not the aim pose. A tracked hand
  grabs with a fist, and a fist whose joints drop out of tracking keeps its
  state. A hand that is still holding reasserts ownership after a
  checkpoint load resets the bus. The hand must close within 7 cm
  of the grip centre. Closing off-centre is fine: the offset is kept, so
  the stick does not jump.
- **Mapping:** moving the grip tilts the stick about its pivot. Grip
  forward (toward the instrument panel) is nose down, grip right is roll
  right, and twisting the hand clockwise, as the pilot looks down the
  stick, is yaw right. Full deflection is ±10° of travel, and the ACE's
  detent is the breakout. Letting go springs the stick back to centre.
- **Other input:** while the stick is held, the thumbsticks and keyboard
  write nothing (`player.hand_controller_grabbed`). When it is not held,
  the stick shows their deflection. A fingertip crossing the stick does
  nothing: it is grabbed, not pressed.
- **Lock:** above 10× time acceleration the stick cannot be grabbed, and a
  held stick lets go, like every other control.
- **Bus:** `player.grab.<left|right>`, `player.grab_actuations`,
  `player.last_grab_channel`.
- **Tests:** `tests/unit/test_grab_interaction.gd` runs headless, with a
  synthetic tracker for the fist. How the travel feels on real hands and
  controllers is headset row A7 (VR_ACCEPTANCE.md).

**Manoeuvre T-handle:**

- **Setup for A8** — The orbit preset starts at **ATT**. Select
  **MANUVR & ATT** on the pedestal **OAMS CONTROL POWER** switch. Keep **OAMS PROP**
  ON with the overhead **OAMS CNTL PROP** breaker closed. Return to **ATT**
  after the six-direction test.
- **Where:** at the command station, outboard of the command pilot's left
  knee and below the left instrument panel, for the left hand
  (`CabinDatum.maneuver_controller_mount`, `[estimated]`). COCKPIT_SPEC
  names only the station. Only the left hand (controller grip or tracked
  fist) can take it; the right hand closing on it grabs nothing.
- **Mapping:** the hand's translation from the grab point commands each
  axis on or off, in the body frame. Push forward fires +x (forward), pull
  aft fires -x, push right +y, push left -y, push down +z (crew-down) and
  pull up toward the hatches fires -z. An axis switches on past 12 mm and
  off inside 8 mm, so hand wander neither fires nor chatters. Several
  axes can fire at once. Letting go springs the handle back and clears
  translation commands. Attitude control remains independent.
- **Flight systems:** `src/systems/maneuver_control.gd` sends each
  commanded direction to its OAMS translation TCAs (9 to 16) at full
  valve-open duty, on top of the ACE's attitude jets. Dynamics still gates
  every jet by the adapter and its overhead TCA breaker. Nothing fires
  above 10× time acceleration.
- **Desktop:** Alt plus I/K/J/L/U/O is forward, aft, left, right, up and
  down. The keys yield while the handle is held
  (`player.maneuver_grabbed`), and the handle shows their command.
- **Tests:** `tests/unit/test_maneuver_control.gd` runs headless. Real feel
  is headset row A8.

Rules:
- Switch state changes only on **crossing a detent**, never on hover; this
  avoids accidental flips as the hand passes over dense panels.
- All switches have position-correct **audio** (a real Gemini-style toggle
  click, breaker clunk) and a short **haptic** pulse.
- The hand mesh is rendered semi-transparent when it intersects panels.
- The player's real-world seated height is compensated by recentring, not
  by moving the seat: cabin geometry is sacred.

### The hatch handle

`scenes/controls/hatch_handle.gd`, on the inner face of the command
pilot's hatch (`CabinDatum.hatch_handle_mount()`, `[estimated]`: 15 cm
inboard of the hatch centre, 7 cm below its face, within reach):

- **Unlatch in two stages under one grip** (controller grip or tracked
  fist): pull the handle 3 cm down out of its stowage (a detent pulse,
  `hatch.handle_armed`), then hold it there 1 s to confirm. It latches
  unlatched with a second pulse. Letting go or pushing back before the
  hold completes cancels, and the handle springs home.
- **Relatch:** grab an unlatched handle and push it 3 cm back up.
- A fingertip, a pinch, a far-field click or a key never moves it
  (deliberately not available far-field).
- **Handle only:** `ctl.hatch.handle` is 0 latched / 1 unlatched and is
  checkpointed, but nothing opens the hatch leaf yet. Opening needs cabin
  depressurisation and the EVA work planned for v2.0.
- **Tests:** `tests/unit/test_hatch_handle.gd`.

### Pulling a breaker

`scenes/controls/circuit_breaker.gd`:

- **Push in:** a fingertip crossing into the panel closes an open breaker,
  as before. Drawing the finger back out does nothing, so a brush across a
  dense bank never opens one. This is the library breaker's own rule; no
  installed cockpit control uses it, and VR_ACCEPTANCE A5 is now a lever throw.
- **Pull out:** pinch the cap and draw the hand 1 cm out of the panel. A
  tracked hand pinches with thumb and index. A controller pinches with the
  trigger while its fingertip is on the cap: each controller carries a
  pinch `Grabber` at the fingertip, closed by the trigger with the grip's
  hysteresis. The breaker opens with a detent pulse. Pinching and pushing
  1 cm in closes it. Each pinch acts once.
- A breaker takes only a pinch (`grab_kinds = ["pinch"]`): a squeezed grip
  or a fist does not take one, and a pinch does not take the stick or the
  T-handle. It reaches 2.5 cm around the cap, and the nearest cap wins.
- Far-field and desktop are unchanged: a click toggles, and the wheel
  pushes and pulls.
- **Bus:** `player.breaker_pulls`, `player.last_pull_channel`,
  `player.grab.<side>_pinch`.
- **Tests:** `tests/unit/test_breaker_pull.gd`.

### Throwing a lever switch/breaker

`scenes/controls/switch_breaker.gd` (every installed S/C 4 breaker):

- **Pinch and throw:** pinch the lever tip and move the hand 1 cm along the
  throw, up (relative to the legend) to close / ON, down to open / OFF. The
  lever latches there with a detent pulse; each pinch throws once
  (VR_ACCEPTANCE A5).
- A lever takes only a pinch. It reaches 11 mm around the tip on the side
  panels (under half their ~24 mm pitch at the sheet scale) and 9 mm on the
  overhead (half the head pitch); the nearest wins.
- A fingertip crossing still flips it like a toggle; far-field and desktop
  are unchanged (click toggles, the wheel throws up or down).
- **Bus:** `player.breaker_throws`, `player.last_throw_channel`,
  `player.grab.<side>_pinch`.
- **Tests:** `tests/unit/test_lever_breaker_throw.gd`.

### Twisting a rotary

`scenes/controls/rotary_switch.gd`:

- A pinch or a grip within 3 cm of the knob face takes it (tracked pinch
  or fist; controller trigger at the fingertip or grip).
- The hand's twist about the knob axis since the grab steps the detents,
  clockwise facing the panel stepping clockwise. The twist is measured
  swing-twist, so tilting or moving the hand adds none.
- A step needs half a detent plus 15 % of one beyond the last position
  (for the usual 30° detent, about 20°), and the reverse step needs the
  same back past it, so jitter never chatters between two positions.
- The knob stops at its end positions. A wrist turns only so far, so
  regrip to go further. Each step pulses the controller (`detent`).
- A fingertip crossing still steps one detent, as before, and a far click
  still cycles.
- **Bus:** `player.rotary_twist_steps` (acceptance row A6).
- **Tests:** `tests/unit/test_rotary_twist.gd`.

### Haptics

`src/interaction/haptics.gd` sends a short pulse through the action map's
`haptic` output on the controller behind the interaction:

- **touch** (amplitude 0.5, 30 ms): a fingertip crossing actuates a switch,
  button or breaker.
- **grab** (0.6, 50 ms): a grip closes on the stick or the T-handle.
- **detent** (0.35, 20 ms): the held stick passes its 10 % breakout (the
  ACE detent) outward, or a T-handle axis switches on or off.

A tracked hand and the desktop rig have no controller, so nothing pulses
for them. The amplitudes and durations are estimates for the headset pass
to tune. `player.haptic_pulses`, `player.haptic.<kind>` and
`player.last_haptic` count what was sent; acceptance row A9 records it.
Tests: `tests/unit/test_haptics.gd`.

## 4. Comfort

The capsule can be tumbling at several degrees per second while the
player is stationary in a chair. Mitigations:

- The cabin is the fixed frame; only the view through the windows moves.
  This alone makes most users comfortable, as in cockpit sims.
- Optional **window vignette** that reduces the visible portion of the
  window during high rates or re-entry.
- Optional **stabilised horizon** overlay for the most sensitive users
  (off by default; it is inauthentic).
- Ascent and re-entry vibration: applied to the cabin mesh (a small
  shake of the visible interior) rather than to the camera. Camera is never
  moved programmatically.
- G-load is conveyed by audio (breathing), a subtle darkening at the
  periphery above ~6 g, and instrument reading; no camera effects.
- Snap recentre bound to a controller button and a menu item.
- Frame rate floor: 72 Hz minimum on standalone, 90 Hz on PC; the render
  budget in ART_PIPELINE.md is set accordingly.

## 5. Menus and helpers

- **Flight** opens the timeline, systems diagrams and debrief. Use **PREV**
  and **NEXT** to page through a report or change systems. Press **SYSTEMS**
  again to inspect the next marked component. **WAIT** accelerates
  an eligible checklist wait. **SAVE >** selects a checkpoint and pressing
  **RETRY** twice replaces the current flight with it.
- **Assistance** selects Guided, Assisted or Authentic mode and provides the
  checklist reader, instructor, liftoff prompt and optional surprise training.
  **RETRO CHECKS** opens the firing circuit and crew checks. **LOCATE** reads
  the first affected control. During retro preparation in Guided or Assisted,
  a status above the card stays visible even with the card closed.
  **Audio** groups the clip, archive, subtitle and replay controls.
  **Settings** groups eye height, comfort preferences, recenter and quit.
- A wrist/palm menu (left hand) for: recentre, comfort settings, time
  acceleration, mission phase jump, checklist toggle, quit.
  Implemented in `src/presentation/wrist_menu.gd`: shows when the palm
  faces the head (the controller pose, or the palm joint of a tracked
  left hand), pushbuttons touched with the other fingertip; on the
  desktop it rides on the camera and `M` toggles it. Mission phase jump:
  **PHASE >** cycles the destination (pad, orbit, retro prep, entry
  interface), **JUMP** asks and a second **JUMP** within 5 s confirms. A
  jump always starts a fresh flight (fuel, latches and history reset) and
  opens that phase's guide. Pad and orbit are the normal starts; retro prep
  and entry interface load the full-mission checkpoints
  (`assets/data/missions/gemini_4/checkpoints/`) on top. **QUIT** asks the
  same way, then sends a close request that saves the record before exit.
  S5 records an actual OpenXR `session_stopping` signal separately.
  Any other button, hiding the menu or 5 s cancels the request.
- A "checklist" mode that highlights the next switch in the current
  procedure with a subtle outline (optional, off in "authentic" mode).
  Implemented in `src/presentation/checklist_highlight.gd`.
- Tooltips on gaze + pinch showing the control's label and current
  position, for learning the panel. Implemented in
  `src/presentation/gaze_tooltip.gd` on dwell (0.4 s) rather than pinch,
  so it works the same on the desktop rig.
- A guided first run (`assets/data/tutorials/first_run.json`) runs through
  the checklist assist on every orbit start: recentre, read a
  switch, flip MAIN BATT 1, PULSE and RATE CMD, open the wrist menu.
  Notes wait for **CONTINUE**. A readable card shows the current step and state;
  wrist **NEXT GUIDE** selects a procedure and **READ CTRL** enlarges a control's
  text. The headset camera's pose and FOV are unchanged. See
  [FLYING_WITH_CHECKLISTS.md](FLYING_WITH_CHECKLISTS.md).

## 6. Desktop fallback

`DesktopRig` implements the same `Interactor` interface: a screen-centre
pointer, mouse look, WASD to move the head within a small volume,
plain scroll for rotaries, Shift+scroll for magnification, and Z for inspection.
Esc returns the previous view; R resets zoom and recenters. C toggles the
checklist panel; its Find control button aims and magnifies without actuating.
Desktop tooltips follow the same free-cursor or captured-centre ray as clicks.
Hidden wrist buttons cannot intercept rays, and presentation buttons remain
usable above the flight-control time-rate lock. Automated tests use this rig.
