# Architecture

## 1. Repository layout

```
gemini-capsule/
  project.godot
  export_presets.cfg          # Quest + desktop presets; relative build/ outputs only
  openxr_action_map.tres
  addons/
    gut/                      # Unit test framework (vendored; the OpenXR vendors
                              # plugin is installed by CI, not committed)
  assets/
    audio/                    # Switch clicks, thruster sounds, CAPCOM audio
    data/
      art/                    # Asset manifests (m5a_asset_manifest.json)
      cockpit/                # CSV/JSON describing every control and display
      environment/
      missions/               # Mission profiles (orbit, events, timeline)
      presentation/           # World/media asset registry
      spacecraft/
      tutorials/
    models/                   # glTF exports from Blender (LFS)
    textures/                 # PBR sets (LFS)
  scenes/
    main.tscn                 # Entry point; chooses VR or desktop rig
    cabin/
      cabin_blockout.tscn     # Interior blockout with panels instanced
    controls/                 # Reusable control prefabs; scripts co-located
                              # (toggle_switch.gd next to toggle_switch.tscn)
    instruments/              # Reusable display prefabs; scripts co-located
    player/
      xr_rig.tscn             # OpenXR origin, camera, hands
      desktop_rig.tscn        # Mouse/keyboard fallback
    world/
      world.tscn              # Earth, sky, Sun/Moon presentation
  src/
    cabin/                    # Data-driven layout, datum, structure
    computer/                 # OBC CPU emulator
    core/                     # Signal bus, time, units, frames
    dynamics/                 # Orbital propagator, attitude, atmosphere
    interaction/              # Control base, hand tracking, desktop rig
    mission/                  # Phase state machine, events, checklists
    presentation/             # Audio director, checklist UI, wrist menu, perf
    qa/
    systems/                  # Electrical, OAMS, RCS, ECS, guidance, comms
  tools/                      # Python + GDScript: material authoring, reference
                              # ingest, panel QA, screenshot/media acceptance
  tests/
    fixtures/
    procedures/
    python/                   # unittest suite; runs in CI without the engine
    scenarios/
    unit/                     # GUT tests; need the Godot engine
  reference/                  # Drawings, manuals, photos (see REFERENCE_SOURCES.md)
  docs/
  art/                        # Blender sources, material measurements, audio provenance
```

## 2. Scene tree at runtime

```
Main
├── SimClock                (fixed-step driver, time acceleration)
├── World                   (presentation only)
│   ├── Earth               (floating-origin rendered, ECEF-rotated)
│   ├── Sky                 (star sphere, Sun, Moon)
│   └── Spacecraft          (visual root; cabin remains at local origin)
│       ├── ReentryModule
│       │   └── Cabin
│       │       ├── Panels/…  (controls and instruments)
│       │       ├── Seats
│       │       └── Hatches
│       └── Adapter
├── Dynamics                (truth: pos/vel ECI, quaternion, rates; not Node3D truth)
├── Systems                 (electrical, propulsion, ECS, guidance, comms)
├── Mission                 (phase state machine, scripted events, CAPCOM)
├── HistoricalComms         (archived pass/exchange schedule derived from GET)
└── Player                  (XRRig or DesktopRig; child of Cabin at design eye point)
```

Key decision: **the player and cabin are the rendering reference frame.**
The Spacecraft visual node stays at the origin with identity rotation; the
World (Earth, sky, Sun) is transformed by the inverse of the spacecraft's
attitude and position each frame. This eliminates float precision problems
in the cabin, keeps VR comfortable, and means the cabin geometry never moves
relative to the tracking space.

No `Node3D` transform is authoritative spacecraft state. Dynamics truth is
numeric state in `src/dynamics/`; presentation consumes that state.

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

### 3.1 Bus ownership rules

The Bus is a transport and observation surface, **not the canonical save-state
store**.

- Every state channel has exactly one authoritative writer at a given runtime
  configuration. Multiple readers/subscribers are expected.
