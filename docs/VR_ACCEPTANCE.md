# VR hardware acceptance

Desktop CI cannot tick this list. Record a pass on a real headset
before treating XR interaction as done. Copy the table into the PR
that claims the gate.

Target: PC VR, seated, OpenXR. Quest 2/3/Pro via Link or Air Link,
or any SteamVR runtime. Standalone Quest is v1.5, not this gate.

Godot build: **4.4.1 standard** (same pin as CI and README).

## Session

| # | Check | Pass? | Notes |
|---|---|---|---|
| S1 | OpenXR runtime is detected; `scenes/main.tscn` starts in the XR rig, not the desktop rig | | |
| S2 | Session start does not leave a black eye or a stuck loading overlay | | |
| S3 | Recentre (`R` on desktop, bound XR action once PR #45 lands) puts the tracked head on the command-pilot design eye without moving the cabin | | |
| S4 | Tracking origin stays seated (`LOCAL`). Standing up does not drag the capsule with the player | | |
| S5 | Clean session end / headset removal does not crash the editor or leak an OpenXR instance | | |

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
| A1 | MAIN BATT 1 flips only when a fingertip crosses the lever, never on hover | | |
| A2 | Same lever works with a controller tip if hand tracking is off | | |
| A3 | ACE POWER on + ATT CONTROL to RATE CMD + right thumbstick pitches the FDAI | | |
| A4 | Left thumbstick rolls. No accidental translation of the player | | |
| A5 | Circuit breaker pull is a deliberate pull, not a brush | | |
| A6 | Rotary selector steps by detent, not by continuous twist noise | | |

## Comfort

| # | Check | Pass? | Notes |
|---|---|---|---|
| C1 | Cabin stays the fixed frame; only the window world moves | | |
| C2 | `V` vignette reduces window FOV at high body rate without touching the camera rig | | |
| C3 | `H` horizon aid is optional and off by default | | |
| C4 | Time accel above 10× locks attitude input (authentic / comfort rule) | | |
| C5 | 10 minutes of orbital coast at 1× produces no nausea report from the tester | | |

## Recording the pass

- Headset + runtime + Godot version + date
- Two seat-view captures: panels forward, window Earth limb (`tools/screenshot.tscn` on desktop; headset photo is acceptable for XR)
- Any fail row becomes an issue, not a footnote on a physics PR

This file is the M1B hardware gate and the continuous “VR hardware”
track in ROADMAP.md. M1C (sourced geometry) is a separate gate.
