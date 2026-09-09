# VR Interaction Acceptance

This document turns `VR_INTERACTION.md` into a repeatable hardware/manual acceptance pass. Automated tests remain mandatory for state transitions and bus behaviour; this document covers the parts mocks and headless CI cannot prove: ergonomics, tracking, haptics, reach, readability, and comfort.

## 1. Test matrix

Run at least one PC-VR headset/controller pair before closing an interaction milestone. Record headset, controller type, OpenXR runtime, render refresh rate, seated height/recentre outcome, and build/commit.

Recommended coverage over the project lifetime:

| Class | Minimum target |
|---|---|
| Meta Touch | Quest 2/3/Pro via Link/Air Link |
| Lighthouse | Index controllers or Vive wands |
| Desktop fallback | Mouse/keyboard, every PR |
| Hand tracking | Quest/OpenXR extension when v1.5 work begins |

A milestone does not require every row unless the roadmap says so, but unsupported hardware must remain explicit.

## 2. Global invariants

Every VR interaction pass must confirm:

- recenter places the tracked head at the command-pilot design eye without moving cabin geometry;
- cabin scale feels 1:1 and controller/hand positions do not visibly drift relative to panel geometry;
- camera pose is never programmatically shaken, tilted, or translated for effects;
- state changes occur only from deliberate actuation, never from hover or casual panel intersection;
- the same physical state is observable through the bus on desktop and XR paths;
- frame drops do not cause duplicated detents, skipped releases, or repeated one-shot actions.

## 3. Control-family acceptance

### Toggle switch

Pass when:

- finger/controller motion across the intended axis changes exactly one detent per deliberate crossing;
- approaching from unrelated directions does not toggle;
- momentary positions return reliably on release/loss of contact;
- guards and lever-locks cannot be bypassed by fast motion;
- far-field/desktop actuation reaches the same states as near-field interaction;
- haptic/audio feedback occurs after the state change, not merely on hover.

### Rotary switch

- one deliberate twist/step advances one detent;
- stops do not wrap unless the real control wraps;
- rapid wrist motion cannot skip invalid intermediate states unless explicitly allowed;
- release leaves the knob exactly on a detent;
- far-field CW/CCW semantics match near-field semantics.

### Pushbutton

- physical push depth is visually believable;
- one press yields one activation;
- momentary release is reliable after the hand exits the collision volume;
- latching buttons remain latched until the documented reset action;
- integral lamps remain driven by system/bus state, not by button animation alone.

### Circuit breaker

- push closes and pull opens without accidental toggling from sideways contact;
- open/closed visual indication is readable from the design eye;
- electrical branch state follows the breaker state;
- a tripped/open breaker cannot visually remain seated.

### Hand controllers

For attitude/manoeuvre controllers:

- neutral pose produces zero command within deadband;
- deflection axes match the documented spacecraft convention;
- breakout/detent is perceptible;
- full physical travel maps monotonically to full command;
- letting go returns to the intended neutral/rest behaviour;
- desktop/thumbstick fallback uses identical bus channels and sign conventions.

## 4. Dense-panel ergonomics

From the strapped-in command-pilot design eye:

- every intended command-pilot control is physically reachable without moving the calibrated seat or translating the cabin;
- adjacent controls can be actuated without frequent accidental hits;
- labels/state indicators needed for a checklist are readable at normal seated distance;
- far-field interaction is a fallback for tracking/play-space limitations, not a substitute for controls that should be physically reachable;
- unreachable right-seat controls are explicitly classified rather than made artificially reachable by scaling or moving geometry.

Record any control that needs repeated leaning, wrist contortion, or panel penetration. Treat patterns as geometry/interaction bugs, not user error.

## 5. Recenter and body-size checks

Test at minimum two materially different seated eye heights when possible.

Acceptance:

- recenter compensates real-world seated height while preserving historical cabin geometry;
- head travel does not allow clipping through the pressure vessel during ordinary seated movement;
- windows remain correctly positioned relative to the eye after recenter;
- controller reach does not depend on an undocumented world-scale adjustment.

## 6. Comfort pass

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

## 7. Performance observations

During manual acceptance record:

- requested headset refresh rate;
- observed frame-rate/reprojection state if available;
- worst scene/control cluster;
- visible hitches during first interaction, shader compilation, or scene load;
- whether a hitch altered control state.

Performance is an interaction-correctness issue when missed frames change user input outcomes.

## 8. Acceptance record template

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
Haptics/audio: pass/fail/not implemented
Frame pacing: pass/fail + notes
Comfort: pass/fail + notes
Historical geometry caveats:
Blocking defects:
Non-blocking observations:
```

## 9. Merge policy

A control implementation may merge with desktop/automated coverage before hardware acceptance only when the PR remains explicit about the unverified XR gate and the roadmap permits that sequencing. A milestone cannot be marked XR-complete until the required manual hardware pass is recorded.
