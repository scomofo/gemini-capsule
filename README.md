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
time acceleration.

## Tests

Unit tests use [GUT](https://github.com/bitwes/Gut) (vendored under
`addons/gut`) and run headless in CI:

```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd -gexit
```

Left click actuates the control under the cursor; mouse wheel pushes a
switch up or down. In VR, push a fingertip through a switch lever.

## Status

- M0 (project skeleton): done. OpenXR/desktop rigs, signal bus, simulation
  clock, unit and frame libraries, CI, reference library skeleton.
- M1 (cabin blockout and reach test): in progress. The cabin is generated
  from `src/cabin/cabin_datum.gd` (all values currently estimates); the
  reach test runs in CI; the first control chain (MAIN BATT switch →
  electrical system → bus lamp, CABIN LIGHTS → cabin light) works with
  fingertip touch in VR and click on desktop. Remaining: replace datum
  estimates with drawing values and verify window alignment against
  photographs.