- Control-command channels are owned by the corresponding control/input
  adapter. System-state channels are owned by the system. Dynamics-state
  channels are owned by Dynamics.
- Derived presentation channels may be produced by an adapter, but must never
  feed back into the truth owner unless that dependency is explicitly part of
  the simulation design.
- A subsystem must not read back its own published state to recover internal
  truth after a reset. Its internal state is authoritative; it republishes the
  Bus after initialization or restore.
- Channel names are API. Renames require a migration or a coordinated change
  to generated cockpit data, tests, checklists and save/replay schema.

Recommended channel categories:

```
ctl.*       crew/input commands
mission.*   mission phase/event state
seq.*       sequencer commands/state
sys.*       cross-system status/annunciators
elec.*      electrical truth
oams.*      OAMS truth
rcs.*       RCS truth
ecs.*       ECS truth
guid.*      guidance/IMU/computer truth
dyn.*       dynamics truth
present.*   optional presentation-only derived values
```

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
| `switch_breaker` | rated_amps, face_style; lever up closes (ON), down opens (OFF) | bool closed |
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

Each system owns its internal truth and exposes explicit lifecycle methods.
At minimum a system should support:

```gdscript
initialize(config)
tick(dt)
snapshot() -> Dictionary
restore(snapshot: Dictionary)
publish_state()
```

`tick(dt)` is called from the fixed-step simulation loop, not directly from
render `_process()`.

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
  fired at documented intervals), adapter separation, drogue/pilot/main
  chute deploy, landing attitude (two-point suspension), hatch/landing
  sequences with fuse-timed automatic steps.
- **Comms**: UHF audio playback keyed to mission elapsed time and ground
  station coverage windows; squelch/volume controls live.

## 5. Dynamics (`src/dynamics/`)

See PHYSICS.md. The dynamics module owns the truth state and exposes it on
the bus. It never touches presentation nodes; a presenter reads state and
updates World transforms.

Dynamics must implement the same snapshot/restore contract as systems. The
serialized representation uses explicit scalar/array fields rather than
Godot node transforms or object references.

## 6. World

- **Earth**: an ellipsoid mesh with quadtree LOD or a high-resolution
  sphere; day/night textures blended by Sun direction; cloud layer; a
  scattering-based atmosphere shader for the limb (the Earth limb through
  the Gemini window is the defining visual). Rendered with a floating
  origin: Earth is positioned from `pos_eci` transformed into the cabin
  frame, with distances scaled if needed to stay within float32 precision
  (for example 1:1000 for far objects, with the cabin at 1:1).
- **Sky**: star sphere from the catalogue, correct magnitudes, no
  twinkling; Sun as a directional light with a bloomed disc; Moon with
  phase.
- **Lighting**: directional sunlight passes through the windows; cabin
  floodlights and instrument backlighting are real light sources or
  emissive materials. Use the cheapest technique that meets ART_PIPELINE.md
  frame-time and readability gates.

World/presenter code is deliberately disposable relative to truth state: a
save may be restored with the renderer unloaded, a different LOD selected,
or no XR runtime present, and the mission result must be unchanged.

## 7. Time and fixed-step execution

`SimClock` provides:
- Ground Elapsed Time (GET) as the mission's master clock.
- Fixed-step accumulator (nominal 1/50 s systems step; dynamics may sub-step).
- Time acceleration (1×, 10×, 100×, 1000×) for orbital coasting; controls
  are disabled above the roadmap-defined interactive threshold except via
  mission/event controls.
- Pause.

### 7.1 Deterministic tick phases

A fixed simulation step follows a stable order. The exact implementation may
be optimized later, but the dependency order must remain explicit:

1. **Capture commands** — control/input state for this step is frozen.
2. **Apply mission events** — time/phase events that become effective at this
   GET are applied exactly once.
