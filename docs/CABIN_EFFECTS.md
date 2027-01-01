# Cabin presentation

The **Experience** page controls extra window, gauge and recovery effects with one visual level. The setting is local to this player. Lower it to reduce movement and surface detail. At zero, the scene still shows the Sun, heating, instrument power and parachute deployment. The slider never changes flight commands, spacecraft state, camera pose or headset tracking.

## What drives the effects

- **Lighting.** The world presenter calculates direct sunlight and eclipse from the ephemeris and the vehicle state. Each window reuses its inward spill light. Sunlit apertures contribute warm bounce. Windows facing illuminated Earth receive a cooler fill. Reflection updates follow light transitions. Electrical floods and instrument backlighting retain their existing power channels.
- **Glass.** Deep shadow and the last part of the main parachute descent can leave a faint film near the pane rim. Fixed droplets use local hatch coordinates so both eyes see the same pattern. Heating clears them. The level also softens plasma streaks and interior glow. The optical heating cue remains visible even at zero. The comfort vignette remains independent.
- **Instruments.** Six installed analog gauges use an exponential response with a time constant of up to 0.12 simulation seconds. The pointer follows the calibrated angular or linear sweep. Live bus readings are always current. A gauge with a power feed parks immediately when that feed fails. Checkpoint loads refresh the displayed values even at identical elapsed times.
- **Recovery.** After LDG ATT, the main canopy and riser settle around the fixed junction of the two bridles. A small damped swing uses the suspension length to set its period. Motion ends at water contact. Cutaway, inflation and reefing follow the existing recovery events.

Bounce strengths, rim mist, movement response and swing amplitude are visual estimates. The simulation has no humidity sensor, window temperature model or aerodynamic model of canopy oscillations. Flight time drives motion so pausing or restoring a flight preserves the appropriate phase. Desktop rendering and automated tests cover these effects. Physical headset readability and comfort still need an on-device check.
