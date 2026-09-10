# Gemini Capsule VR Simulation — Project Plan

Goal: a physically and visually accurate, interactive VR simulation of the
NASA Project Gemini spacecraft (1965–1966), built in **Godot 4.4.1** using the
**OpenXR** runtime, targeting PC VR first (Quest via Link / SteamVR) with a
later standalone Quest build.

"Precise" is the driving requirement. It means three things, in priority
order:

1. **Dimensional accuracy** of the cabin, hatches, windows, ejection seats,
   and instrument panels, to within roughly 1 cm, so a Gemini astronaut would
   recognise the layout and reach.
2. **Functional accuracy** of controls and displays: switches, circuit
   breakers, the attitude hand controller, the 8-ball Flight Director
   Attitude Indicator (FDAI), event timer, and the sequence of a real
   mission phase (e.g. launch, orbital attitude control, retrofire, re-entry).
3. **Dynamic accuracy** of the vehicle: orbital mechanics, OAMS/RCS thruster
   response, mass properties, and re-entry lift-vector control.

Visual fidelity is important but is subordinate to the three above.

This document is the master plan. Supporting documents:

| Document | Purpose |
|---|---|
| [docs/REFERENCE_SOURCES.md](REFERENCE_SOURCES.md) | Where to obtain drawings, manuals, photos, and data |
| [docs/ARCHITECTURE.md](ARCHITECTURE.md) | Godot project structure, scene tree, systems design |
| [docs/PHYSICS.md](PHYSICS.md) | Flight-dynamics model and numerical approach |
| [docs/COCKPIT_SPEC.md](COCKPIT_SPEC.md) | Panel-by-panel list of controls and displays to model |
| [docs/VR_INTERACTION.md](VR_INTERACTION.md) | Hand tracking, grabbing, switch manipulation, comfort |
| [docs/VR_ACCEPTANCE.md](VR_ACCEPTANCE.md) | Headset pass/fail checklist (not CI) |
| [docs/ART_PIPELINE.md](ART_PIPELINE.md) | Modelling, texturing, and import conventions |
| [docs/ROADMAP.md](ROADMAP.md) | Milestones and acceptance criteria |

---

## 1. Scope

### In scope (v1.0)

- Full interior of the **re-entry module** cabin: both seats, both hatches,
  both windows, all three main panel regions (left, centre, right), overhead
  and pedestal panels, circuit breaker panels.
- Exterior of the complete spacecraft (re-entry module + adapter section) as
  seen through the windows and in an external "free camera" mode.
- A single crew position (command pilot, left seat) fully interactive;
  the pilot seat (right) visually complete with the panel functional but
  reached from the left seat only where physically plausible.
- Mission phases: pad, launch (Titan II GLV, scripted), orbital insertion,
  orbital coast with attitude control, retrofire, re-entry, drogue/main
  chute, splashdown.
- Systems: electrical (basic bus model), OAMS and RCS propellant and
  thrusters, IMU/attitude reference, ECS (cabin pressure and O2, simplified),
  communications (audio playback of scripted CAPCOM calls).
- Earth, Sun, Moon, and star field with correct orbital geometry for a chosen
  historical mission (Gemini 4 as the reference mission: 3-day flight, simple
  orbit, first US EVA; Gemini 6/7 rendezvous is a stretch goal).

### Out of scope (v1.0)

- Rendezvous and docking with the Agena target vehicle (v2.0).
- EVA outside the capsule (v2.0).
- Multiplayer two-crew operation (v2.0).
- Full fault/failure injection and emergency procedures beyond ejection
  and abort modes (partial in v1.5).

## 2. Ground rules

- **Units**: SI internally (metres, kilograms, seconds, radians). Cockpit
  instruments display in the original Imperial units (ft/s, nautical miles,
  psia, °F) because that is what the real panels showed.
- **Coordinate frames** are named and documented once (see PHYSICS.md):
  ECI (J2000), ECEF, LVLH, body. Every script that takes a vector states
  its frame in the parameter name (`v_body`, `pos_eci`).
- **Source of truth for geometry** is the drawing set, not photographs.
  Photographs resolve ambiguity; drawings decide dimensions.
- **Every modelled control is traceable** to a line in COCKPIT_SPEC.md,
  which in turn cites the panel drawing or Familiarization Manual page it
  came from.
- **The simulation runs without VR** (desktop fallback with mouse look and
  click) so that systems work can be tested in CI and by contributors
  without headsets.
- **Godot version**: **4.4.1** official/standard build. That is the
  version CI downloads (`GODOT_VERSION` in `.github/workflows/ci.yml`)
  and the feature tag in `project.godot` is `4.4`. Do not open the
  project in 4.3. Bump only when README, `project.godot`, and CI move
  together. GDScript for gameplay and UI; C# or a GDExtension (C++/Rust)
  only for the numerical propagator if profiling shows GDScript is too
  slow.

## 3. Work breakdown