3. **Command systems** — electrical/sequencing/guidance interpret commands and
   produce actuator demands.
4. **Integrate dynamics** — forces/torques are integrated for the step.
5. **Advance dependent systems** — propellant, ECS, timers and derived system
   state advance from the resulting truth.
6. **Publish Bus state** — truth owners publish their completed-step snapshot.
7. **Present** — instruments, audio and world rendering consume published
   state outside the truth update.

Tests must not depend on scene-tree child order or subscriber registration
order.

Implementation: `SimClock.add_ticker(callback, stage)` with
`SimClock.Stage` = INPUT, MISSION, POWER_GUIDANCE, SYSTEMS, DYNAMICS,
DEPENDENT; each truth owner registers itself in its stage and the clock
runs the stages in order every fixed step (`tests/unit/test_tick_stages.gd`
proves order independence and that a retro motor fired by the sequencer
acts on dynamics within the same step). If two systems have a real cyclic dependency, resolve it with an
explicit staged calculation rather than incidental signal timing.

## 8. Desktop fallback

`DesktopRig` provides the same interaction API (a pointer that can grab,
click, and drag) so all controls work with a mouse. This is required for
CI tests and for contributors without headsets.

Desktop and XR interactions must publish the same control command channels;
there is no separate desktop simulation path.

## 9. Testing

- `tests/unit/` — pure subsystem and math tests.
- `tests/procedures/` — checklist-driven tests: load a mission at a phase,
  execute procedure actions, assert bus/system/mission state.
- `tests/scenarios/` — longer cross-system sequences such as insertion →
  attitude maneuver → coast → retro preparation.
- CI: headless Godot on every push.

See `MISSION_PROCEDURE_TESTING.md`, `PHYSICS.md`, `VR_ACCEPTANCE.md` and
`COCKPIT_DATA_CONTRACT.md` for domain-specific acceptance rules.

## 10. Runtime ownership and lifecycle

The simulator has one owner for each category of truth:

| Truth | Owner | May be reconstructed from presentation? |
|---|---|---|
| GET, time rate, pause | `SimClock` | No |
| Mission identity, phase, event cursor | `Mission` | No |
| ECI position/velocity, attitude, rates, mass | `Dynamics` | No |
| Electrical/OAMS/RCS/ECS/guidance state | corresponding system | No |
| Latched cockpit control positions | control state / mission snapshot | No |
| Bus values | published projection of owners | Yes, by republishing |
| Instrument needle/flag transforms | instrument presenter | Yes |
| Earth/Sun/Moon visual transforms | world presenter | Yes |
| XR head/hand tracking pose | XR runtime/player | Not mission state |
| UI/menu state | UI | Not mission state unless explicitly gameplay-affecting |

### 10.1 Startup

Normal startup order:

1. Load configuration and generated data schemas.
2. Validate mission/profile versions and required reference/data IDs.
3. Reset transient Bus subscriptions/values.
4. Construct truth owners (clock, mission, dynamics, systems).
5. Initialize truth owners from mission defaults **or** restore a snapshot.
6. Publish a complete initial Bus state.
7. Instantiate/connect presentation and player interaction.
8. Begin fixed-step execution.

A presentation node must tolerate subscribing after initial publication; the
Bus subscription API should immediately supply the current value when one
exists.

### 10.2 Phase transitions

Mission phase transitions are transactions. A transition must define:

- entry preconditions;
- one-time events/separations;
- configuration changes (mass properties, available systems, geometry state);
- timers/event cursors started or cancelled;
- resulting phase ID;
- observable completion conditions.

Do not encode a phase transition as scattered scene-tree side effects.
Mission owns the transition; affected truth owners receive explicit commands
or restore/configuration updates.

### 10.3 Shutdown/reload

Mission reload must be possible without restarting the Godot process:

1. pause SimClock;
2. disconnect transient interaction/presentation subscriptions if needed;
3. clear mission-scoped events and Bus values;
4. reset/restore truth owners;
5. republish initial state;
6. re-enable presentation and input.

