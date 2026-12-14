# Checking the Gemini IV view

The default orbit and the launch sequence answer different questions. The
practice orbit starts at GET 356 s from estimated elements. The coast checkpoint
follows the ascent profile. At GET 358.76 s these two states are about 101°
apart around Earth. The practice start is in eclipse and the checkpoint is in
sunlight. Keep the scenario, observer position, attitude and clock together
when comparing images. The practice preset remains useful for repeatable drills.

## Reproduce the views

Use the project's Godot 4.4.1 build with the LFS runtime assets imported.
Run these commands from the repository root with a display available.

```sh
godot --path . --xr-mode off --resolution 1440x900 --rendering-method forward_plus tools/screenshot.tscn -- screenshots/forward
godot --path . --xr-mode off --resolution 1440x900 --rendering-method gl_compatibility tools/screenshot.tscn -- screenshots/compatibility
godot --path . --xr-mode off --resolution 1440x900 tools/media_acceptance.tscn -- screenshots/media
godot --path . --xr-mode off --resolution 1280x720 tools/guide_readability.tscn -- screenshots/guide
```

* **First load and Authentic** use the powered practice start before moving any
  controls. The desktop guide also offers **Step only** while finding a switch.
* **Seat views** use the command eye, a propagated daylight position at GET
  2400 s, heads down and 25° pitch. The tool sets named switch detents, checks
  their bus values, advances the systems 0.1 s and checks the lamp and attitude
  signal. This is a staged view. Only the orbit was propagated for the long jump.
* **Reference views** use hand-fitted photo poses. S65-30548 is in flight with
  closed hatches. The two ground photos have open hatches. The supplemental
  inspection images use diffuse illumination to expose geometric interference.
  Keep them out of flight lighting comparisons.
* **Media acceptance** checks physical rays and samples a 9 × 7 patch within
  the projected window. Daylight needs mean display luminance of at least
  0.05 and the space sample must be below 80% of the Earth sample.
  Headless mode can check geometry and audio only.

## What the pilot should see

| Check | Expected result | Regression coverage under `tests/unit` |
| --- | --- | --- |
| PLATFORM at SEF, then ATT IND power loss | The mounted balls agree relative to their cases. Power loss holds the last valid indication. LIGHTS ATT IND controls scale illumination independently. | `test_platform_power.gd` |
| Liftoff through 1 m/s | Continuous roll and Sun direction through vertical ascent. The launch azimuth defines the estimated roll plane. | `test_world_presenter.gd` |
| Sunrise near GET 648 s in the practice orbit | Direct cabin light varies with the visible solar disc. Direct shadows stop in total eclipse. The Moon is observer-relative. | `test_world_presenter.gd` |
| Load a hot entry, then the coast checkpoint while paused | Both panes clear. Entry spill light, blackout and aerodynamic loads follow the restored state. The checkpoint format is unchanged. | `test_dynamics_restore.gd`, `test_presentation.gd` |
| Look through each closed hatch while leaning | The fixed shell clears the sightline. Glass transmits the background at its original angle. The optional peripheral fade stays on the windows. | `test_hatch_detail.gd`, `test_window_comfort.gd` |
| Main deployment, two-point suspension and release | Inflation follows the mission events and the canopy moves into view with the suspension change. Release removes the attached assembly. | `test_recovery_visuals.gd`, `test_recovery_controls.gd` |

## Limits of the reconstruction

* The [seat photographs](GEMINI4_SEAT_VIEW_REFERENCES.md) do not establish the
  lens and helmet eye range. The inboard returns are fitted to the existing
  datum. The 35° sightline in the window evidence has no confirmed matching
  task in the model. No seat, eye or aperture datum was changed to force it.
* The installed grips, dial art, cloth relief and light intensities remain
  visual estimates. The altimeter still uses the simulation's single pointer.
  The live procedural seat and the separate interchange GLB can differ.
* One optical surface represents three parallel panes. Estimated normal
  transmission is 0.92 per pane. Entry emission, extinction and the two
  inward cones of light are visual approximations driven by heating. Radio
  blackout is determined independently by the flight model.
* [Earth imagery](EARTH_AND_MISSION_AUDIO.md) is modern. The cloud layers and
  small waves provide visual detail without reconstructing historical weather.
* SEDR 300 Vol. I, Section XII, pp. 12-15 through 12-18 provides the main
  canopy dimensions and 72 gores. Bridle attachment locations and the fabric
  profile between those dimensions remain estimates. The attached model
  excludes wind, detached hardware and water-contact collapse. The drogue,
  launch surroundings, separation debris and thruster plumes need independent
  visibility and timing evidence.
* A software-rendered desktop comparison cannot establish binocular comfort,
  through-lens readability or the 90 Hz budget. Repeat the
  [headset run](HEADSET_RUN.md) for those claims. Count visible and shadow
  submissions separately in eclipse, direct sunlight and entry.
