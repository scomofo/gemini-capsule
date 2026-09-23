# Gemini Capsule — NASA Project Gemini VR Simulation

A precise, interactive VR simulation of the NASA Project Gemini spacecraft
built with Godot **4.4.1** and OpenXR.

Repository: [scomofo/gemini-capsule](https://github.com/scomofo/gemini-capsule).

![Archived command-pilot seat view of the M1 cabin blockout](docs/images/forward.png)

> Earlier command-pilot **blockout**, retained as a development reference.
> The current cockpit is rebuilt from NASM/SC-4 references; current seat and
> checklist captures are in CI's `seat-views` artifact. Crew-station geometry
> still includes provisional dimensions. Regenerate with `tools/screenshot.tscn`.

Start with the master plan: **[docs/PLAN.md](docs/PLAN.md)**.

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

Desktop rig: right-click to capture the mouse and look around, WASD/Q/E to
move the head within the seat volume, `R` recentre, `P` pause, `[` / `]`
time acceleration.

## Running it on the desktop (no headset)

The desktop rig is the primary path and is what CI exercises; a headset
only adds another input surface. Open the project in Godot 4.4.1 and
press Play, or run `godot4 --path .`. Without an OpenXR runtime the
console prints "no OpenXR runtime, using desktop rig" and the mission
starts in orbit coast at the command pilot's eye point with the spacecraft
powered (`mission.json` `orbit_start_controls`). To begin on the pad, open
the checklist with **C**, select **Prelaunch: electrical power**, choose
**Start on launch pad**, then confirm **Start new flight**. Save with **F5**
first if you want to keep your current flight.

| Input | Action |
|---|---|
| Right mouse button | Capture / release mouse look; WASD moves the head inside a small box around the seat |
| Left click / plain mouse wheel | Actuate the control under the cursor (cycle / up / down) |
| Z / Shift + mouse wheel | Inspect the pointed control / adjust desktop zoom up to about 9.5×; no switch actuation |
| Esc | Return from inspection; press again to release mouse look |
| I K, J L, U O | Attitude hand controller: pitch, yaw, roll; hold Shift for fine 10% input |
| T | Liftoff (pad start) |
| P, [ ] | Pause; time rate slower / faster |
| R | Recenter the head on the design eye point |
| C / Shift+C | Show or hide the checklist / select the next guide |
| N | Continue a reading step; physical actions and waits advance when observed |
| Find control | Aim and zoom at the current checklist control; the panel shows its live state |
| V, H | Window vignette; stabilised horizon aid |
| M | Wrist menu (recentre, eye height, comfort aids, time rate, checklist); in VR the left Menu button or the palm gesture |
| Point at a switch (desktop) / look at it (VR) | Tooltip with its name and position after half a second |
| F2 | Toggle full telemetry; the default readout shows mission time, phase and attitude rates |
| F5, F9 | Save / load a checkpoint |

The checklist opens on every start. Begin with **Start here: cockpit
familiarization**, then choose a mission guide from its list. Notes wait for
Continue, controls show their actual state, and condition steps wait for the
simulation. Drag the panel's left edge to resize it; scroll inside it for nearby
steps. [Follow the quick flying guide](docs/FLYING_WITH_CHECKLISTS.md) for desktop
and VR instructions, prerequisites and the available checklists.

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

Left click actuates the control under the cursor; mouse wheel pushes a
switch up or down. In VR, push a fingertip through a switch lever.
Attitude hand controller: `I`/`K` pitch, `J`/`L` yaw, `U`/`O` roll on the
keyboard, or the right thumbstick (pitch/yaw) and left thumbstick (roll)
in VR. Power the ACE (MAIN BATT 1 on, ACE POWER on) and select a mode on
the ATT CONTROL switch (DIRECT / PULSE / RATE CMD) to fly. `F5` saves a
checkpoint, `F9` restores it and restarts the selected checklist. `C` opens the guide, `V` toggles the
vignette, `H` the horizon aid. To begin on the pad, select **Prelaunch:
electrical power** in the guide, choose **Start on launch pad**, and confirm
**Start new flight**. Complete that checklist, then select **Launch and
insertion** and press `T` when it requests liftoff.

## Earth view and mission audio

The portholes now show NASA photographic Earth terrain, a separate cloud layer,
a blue atmospheric limb and a catalogued star field. The view follows the flight;
the default heads-up attitude can point the hatch windows toward space.

Press **C** and choose **Listen to mission recording (3:57)** in **MISSION AUDIO**,
or use wrist **ARCHIVE** in VR. This optional archive sample plays independently
of your flight; normal mission radio remains tied to GET and UHF power. One
historical pass is bundled so far. [Usage, sources and limits](docs/EARTH_AND_MISSION_AUDIO.md).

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
- M1 (cabin blockout and reach test): code complete. The cabin is
  generated from `src/cabin/cabin_datum.gd` (all values currently
  estimates); the reach test runs in CI; the first control chain (MAIN
  BATT switch → electrical system → bus lamp, CABIN LIGHTS → cabin light)
  works with fingertip touch in VR and click on desktop. Remaining:
  replace datum estimates with drawing values and verify window alignment
  against photographs. XR actuation is untested on a headset — see
  [VR_ACCEPTANCE.md](docs/VR_ACCEPTANCE.md).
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
