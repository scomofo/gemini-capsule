# VR hardware acceptance

Record a pass on a real headset before treating XR interaction as done.
Post the completed tables on [#49](https://github.com/scomofo/gemini-capsule/issues/49)
and link that record from any PR claiming the gate.

Target: PC VR, seated, OpenXR. Primary headset: **HTC Vive XR Elite**
streamed through VIVE Hub with SteamVR as the OpenXR runtime (Vive
Focus 3 controller profile). Quest 2/3/Pro via Link or any other SteamVR
headset also count. Standalone (XR Elite on-device) is v1.5, not this gate.

Godot build: **4.4.1 standard** (same pin as CI and README).

## Session

| # | Check | Pass? | Notes |
|---|---|---|---|
| S1 | OpenXR runtime is detected; `scenes/main.tscn` starts in the XR rig, not the desktop rig | | |
| S2 | Session start does not leave a black eye or a stuck loading overlay | | |
| S3 | Recentre (`R` on desktop, Y/B controller button or session start in XR) puts the tracked head on the calibrated command-pilot design eye without moving the cabin; record any intentional eye-height offset | | |
| S6 | Wrist menu opens on the left Menu button; note palm-gesture support on the controller and on a tracked left hand (the record lists what opened it). Menu/HIDE stays closed while the palm faces you, then the gesture rearms after turning away | | |
| S4 | The project requests `LOCAL` and the active XR runtime reports only `SITTING`. Verify focus, no origin drift outside recenter and a fixed cabin while standing and sitting | | |
| S5 | Overlay and headset removal/replacement cause no stray inputs on return. Confirm the OpenXR session stops cleanly without a crash or leaked instance. Record the runtime stop event separately from a close request | | |

## Reach and cabin

| # | Check | Pass? | Notes |
|---|---|---|---|
| R1 | From a strapped-in posture every command-pilot panel plane is reachable | | |
| R2 | Pilot-side plates that the left seat should not reach still feel out of reach | | |
| R3 | Window openings sit where the eyes expect them; nothing clips the headset | | |
| R4 | WASD/Q/E desktop head motion is *not* required to use the primary switches in XR | | |

## Actuation

| # | Check | Pass? | Notes |
|---|---|---|---|
| A1 | Keep sticks neutral. Hover over OAMS CONTROL POWER on the centre pedestal without changing its state. Cross the lever one detent at a time through ATT → OFF → ATT | | |
| A2 | Repeat with the other controller tip, with optical hands inactive. Finish at ATT | | |
| A3 | Set PLATFORM to SEF with AC POWER at IGS and left ATT IND at WITH FDI. Check that the OFF flag clears. With OAMS CONTROL POWER at ATT and ATT CONTROL at RATE CMD, push the right thumbstick forward past halfway. Check nose-down pitch on the FDAI and a pitch rate response | | |
| A4 | Deflect the left thumbstick sideways past halfway. Verify roll without player translation | | |
| A5 | Pinch overhead SUIT FANS 1 (tooltip SUIT FAN 1, `CbSuitFan`) with the trigger at the tip. Move about 1 cm along the throw toward OFF. The controller pulses, the fan stops and the lever stays OFF on release. Pinch again to restore ON. Check one throw per pinch | | |
| A6 | Rotary selector steps by detent, not by continuous twist noise: pinch or grip the knob (trigger or grip at the knob; tracked pinch or fist) and twist the wrist. Each detent clicks with a pulse after about two thirds of a detent's twist; holding the hand still or wobbling it must never step; the knob stops at its ends | | |
| A7 | Squeeze the grip (or close a tracked fist) on the console attitude hand controller: the stick follows the hand, grip forward pitches nose down, grip right rolls right, a clockwise twist yaws right, and letting go springs it back to centre; the thumbsticks do nothing while it is held | | |
| A8 | Set OAMS CONTROL POWER to MANUVR & ATT with OAMS PROP ON and OAMS CNTL PROP closed. Grab the T-handle with the left hand. Test forward, aft, left, right, up and down separately. Verify no translation command near neutral or after release. Restore OAMS CONTROL POWER to ATT | | |
| A9 | Controller haptics: a short pulse when a fingertip crossing flips a switch or presses a button, when a grip closes on the stick or T-handle, and when the held stick passes its breakout or a T-handle axis switches on or off. Note whether each is felt and whether the strength is comfortable. A tracked hand has no pulse | | |

## Comfort

| # | Check | Pass? | Notes |
|---|---|---|---|
| C1 | Cabin stays the fixed frame; only the window world moves | | |
| C2 | `V` vignette reduces window FOV at high body rate without touching the camera rig | | |
| C3 | `H` horizon aid is optional and off by default | | |
| C4 | Time accel above 10× locks attitude input (authentic / comfort rule) | | |
| C5 | 10 minutes of orbital coast at 1× produces no nausea report from the tester | | |

## Recording the pass

Follow [the run guide](HEADSET_RUN.md). On session end or close request
the recorder writes `user://vr_acceptance/<utc>.md` and a matching JSON
file. Judge each row from the actual headset observations and retain both
files. Mark missing observations unverified until repeated.

Start in powered orbit. MAIN BATT 1 is on the pilot's right bank and
starts OFF. Use **OAMS CONTROL POWER** for the command-pilot near-touch
check. Test controllers first. Where available, repeat with optical
hands and report the tracked fingertip, pinch, point-and-pinch and fist
results separately. The counters alone cannot identify the input device
used for each gesture.

### Recorder format 9

- **S4** records the requested Godot 4.4.1 `reference_space` (0 means
  `LOCAL`, 1 means `STAGE`) separately from observed `play_area_modes`.
  Require a focused XR session, only `SITTING` and no unexpected origin
  movement. A missing or unknown runtime mode cannot verify seated tracking.
- **S5** records `close_requested` separately from `session_stopping_seen`.
  The recorder sets `clean_stop` only after an XR session has started,
  gained focus and received `session_stopping`. A window close or wrist
  **QUIT** alone leaves the stop unverified.
  Check headset removal, focus recovery and shutdown manually even when
  the runtime stop event was recorded.
- **A1** retains the JSON key `ace_power` for the OAMS CONTROL POWER
  return from OFF to ATT. Verify hover behaviour yourself.
- **A3** checks `rate_cmd.indicator_valid_at_pitch` during a RATE CMD
  pitch input over half travel. Verify the displayed FDAI actually moves.
- **A8** lists distinct `maneuver.firing` commands seen with the T-handle
  held in `maneuver_firing`. Forward, aft, left, right, up and down map to
  `x+`, `x-`, `y-`, `y+`, `z-`, `z+`. Check the direction, neutral zone and
  release yourself. On **A9**, record which pulses you actually felt.

### Earlier recorder fields

Recorder format 3 writes all S/R/A/C rows individually; format 3 added A7
and the JSON `grab` evidence (grab count, largest deflection while held). The JSON field
`ace_power` replaces the old `main_batt_1` evidence. Format 4 lists what
opened the wrist menu on S6 (`menu_opened_by`) and counts `flights`: a
wrist phase jump or a new flight replaces the cockpit scene but hands the
record on, so one headset session writes one record with every row's
evidence. Format 5 adds A9 and the JSON `haptics` evidence (pulses sent per
kind: touch, grab, detent, summed across flights); whether they are felt is
the tester's. Format 6 adds `breaker_pulls` (breakers opened by
pinch-and-pull) as A5 evidence. Format 7 adds `rotary_twist_steps` (detents
stepped by a grab-and-twist) as A6 evidence. Format 8 rewrites A5 for the
lever switch/breakers (no installed control is a push-pull breaker any
more): `breaker_pulls` gives way to `lever_throws` (levers thrown by a
pinch) and `suit_fan_throw` (SUIT FANS 1 throws, whether the lever stayed
put after release, and whether `elec.load.suit_fan.powered` changed with it). Recenter entries retain
raw `head_offset_m` and separately report `target_height_m` and `residual_m`;
S3 uses the residual from the requested calibrated eye, not distance from zero.

