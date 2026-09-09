# Architecture

## 1. Repository layout

```
GodotVR/
  project.godot
  addons/
    godot-xr-tools/        # Grabbing, hand poses, comfort, pointer (MIT)
    gut/                   # Unit test framework
  assets/
    models/                # glTF exports from Blender (LFS)
    textures/              # PBR sets (LFS)
    audio/                 # Switch clicks, thruster sounds, CAPCOM audio
    data/
      cockpit/             # CSV/JSON describing every control and display
      missions/            # Mission profiles (orbit, events, timeline)
      stars/               # Star catalogue (binary)
  scenes/
    main.tscn              # Entry point; chooses VR or desktop rig
    spacecraft/
      spacecraft.tscn      # Root RigidBody-like node for the vehicle
      reentry_module.tscn
      adapter.tscn
      cabin/
        cabin.tscn         # Interior with all panels instanced
        panels/            # One scene per panel region
    controls/              # Reusable control prefabs (toggle, rotary, breaker…)
    instruments/           # Reusable display prefabs (gauge, fdai, lamp…)
    player/
      xr_rig.tscn          # OpenXR origin, camera, hands
      desktop_rig.tscn     # Mouse/keyboard fallback
    world/
      earth.tscn
      sky.tscn
      sun_moon.tscn
  src/
    core/                  # Signal bus, time, units, frames
    systems/               # Electrical, OAMS, RCS, ECS, guidance, comms
    dynamics/              # Orbital propagator, attitude, atmosphere, chutes
    controls/              # Scripts for control prefabs
    instruments/           # Scripts for instrument prefabs
    mission/               # Phase state machine, events, checklists
    ui/                    # Desktop and in-VR menus
  tools/                   # Python: CSV → scene generation, drawing overlays
  tests/                   # GUT tests
  reference/               # LFS: drawings, manuals, photos (see REFERENCE_SOURCES.md)
  docs/
```

## 2. Scene tree at runtime

```
Main
├── SimClock                (fixed-step driver, time acceleration)
├── World
│   ├── Earth               (floating-origin rendered, ECEF-rotated)
│   ├── Sky                 (star sphere, Sun, Moon)
│   └── Spacecraft          (visual root; pose comes from Dynamics)
│       ├── ReentryModule
│       │   └── Cabin
│       │       ├── Panels/…  (controls and instruments)
│       │       ├── Seats
│       │       └── Hatches
│       └── Adapter
├── Dynamics                (state: pos/vel ECI, quaternion, rates; not a Node3D)
├── Systems                 (electrical, propulsion, ECS, guidance, comms)
├── Mission                 (phase state machine, scripted events, CAPCOM)
└── Player                  (XRRig or DesktopRig; child of Cabin at design eye point)
```

Key decision: **the player and cabin are the rendering reference frame.**
The Spacecraft visual node stays at the origin with identity rotation; the
World (Earth, sky, Sun) is transformed by the inverse of the spacecraft's
attitude and position each frame. This eliminates float precision problems
in the cabin, keeps VR comfortable, and means the cabin geometry never moves
relative to the tracking space.

## 3. Core: signal bus and data model

`src/core/bus.gd` is an autoload holding a dictionary of named channels:

```gdscript
# Writers
Bus.set_value("elec.main_bus_a.volts", 28.1)
# Readers
Bus.get_value("elec.main_bus_a.volts")
# Subscribers
Bus.subscribe("oams.prop.remaining_kg", _on_prop_changed)
```

Channel names are namespaced `system.component.quantity` and are listed in
`assets/data/cockpit/channels.csv` with units and range. Controls publish;
systems read control channels and publish state; instruments subscribe.
No node holds a reference to another system.

Units: `src/core/units.gd` provides SI ↔ display conversions. Instruments
declare their display unit; conversion happens at the instrument.

## 4. Cockpit systems

### 4.0 Layout data

`assets/data/cockpit/controls.csv` places every control and display: panel
name (from `CabinDatum`), prefab type, mm offset and rotation in the panel
plane, bus channel, prefab parameters, `spec_id`, source and confidence.
`assets/data/cockpit/channels.csv` registers every bus channel. `CockpitLayout`
(`src/cabin/cockpit_layout.gd`) validates both and builds the nodes with
lettering; `main.gd` calls it and pushes any validation error to the log.

### 4.1 Controls (`scenes/controls/`)

| Prefab | Parameters | Publishes |
|---|---|---|
| `toggle_switch` | positions (2 or 3), momentary positions, guarded, lever_lock | integer position |
| `rotary_switch` | positions, labels, detent_deg, start_angle_deg | integer position |
| `pushbutton` | latching/momentary, lamp_channel | bool |
| `circuit_breaker` | rated_amps; push closes, pull opens | bool closed |
| `hand_controller` | 3-axis attitude, detent, breakout force | Vector3 command (−1..1) |
| `translation_controller` | 3-axis with pushbutton | Vector3 |
| `thumbwheel` | range, resolution | float |
| `hatch_handle`, `seat_adjust`, `d_ring` | mechanical | events |

Each control scene extends `ControlBase` (`src/interaction/control_base.gd`):
a `Touch` Area3D that fingertip `Interactor`s cross, a `_touch_direction()`
rule mapping the finger's local velocity to an actuation (vertical crossing
for toggles, horizontal for rotaries, into-the-panel for buttons and
breakers), `actuate(dir)` / `release()` for the far-field pointer, and the
bus channel it publishes. Audio is added in M5A.