This is also the basis of repeatable procedure tests.

## 11. Save, checkpoint and deterministic replay contract

Save/checkpoint support is an architecture requirement from M2 onward, even
if player-facing save UI arrives later. The objective is reproducible testing,
fast mission-phase iteration, fault scenarios and future multiplayer/replay.

### 11.1 Snapshot envelope

A snapshot contains at least:

```json
{
  "schema_version": 1,
  "mission_id": "gemini_4",
  "mission_data_version": "...",
  "get_s": 12345.0,
  "time_rate": 1.0,
  "phase": "orbit_coast",
  "event_cursor": "...",
  "random_seed": 1234,
  "dynamics": {},
  "systems": {},
  "controls": {}
}
```

Exact field schemas live beside the owning subsystem and are versioned.

### 11.2 What must be serialized

- all values required for future dynamics to be identical after restore;
- mission phase and pending event/timer state;
- system truth including quantities, latches, fault state and sequencer state;
- latched/multi-position cockpit control state that affects simulation;
- deterministic random seed/state for any stochastic behavior.

### 11.3 What must not be serialized as truth

- Node paths, instance IDs or scene-tree object references;
- instrument mesh rotations, lamp material state or animation progress that
  can be reconstructed from truth;
- Earth/star visual transforms or floating-origin offsets;
- XR headset/controller tracking transforms;
- caches and debug overlays.

### 11.4 Restore order

Restore is two-phase:

1. **Load truth** while paused: clock/mission → dynamics → systems → controls.
2. **Reconcile/publish**: resolve derived values, republish Bus state, then let
   presenters/instruments update.

No subsystem may tick between partial truth restores. Implementation:
`SimRuntime.restore()` finishes phase 2 by calling `publish_state()` on every
system that defines it, otherwise `tick(0.0)`, before unpausing; a `tick`
with zero dt must publish without changing truth (no charge drawn, no timer
advanced), and a system whose tick has any other side effect (the ACE arms
pulse timers, the ground network delivers calls, guidance consumes the
START COMP edge) must define `publish_state()` instead, or replay after a
restore diverges from the uninterrupted run. Presentation therefore never sees defaults between a restore and
the next step.

### 11.5 Determinism gate

For a deterministic scenario:

1. run to GET `T1` and save snapshot `S`;
2. continue to `T2` and record a defined truth vector;
3. restore `S` in a fresh mission runtime;
4. run the same commands to `T2`;
5. compare truth vectors within the numerical tolerances defined by
   PHYSICS.md/system tests.

A change that breaks deterministic replay must either fix the divergence or
explicitly document why the new stochastic behavior is intentional and how it
is seeded/replayed.

### 11.6 Implementation

`SimRuntime` (`src/core/sim_runtime.gd`) owns the set of truth owners for a
running mission (`SimClock`, `MissionSequencer`, `Dynamics`, the systems,
and the data-driven control nodes) and implements `snapshot()` /
`restore()` across them with the two-phase order above; checkpoints are
JSON (`save_checkpoint` / `load_checkpoint`, F5 / F9 in the main scene).
`MissionSequencer` (`src/mission/mission_sequencer.gd`) runs the phase
table in `mission.json`; `ProcedureRunner` (`src/mission/procedure_runner.gd`)
executes JSON procedures against a runtime.

## 12. Architecture PR gates

A PR that introduces or materially changes a subsystem should answer:

- Who owns the new truth?
- Which Bus channels are commands vs state, and who is their sole writer?
- Where in the fixed-step order does it execute?
- What is its initialize/reset behavior?
- What does its snapshot contain and how is it restored?
- Can it run headless without presentation/XR?
- Are generated data/schema changes versioned and validated?
- Is there a unit or scenario test proving lifecycle/replay behavior?

If those answers are unclear, the feature is not architecture-complete even
if the visible behavior works.
