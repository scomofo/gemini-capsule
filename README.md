# Gemini Capsule — NASA Project Gemini VR Simulation

A precise, interactive VR simulation of the NASA Project Gemini spacecraft
built with Godot **4.4.1** and OpenXR.

Repository: [scomofo/gemini-capsule](https://github.com/scomofo/gemini-capsule).

![Archived command-pilot seat view of the M1 cabin blockout](docs/images/forward.png)

> Earlier command-pilot **blockout**, retained as a development reference.
> The current cockpit is rebuilt from NASM/SC-4 references; current seat and
> checklist captures are in CI's `seat-views` artifact. Crew-station geometry
> still includes provisional dimensions. Regenerate with `tools/screenshot.tscn`.

Press **F3** or select **Flight Ops** on the wrist menu to start or resume a flight.
[Flight operations](docs/OPERATIONS.md) covers time warp, readiness, Earth tracking,
landing estimates, radio, replay, emergency training and comfort controls.
[Orbital lab](docs/ORBITAL_LAB.md) includes seven mission exercises for one
or two people, including rendezvous, docking and EVA.

See [the project plan](docs/PLAN.md) for the longer-term development goals.

**Current product gates** (do these before more physics): headset
acceptance in [docs/VR_ACCEPTANCE.md](docs/VR_ACCEPTANCE.md) and M1C cabin
calibration. The screenshot above is already checked in; current CI also
renders the rebuilt cockpit and checklist. Details in
[docs/ROADMAP.md](docs/ROADMAP.md).

| Document | Contents |
|---|---|
| [docs/PLAN.md](docs/PLAN.md) | Goals, scope, approach to precision, tracks, risks |
| [docs/REFERENCE_SOURCES.md](docs/REFERENCE_SOURCES.md) | Drawings, manuals, data sources and provenance rules |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Project layout, scene tree, signal bus, systems |
| [docs/PHYSICS.md](docs/PHYSICS.md) | Orbital and attitude dynamics, re-entry, validation |
| [docs/COCKPIT_SPEC.md](docs/COCKPIT_SPEC.md) | Panel-by-panel control and display list |
| [docs/VR_INTERACTION.md](docs/VR_INTERACTION.md) | OpenXR input, switch manipulation, comfort |
| [docs/COCKPIT_FUNCTIONALITY_PASS.md](docs/COCKPIT_FUNCTIONALITY_PASS.md) | Installed switch actions, power behavior, and remaining subsystem limits |
| [docs/VR_ACCEPTANCE.md](docs/VR_ACCEPTANCE.md) | Headset pass/fail checklist (not CI) |
| [docs/HEADSET_RUN.md](docs/HEADSET_RUN.md) | How to run the headset gate and get the evidence record |
| [docs/HEADSET_SITTING_SHEET.md](docs/HEADSET_SITTING_SHEET.md) | One-page PC VR test sequence and capture list |
| [docs/ART_PIPELINE.md](docs/ART_PIPELINE.md) | Blender → glTF workflow, materials, budgets |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Milestones and acceptance criteria |
| [docs/M1_ACCEPTANCE.md](docs/M1_ACCEPTANCE.md) | M1 inspection checklist (desktop and VR) |

## Running

Requires **Godot 4.4.1** (standard / official build — the same zip CI
downloads). The project feature tag is `4.4`. Do not open this in 4.3.
Bump the version only when README, `project.godot`, and
`.github/workflows/ci.yml` (`GODOT_VERSION`) move together.

Open the project in the editor and press Play, or from the command line:

```
godot --path .            # runs scenes/main.tscn; uses OpenXR if a runtime is present, else the desktop rig
```

Both rigs start in **orbit coast** at the command pilot's design eye.
This is a practice orbit with estimated orientation. Starting on the pad
and flying through insertion gives a different ground track and lighting.
See [Visual fidelity](docs/VISUAL_FIDELITY.md) for capture conditions and limits.
The adapter sections and stacks supply the main bus, leaving the four
re-entry MAIN BATTERIES off. The [orbit preset](assets/data/missions/gemini_4/mission.json)
sets **OAMS CONTROL POWER** to **ATT** and **ATT CONTROL** to **RATE CMD**.
To see pitch and roll on the attitude indicator (FDAI), turn **PLATFORM**
from **OFF** through **CAGE** to **SEF**. Keep **AC POWER** at **IGS** and
the left **ATT IND** at **WITH FDI**. The FDAI's OFF flag should clear.

## Running in a headset

Start a PC OpenXR runtime before pressing Play. Check the console for
`OpenXR initialised` and `OpenXR session begun`. Press **B/Y** to recentre,
and open the left wrist menu with **Menu**. **CHECKLIST** toggles the
reading card. **READ CTRL** shows the live setting of the control you're
looking at or the current checklist target. Push a controller tip through
a switch lever to change it. Use the right thumbstick for pitch and yaw,
and the left thumbstick for roll.

For [headset acceptance](docs/HEADSET_RUN.md), use the centre pedestal
**OAMS CONTROL POWER** lever for the **ATT → OFF → ATT** check. Select
**MANUVR & ATT** for left-hand T-handle translation and restore **ATT**
afterward. Record the actual seated tracking mode, focus recovery and
shutdown on the headset. A saved run file alone cannot confirm these checks.

## Running it on the desktop (no headset)

Without an OpenXR runtime the console prints `no OpenXR runtime, using
desktop rig`. Start with **Start here: cockpit familiarization** in the
checklist. **Find control** zooms in on the current target. For the first
battery exercise, MAIN BATT 1 starts OFF, so the guide can advance straight
to ON. Follow the requested setting shown in the guide.

For a continuous flight, save your current flight with **F5** if you want to keep
it. Select **Full flight · Pad to splashdown**, choose **Start on launch pad**
and confirm **Start new flight**. Press **T** when the guide requests liftoff.
Follow the same checklist through parachute release.

The **Flight guide** opens in **Assisted** mode by default. Choose **Guided**
for automatic hints and 10× during eligible waits, or **Authentic** to hide
the aids. The first menu switches between **Checklist**, **Timeline**,
**Systems**, **Debrief**, **Audio** and **Retrofire**. Debrief includes checkpoint retry,
an optional surprise drill in orbit and a comparison with Gemini IV.

During retro preparation, **RETROFIRE INHIBITED** names the first electrical
blocker. Select **Checks** to see the four squibs and locate the affected
control. **HOLD** flags unfinished crew checks. **READY** means the manual
circuit and checks are clear. An armed automatic timer shows its countdown.
See [Flying with the checklist](docs/FLYING_WITH_CHECKLISTS.md).

| Input | Action |
|---|---|
| Right mouse button | Capture or release mouse look. WASD and Q/E move the head within the seat volume |
| Left click / plain mouse wheel | Actuate the control under the cursor (cycle / up / down) |
| Z / Shift + mouse wheel | Inspect the pointed control / adjust desktop zoom up to about 9.5×; no switch actuation |
| Esc | Return from inspection; press again to release mouse look |
| I K, J L, U O | Attitude hand controller: pitch, yaw, roll; hold Shift for fine 10% input |
| Alt + I/K, J/L, U/O | Translate forward/aft, left/right, up/down with OAMS CONTROL POWER at MANUVR & ATT |
| T | Liftoff (pad start) |
| P, [ ] | Pause; time rate slower / faster |
| R | Recenter the head on the design eye point |
| C / Shift+C | Show or hide the checklist / select the next guide |
| N | Continue a reading step, start a drill or clear a fault when the guide asks |
| Find control | Aim and zoom at the current checklist control; the panel shows its live state |
| V, H | Window vignette; stabilised horizon aid |
| M | Wrist menu (recentre, eye height, comfort aids, time rate, checklist); in VR the left Menu button or the palm gesture |
| Point at a switch (desktop) / look at it (VR) | Tooltip with its name and position after half a second |
| F2 | Toggle full telemetry; the default readout shows mission time, phase and attitude rates |
| F1 | Show the shortcut line again |
| F3 | Open or close flight operations. Use Pause to hold the live flight while reviewing it |
| F4 | Warp to the next orbital event or speed up the current eligible checklist wait. Press again to cancel |
| F5, F9 | Save / load your flight and checklist position. Automatic saves are separate |

The checklist opens by default. If a saved **AUTHENTIC** preference hides
it, press **C**. Switch and condition steps advance when the simulator
observes the required state. In the three [emergency drills](docs/FLYING_WITH_CHECKLISTS.md#emergency-drills),
use **N** or wrist **CONTINUE** to start and clear a simulated fault.
Opening a guide alone leaves the spacecraft unchanged.
Drag the panel's left edge to resize it or scroll to see nearby steps.
The [quick flying guide](docs/FLYING_WITH_CHECKLISTS.md) covers procedures
and their starting conditions.

Full telemetry (F2) includes main bus volts, altitude, speed, lat/lon, body
rates, ACE state, OAMS quantity, g-load and communication text.

## Layout

Project code lives in `src/`, `scenes/`, `assets/`, `docs/`, `tests/`,
and `tools/`. **`addons/gut/` is a vendored copy of
[GUT](https://github.com/bitwes/Gut)** (MIT). Ignore it when reading the
spacecraft. It exists so CI can run headless tests without an AssetLib
fetch.

## Tests

Run the complete local preflight (tool versions, Git LFS materialization,
Python checks, Godot import, and GUT) with:

```
python3 tools/preflight.py
```

Use `--check-only` to diagnose prerequisites without running tests, or
`--skip-gut` to stop after the Python checks and Godot import.

Unit tests use GUT and run headless in CI:

```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit
```

## Earth view and mission audio

The portholes now show NASA photographic Earth terrain, a separate cloud layer,
a blue atmospheric limb and a catalogued star field. The view follows the flight;
the default heads-up attitude can point the hatch windows toward space.

Open **C → Audio** to play nine action-labeled Gemini IV clips or the full
3:57 sample, turn subtitles on or off and replay the last transmission.
Six clips also play automatically in Assisted or Guided mode
on matching flight events with UHF powered at 1× outside blackout. Use
**Auto-play on flight events** or wrist **CALLS** to toggle them. Scheduled
passes still follow mission time. [Controls and sources](docs/EARTH_AND_MISSION_AUDIO.md).

## License

Simulation code and original documentation: [MIT](LICENSE). NASA reports
and other US Government works used as reference data are not copyrighted
in the United States; this project is not affiliated with NASA. Third-party
notices: [NOTICE](NOTICE).

## Topics

Suggested GitHub topics (Settings → General → Topics):
`godot`, `godot4`, `openxr`, `vr`, `gemini`, `nasa`, `spacecraft`,
`flight-simulation`, `gdscript`.

## Status

The roadmap in `docs/ROADMAP.md` is split into gated slices (M1A/B/C,
M2A–D, …); each slice carries a status line.

- M0 (project skeleton): done. OpenXR/desktop rigs, signal bus, simulation
  clock, unit and frame libraries, CI, reference library skeleton.
- M1 (cabin and reach) remains open. The installation cants and window
  size are sourced. The design eye, seat recline, reach and panel positions
  remain provisional. See [cabin calibration](docs/M1C_NEXT_STEPS.md)
  and [headset acceptance](docs/VR_ACCEPTANCE.md) for the independent
  geometry and hardware checks.
- M5C (performance and soak): headless part done. Perf monitor against
  the art budgets, two-hour soak, coast-step policy making 1000x usable.
- M5B (comfort and learning): partial. Vignette, horizon aid, authentic
  mode, control lock above 10x, checklist assist on the HUD.
- M5A (visual and audio pass): partial. Procedural placeholder audio
  driven by bus events, window plasma glow, instrument backlighting.
- M4E (Gemini IV procedure coverage): code complete at structural
  fidelity. Pad-to-splashdown scenario through the procedures, checkpoint
  fixtures per ladder step with resume, ground-station coverage and a
  CAPCOM script.
- M4D (re-entry, chutes, splashdown): code complete. Standard atmosphere,
  bank-steered lift with static stability, RE-ENT BANK selector, blackout
  and plasma proxies, drogue/main/landing attitude, splashdown; row 4
  software-validated.
- M4C (retrofire and entry interface): code complete. Four-motor retro
  sequence with delta-v, PLATFORM attitude hold with retro alignment,
  section jettisons, entry-interface detection; row 3 software-validated.
- M4B (mission sequencing and scripted launch): code complete. Phase
  state machine, scripted Titan II ascent with insertion handoff, event
  timer, JSON checkpoints with deterministic replay, data-driven
  procedure runner with the Gemini IV procedures in CI (nominal and the
  flown zero-lift entry).
- M4A (propulsion and ACE modes): code complete. Thruster ramp/tail-off
  with sub-step valve timing, propellant and tank pressure, mass/CG/inertia
  by configuration, the seven ATT CONTROL detents (DIRECT, PULSE, RATE CMD,
  RE-ENT RATE CMD, RE-ENT bank hold, PLATFORM; HORIZ SCAN has no control
  law), RCS ring selection. RCS geometry, masses/CG and the retro motors
  are source-backed; see ROADMAP.md for what is still estimated.
- M3D (electrical network): code complete. Data-driven Gemini bus
  topology with batteries, bus tie, breakers, loads, voltage sag, meter
  selector, and checklist procedure tests.
- M3B (data-driven panels): code complete. `assets/data/cockpit/controls.csv`
  and `channels.csv` generate and validate every control; malformed rows
  fail CI.
- M3A (control prefab library): code complete. Guarded / lever-lock /
  momentary toggles, rotary selector, pushbutton, circuit breaker, gauge,
  numeric display, flag indicator, lamp test; one of each on the panels.
- M2 (orbital dynamics): code complete. Double-precision RK4 propagator
  with J2, attitude dynamics with the thruster table, ACE in DIRECT /
  PULSE / RATE CMD, FDAI, Earth/Sun/Moon/stars around a fixed cabin with
  real window cutouts, Gemini IV mission file. PHYSICS.md validation
  targets 1, 2 and 5 pass in CI. Earth and star field are procedural
  placeholders pending the Blue Marble textures and the star catalogue.