- Headset + runtime + Godot version + date
- Two seat-view captures: panels forward, window Earth limb (`tools/screenshot.tscn` on desktop; headset photo is acceptable for XR)
- Any fail row becomes an issue, not a footnote on a physics PR

This file is the M1B hardware gate and the continuous “VR hardware”
track in ROADMAP.md. M1C (sourced geometry) is a separate gate.

## Detailed criteria

The tables above are the gate. The criteria below say what each tick means
and what to record; they came from the original acceptance matrix and
remain the reference when a row is disputed.

### Test matrix

Run at least one PC-VR headset/controller pair before closing an interaction milestone. Record headset, controller type, OpenXR runtime, render refresh rate, seated height/recentre outcome, and build/commit.

Recommended coverage over the project lifetime:

| Class | Minimum target |
|---|---|
| Vive XR Elite (primary) | XR Elite controllers via VIVE Hub streaming + SteamVR |
| Meta Touch | Quest 2/3/Pro via Link/Air Link |
| Lighthouse | Index controllers or Vive wands |
| Desktop fallback | Mouse/keyboard, every PR |
| Hand tracking | XR Elite / OpenXR `XR_EXT_hand_tracking`: procedural hand mesh, fingertip touch, pinch and point-and-pinch (`TrackedHand`); unverified on hardware |

A milestone does not require every row unless the roadmap says so, but unsupported hardware must remain explicit.

### Global invariants

Every VR interaction pass must confirm:

