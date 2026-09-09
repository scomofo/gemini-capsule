# GodotVR — Gemini Capsule VR Simulation

A precise, interactive VR simulation of the NASA Project Gemini spacecraft
built with Godot 4 and OpenXR.

Start with the master plan: **[docs/PLAN.md](docs/PLAN.md)**.

| Document | Contents |
|---|---|
| [docs/PLAN.md](docs/PLAN.md) | Goals, scope, approach to precision, tracks, risks |
| [docs/REFERENCE_SOURCES.md](docs/REFERENCE_SOURCES.md) | Drawings, manuals, data sources and provenance rules |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Project layout, scene tree, signal bus, systems |
| [docs/PHYSICS.md](docs/PHYSICS.md) | Orbital and attitude dynamics, re-entry, validation |
| [docs/COCKPIT_SPEC.md](docs/COCKPIT_SPEC.md) | Panel-by-panel control and display list |
| [docs/VR_INTERACTION.md](docs/VR_INTERACTION.md) | OpenXR input, switch manipulation, comfort |
| [docs/ART_PIPELINE.md](docs/ART_PIPELINE.md) | Blender → glTF workflow, materials, budgets |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Milestones and acceptance criteria |

## Running

Requires Godot 4.4.1 (standard build). Open the project in the editor and
press Play, or from the command line:

```
godot --path .            # runs scenes/main.tscn; uses OpenXR if a runtime is present, else the desktop rig
```

Desktop rig: right-click to capture the mouse and look around, WASD/Q/E to
move the head within the seat volume, `R` recentre, `P` pause, `[` / `]`
time acceleration. Aim the centre `+` at the M1 demo toggle and left-click
to exercise the first switch → Bus → electrical state → lamp control chain.

## Tests

Unit tests use [GUT](https://github.com/bitwes/Gut) (vendored under
`addons/gut`) and run headless in CI:

```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit
```

## Status

Milestone M0 (project skeleton) is in place. M1 is underway: the branch now
contains a provisional cabin/reach harness, explicit command-pilot datums,
and the first desktop-operable switch → Bus → 24 V → lamp vertical slice.
Crew-station geometry remains deliberately provisional until datum-sheet TBDs
are replaced with sourced dimensions. Direct XR hand/controller actuation via
`godot-xr-tools` remains the next M1 interaction gate.