The project splits into six parallel tracks. Each track has an owner-able
directory in the repo and its own document.

### Track A — Research and reference library
Collect and index the primary sources (drawings, manuals, photos, mission
transcripts). Produce the dimensional datum sheet and the cockpit
specification. This track gates everything else and starts first.
→ REFERENCE_SOURCES.md, COCKPIT_SPEC.md

### Track B — Art: exterior and interior geometry
Blender modelling from drawings, textured in PBR, exported as glTF. Deliver
in stages: blockout → structural → panels → detail props.
→ ART_PIPELINE.md

### Track C — Cockpit systems
Data-driven control/display framework: every switch, breaker, gauge, and
light is an instance of a small set of reusable scenes bound to a systems
"bus". Electrical, propulsion, ECS, guidance simulated as discrete-time
state machines.
→ ARCHITECTURE.md §4

### Track D — Flight dynamics
Orbital propagator, 6-DOF rigid-body attitude dynamics with thruster
modelling, atmospheric re-entry with lift, parachute phases. Runs in a
fixed-step loop decoupled from render frame rate.
→ PHYSICS.md

### Track E — VR interaction and comfort
OpenXR setup, hand/controller input, grab and switch manipulation,
seated-play calibration, comfort settings, desktop fallback.
→ VR_INTERACTION.md, VR_ACCEPTANCE.md

### Track F — World and environment
Earth (day/night, clouds, atmosphere), star catalogue, Sun/Moon, launch
site and ocean recovery area, lighting inside the cabin from external
sources.
→ ARCHITECTURE.md §6

## 4. Approach to "precision"

### 4.1 Geometry
1. Establish a **master datum**: the spacecraft X-axis (longitudinal) with
   station numbers in inches as used in the McDonnell drawings. All
   sub-models are placed relative to this datum, never eyeballed.
2. Model the **pressure vessel and structural frames** first from the
   inboard profile drawing. Windows, hatches, and seat rails hang off this.
3. Model **panels as flat plates at documented angles** and populate them
   from the panel layout drawings with the exact switch positions. Use a
   Blender script to place controls from a CSV (COCKPIT_SPEC.md is exported
   to that CSV) so that layout is data, not hand placement.
4. Validate: overlay orthographic renders of the model on the drawings;
   compare against photographs from known camera positions.

### 4.2 Systems
1. Each system is a GDScript `Resource` describing state and a `Node` that
   ticks it. All values are SI floats; instruments convert to display units.
2. Switch → bus → system → instrument is one-directional data flow through
   a signal bus so that adding a control never requires editing the system.
3. Use the mission checklists and the Familiarization Manual to write
   **automated procedure tests**: a script flips switches in checklist order
   and asserts system states. These are the unit tests of "functional
   accuracy".

### 4.3 Dynamics
1. Reproduce the published Gemini orbital parameters for the reference
   mission (Gemini 4: ~162 × 282 km, 32.5° inclination) and the known
   retrofire ΔV and re-entry timeline.
2. Thruster geometry, thrust, and Isp from the propulsion section of the
   Familiarization Manual; mass properties from the mission press kit and
   post-flight reports.
3. Compare simulated hand-controller response (deg/s per second) with the
   documented rate command modes (Rate Command, Direct, Pulse, Re-entry
   Rate Command).

## 5. Team and tooling

Minimum viable team: one Godot developer, one 3D artist, one researcher /
systems author. The tracks are designed so a single person can also work
them sequentially.

- Godot **4.4.1**, Blender 4.x, Git LFS for binary assets.
- GUT (Godot Unit Test) for GDScript tests; run headless in CI. The runner
  is vendored under `addons/gut/` — ignore that tree when reading the sim.
- A `tools/` directory with Python scripts for CSV → scene generation,
  drawing overlay comparison, and orbit reference checks.

## 6. Risks

| Risk | Mitigation |
|---|---|
| Incomplete drawing coverage for some panels | Fall back to photogrammetry from museum exhibits; document confidence level per panel in COCKPIT_SPEC |
| Physics precision in GDScript / float32 | Propagate in float64 (GDScript floats are 64-bit); render with floating origin |
| VR comfort in a spinning capsule | Cabin-relative rendering: the player's frame of reference is the cabin, and the world moves; add optional vignette and stabilised horizon |
| Scope creep from mission realism | Strict phase list in ROADMAP; new phases only after v1.0 |
| Asset licensing | Only public-domain NASA material and original art; record provenance for every reference file |

## 7. Getting started (first two weeks)

1. Create the Godot project skeleton per ARCHITECTURE.md with the OpenXR
   template running on a headset and the desktop fallback.
2. Start the reference library and datum sheet (Track A).
3. Blockout the cabin from the inboard profile with primitive geometry and
   sit in it in VR. Check reach and eye position against the documented
   design eye point before any detail modelling starts.
4. Implement the signal bus and one complete control chain: a toggle
   switch → electrical bus → a panel lamp. Everything else follows the same
   pattern.
