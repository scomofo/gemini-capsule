# Roadmap and Milestones

Durations assume one developer plus one artist working part-time; scale
accordingly. Each milestone has an acceptance test.

## M0 — Project skeleton (2 weeks)
- Godot project with OpenXR running on at least one headset and the
  desktop fallback.
- `Bus`, `SimClock`, `Units`, frames library with unit tests.
- CI running GUT headless.
- Reference library structure and datum sheet started.
**Accept**: a test suite passes in CI; a user can stand/sit in an empty
box with hands visible.

## M1 — Cabin blockout and reach test (4 weeks)
- Primitive cabin from the inboard profile; seats, windows, hatches,
  panel planes at correct angles.
- Player seated at the command pilot design eye point.
- One control chain: toggle switch → electrical bus → lamp.
**Accept**: a person in VR can touch every panel plane that the real
command pilot could; window edges align with photos taken from the seat.

## M2 — Orbital dynamics (4 weeks)
- Propagator with J2, Earth rendering with floating origin, star sky,
  Sun/Moon, Gemini 4 reference orbit loaded from a mission file.
- Attitude dynamics with the thruster table, Direct and Rate Command
  modes via the hand controller, FDAI displaying attitude.
**Accept**: PHYSICS.md validation tests 1, 2, and 5 pass; the Earth's
limb and terminator through the window match the mission photo S65-30431
timing within reason.

## M3 — Full panel geometry and control library (8 weeks)
- All control and instrument prefabs implemented and unit tested.
- All panels generated from `controls.csv` with lettering.
- Circuit breaker panels and electrical system complete.
**Accept**: overlay QA passes at < 1 cm for all confidence-A panels; every
row in COCKPIT_SPEC.md exists as a node with the correct bus binding.

## M4 — Systems and mission phases (8 weeks)
- OAMS/RCS propellant, ECS, sequencing, retro, re-entry aerodynamics,
  parachutes, splashdown.
- Scripted launch.
- Mission state machine and Gemini 4 checklists as procedure tests.
**Accept**: a full Gemini 4 mission from pad to splashdown can be flown
end-to-end with time acceleration; retrofire and re-entry meet PHYSICS.md
tests 3 and 4; all procedure tests pass.

## M5 — Polish and comfort (4 weeks)
- Final materials, lighting, audio, CAPCOM.
- Comfort options, wrist menu, checklist assist, tutorials.
- Performance to budget on PC VR.
**Accept**: 90 Hz sustained on a mid-range PC VR GPU; external tester
comfort survey; **v1.0 release**.

## v1.5
- Fault injection and emergency procedures; abort modes with ejection.
- Standalone Quest build.
- Gemini 3 and Gemini 7 variants (panel and mission differences).

## v2.0
- Gemini 6/7 rendezvous: radar, target vehicle, closing manoeuvres.
- Agena docking (Gemini 8, 10–12).
- EVA from the right hatch with tether.
- Two-crew multiplayer.