- recenter places the tracked head at the command-pilot design eye without moving cabin geometry;
- cabin scale feels 1:1 and controller/hand positions do not visibly drift relative to panel geometry;
- camera pose is never programmatically shaken, tilted, or translated for effects;
- state changes occur only from deliberate actuation, never from hover or casual panel intersection;
- the same physical state is observable through the bus on desktop and XR paths;
- frame drops do not cause duplicated detents, skipped releases, or repeated one-shot actions.

### Control-family acceptance

#### Toggle switch

Pass when:

- finger/controller motion across the intended axis changes exactly one detent per deliberate crossing;
- approaching from unrelated directions does not toggle;
- momentary positions return reliably on release/loss of contact;
- guards and lever-locks cannot be bypassed by fast motion;
- far-field/desktop actuation reaches the same states as near-field interaction;
- haptic/audio feedback occurs after the state change, not merely on hover.

#### Rotary switch

- one deliberate twist/step advances one detent;
- stops do not wrap unless the real control wraps;
- rapid wrist motion cannot skip invalid intermediate states unless explicitly allowed;
- release leaves the knob exactly on a detent;
- far-field CW/CCW semantics match near-field semantics.

#### Pushbutton

- physical push depth is visually believable;
- one press yields one activation;
- momentary release is reliable after the hand exits the collision volume;
- latching buttons remain latched until the documented reset action;
- integral lamps remain driven by system/bus state, not by button animation alone.

#### Lever switch/breaker

- A pinch and throw along the lever axis changes state once and latches on release.
- Sideways contact leaves the state unchanged.
- The lever position is readable from the design eye and follows trips.
- The electrical branch follows the breaker state.

#### Hand controllers

For attitude/manoeuvre controllers:

- neutral pose produces zero command within deadband;
- deflection axes match the documented spacecraft convention;
- breakout/detent is perceptible;
- full physical travel maps monotonically to full command;
- letting go returns to the intended neutral/rest behaviour;
- desktop/thumbstick fallback uses identical bus channels and sign conventions.

### Dense-panel ergonomics

From the strapped-in command-pilot design eye:

- every intended command-pilot control is physically reachable without moving the calibrated seat or translating the cabin;
- adjacent controls can be actuated without frequent accidental hits;
- labels/state indicators needed for a checklist are readable at normal seated distance;
- far-field interaction is a fallback for tracking/play-space limitations, not a substitute for controls that should be physically reachable;
- unreachable right-seat controls are explicitly classified rather than made artificially reachable by scaling or moving geometry.

Record any control that needs repeated leaning, wrist contortion, or panel penetration. Treat patterns as geometry/interaction bugs, not user error.

### Recenter and body-size checks

Test at minimum two materially different seated eye heights when possible.

Acceptance:

- recenter compensates real-world seated height while preserving historical cabin geometry;
- head travel does not allow clipping through the pressure vessel during ordinary seated movement;
- windows remain correctly positioned relative to the eye after recenter;
- controller reach does not depend on an undocumented world-scale adjustment.

### Comfort pass

Exercise:

- stationary orbital coast;
- manual attitude rotation;
- sustained rotation near the highest normal operational rate;
- accelerated time with controls disabled as designed;
- ascent/re-entry visual effects when available.

Record discomfort separately for world motion, frame pacing, latency, peripheral effects, and physical reach.

Hard failures:

- camera shake/forced head motion;
- sustained frame rate below the milestone floor;
- tracking/reference-space jumps;
- visual world/cabin disagreement that makes the cabin appear to rotate with the spacecraft;
- input latency large enough to cause repeated overshoot of detents or flight controls.

### Performance observations

During manual acceptance record:

- requested headset refresh rate;
- observed frame-rate/reprojection state if available;
- worst scene/control cluster;
- visible hitches during first interaction, shader compilation, or scene load;
- whether a hitch altered control state.

Performance is an interaction-correctness issue when missed frames change user input outcomes.

### Acceptance record template

Copy this into the PR or an acceptance note:

```text
Commit/build:
Headset:
Controllers:
OpenXR runtime:
Refresh target:
Desktop parity checked: yes/no
Recenter/design-eye: pass/fail
Reach: pass/fail + exceptions
Toggle family: pass/fail
Rotary family: pass/fail
Pushbutton family: pass/fail
Breaker family: pass/fail
Hand controller axes/deadband: pass/fail/not tested
Haptics/audio: pass/fail (controller pulses, A9)
Frame pacing: pass/fail + notes
Comfort: pass/fail + notes
Historical geometry caveats:
Blocking defects:
Non-blocking observations:
```

### Merge policy

A control implementation may merge with desktop/automated coverage before hardware acceptance only when the PR remains explicit about the unverified XR gate and the roadmap permits that sequencing. A milestone cannot be marked XR-complete until the required manual hardware pass is recorded.