### 4.2 Instruments (`scenes/instruments/`)

| Prefab | Notes |
|---|---|
| `fdai` | 8-ball: a textured sphere driven by a quaternion, with rate needles and attitude error needles. Rendered as a 3D mesh, not a texture. |
| `gauge_round` | One or two real needles; channel → `Units.convert(converter)` → linear or `Curve` calibration → sweep; parks at min when unpowered |
| `numeric_display` | `Label3D` readout with printf format and unit conversion; blank when unpowered |
| `flag_indicator` | Two-state flag (OFF / barber pole) from a bool or thresholded float, optionally inverted |
| `lamp` | Emissive material intensity from a bool/float channel; `sys.lamp_test` lights every lamp |
| `event_timer`, `elapsed_time` | Mechanical-drum digit display |
| `ivi` | Incremental Velocity Indicator (three-axis ΔV counters) |
| `mdiu` | Manual Data Insertion Unit keyboard and readout (Gemini onboard computer interface) |
| `attitude_rate_indicator` | Cross-pointer |

All instruments are 3D geometry with SubViewport textures only where a real
device had a flat display (the MDIU readout). Gauges use real needle meshes
so they read correctly at VR viewing angles and parallax.

### 4.3 Systems (`src/systems/`)

Each system is a `Node` with `tick(dt)` called by `SimClock` at a fixed
rate (default 50 Hz), reading control channels and publishing state.

- **Electrical**: topology from `assets/data/spacecraft/electrical.json`:
  sources (batteries on Gemini 3/4; fuel cells later) feed buses (Main,
  Common Control) through switches, ties parallel buses, loads hang off
  buses through breakers and switches. Paralleled Thevenin sources under
  the connected load current give voltage sag; buses, sources and loads
  publish `elec.bus.*`, `elec.source.*`, `elec.load.*.powered`. Pulling
  the right breaker kills the right instrument.
- **OAMS** (Orbit Attitude and Maneuver System): 16 thrusters in the
  adapter (8 attitude at 25 lbf, 8 manoeuvre at 85/100 lbf), propellant
  mass, pressurant, thruster selection logic per hand-controller mode.
- **RCS** (Re-entry Control System): two rings of 8 thrusters at 25 lbf on
  the re-entry module, independent A/B rings.
- **Guidance and control**: IMU (platform alignment, drift), attitude
  control electronics modes (Rate Command, Direct, Pulse, Re-entry,
  Re-entry Rate Command, Horizon Scan, Platform), horizon sensors, the
  onboard computer as a black box exposing the modes used in v1.0
  (pre-launch, ascent backup, orbit navigation, re-entry).
- **ECS**: cabin pressure, suit loop, O2 quantity, cabin temperature.
  Simplified thermodynamics; enough for the gauges to read right and
  for a cabin leak scenario.
- **Retro/Sequencing**: retro rocket firing sequence (four solid motors
  ridge-fired at 5.5 s intervals), adapter separation, drogue/pilot/main
  chute deploy, landing attitude (two-point suspension), hatch/landing
  sequences with the correct fuse-timed automatic steps.
- **Comms**: UHF audio playback keyed to mission elapsed time and ground
  station coverage windows; squelch/volume controls live.

## 5. Dynamics (`src/dynamics/`)

See PHYSICS.md. The dynamics module owns the truth state and exposes it on
the bus. It never touches nodes; a `SpacecraftPresenter` reads the state
and updates the World transform.

## 6. World

- **Earth**: an ellipsoid mesh with quadtree LOD or a high-resolution
  sphere; day/night textures blended by Sun direction; cloud layer; a
  scattering-based atmosphere shader for the limb (the Earth limb through
  the Gemini window is the defining visual). Rendered with a floating
  origin: Earth is positioned at `-pos_eci` rotated into the cabin frame,
  with distances scaled if needed to stay within float32 precision (a
  1:1000 world scale for far objects, with the near cabin at 1:1).
- **Sky**: star sphere from the catalogue, correct magnitudes, no
  twinkling; Sun as a directional light with a bloomed disc; Moon with
  phase.
- **Lighting**: directional sunlight passes through the windows; cabin
  floodlights and instrument backlighting are real light sources or
  emissive materials. Use Godot's SDFGI or baked lightmaps for the cabin
  with sunlight as the dynamic component.

## 7. Time

`SimClock` provides:
- Ground Elapsed Time (GET) as the mission's master clock.
- Fixed-step accumulator (dt = 1/50 s dynamics; sub-stepped inside the
  propagator).
- Time acceleration (1×, 10×, 100×, 1000×) for orbital coasting; controls
  are disabled above 10× except via the mission event list.
- Pause.

## 8. Desktop fallback

`DesktopRig` provides the same interaction API (a "pointer" that can grab,
click, and drag) so all controls work with a mouse. This is required for
CI tests and for contributors without headsets.

## 9. Testing

- `tests/unit/` — GUT tests for units, frames, propagator (against
  reference orbits), electrical bus logic.
- `tests/procedures/` — checklist-driven tests: load a mission at a phase,
  execute a checklist from `assets/data/missions/*/checklists/`, assert bus
  states.
- CI: headless Godot (`godot --headless -s addons/gut/gut_cmdln.gd`) on
  every push.
