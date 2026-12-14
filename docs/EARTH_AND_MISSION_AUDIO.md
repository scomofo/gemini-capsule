# Earth view and mission audio

## Listen inside the simulator

Press **C**, then choose **Listen to mission recording (3:57)** in the guide's
**MISSION AUDIO** section. Press the same button to stop. In VR, the wrist
menu's **ARCHIVE** button starts or stops the same sample.

This is an optional archive sample from Gemini IV GET **097:00:09**. It plays
independently of the current flight, without changing the clock, spacecraft,
radio power or checklist. Stopping it, or reaching its end, returns to normal
mission-time communications. It does not loop or play over another recording.

Only this one pass is currently bundled. The other 25 indexed passes retain
their timing and transcript information but do not contain playable recordings.
The guide now explains that distinction instead of silently implying that
speech should be audible throughout the flight. The default orbit start and
prelaunch are outside the bundled pass.

Normal scheduled playback still requires the UHF power feed and GET inside
097:00:09–097:04:06. It pauses with the flight and is muted above 1x speed;
returning to 1x or restoring a checkpoint seeks to the current GET. Archive
sample listening remains independent of those simulation-clock controls.

The recording now ships as an ordinary Git blob, so normal clones and GitHub
ZIP downloads receive its actual bytes. The loader rejects LFS pointer text,
checks for a decodable stream, and handles stale failed-import metadata from
older checkouts. Other large project assets can still require Git LFS.

The clip was recreated using the existing, reviewed 296.35-second source
offset and 237-second duration from the complete NASA/JSC reel `1330.flac`.
The downloaded master matched its recorded SHA-256. The pass-level alignment
claim is unchanged; this work does not claim new line/sample-level alignment.
The updated Ogg hash and exact transform are in
`art/audio/provenance/GT4_CRO_28.json`.

## Look through the windows

The new outside view appears automatically. It follows the propagated position,
spacecraft attitude, Earth rotation and the existing Sun/Moon ephemerides.
Looking around changes your view through the cabin; rolling/pitching the
spacecraft changes which part of Earth or space the windows face.

The default heads-up orbital attitude places Earth below the cabin. The hatch
windows can therefore show space. To bring Earth into the windows, use powered
attitude controls to roll heads-down (desktop **U/O**), then look up toward a
window with right-mouse look. This feature does not automatically turn the
spacecraft or change the headset's camera/FOV.

| Layer | Delivered source | Rendering |
| --- | --- | --- |
| Terrain/ocean | NASA Blue Marble Next Generation, June 2004 with topography | 8192×4096 texture derived from the 21600×10800 master; correct Earth-fixed longitude/latitude |
| Clouds | NASA Blue Marble cloud composite, published 2002 | 6 km shell with shadowing and multiscale detail sampled from the same 2048×1024 mask |
| Stars | NASA/Goddard SVS Deep Star Maps, entry 3895 (2012) | Unaltered 4096×2048 J2000 celestial map; inertially fixed with RA increasing left |
| Atmosphere | Approximate scattering with 8 samples, 16 on long limb paths and 4 in the radiance cubemap | Blue limb, day/night transition and a daylight sky near the surface |

Sunlight on the cabin follows the fraction of the solar disc above the
spherical Earth limb. The Moon uses the vector from spacecraft to Moon.
Near the surface, short waves vary with position and mission time. Water
coverage is estimated from the Blue Marble colours and can misclassify
coastlines. The atmosphere, cloud height, ocean-glint strength, Moon appearance and display
exposure remain visual approximations. Modern imagery is not Gemini IV's
historical weather. No modern city-light map is added. The sky uses the same
spherical radius as the propagator; it is not surveyed launch-pad scenery.

Earth and stars are rendered as background rays, preventing far-plane clipping
and exaggerated stereo parallax from a scaled planet. Cabin geometry and window
glass still occlude the view normally. The former random continents, random
star points and dark procedural ground/sky backdrop are removed.

`assets/data/presentation/world_assets.json` records source/output hashes,
dimensions, credits and transforms. The cloud and star originals and
`SOURCE.txt` manifests are in `reference/BLUEMARBLE/` and `reference/STARS/`.
The 22 MB terrain source master is downloaded only when rebuilding; its exact
URL, byte count and reviewed checksums remain in the manifest. All runtime
textures are bundled and require no download. `.gdignore` excludes source
images from engine import. Runtime textures use mipmaps and VRAM compression
for desktop and mobile.

To rebuild the terrain, download [the reviewed NASA June terrain master](https://assets.science.nasa.gov/content/dam/science/esd/eo/images/bmng/bmng-topography/june/world.topo.200406.3x21600x10800.jpg)
to `reference/BLUEMARBLE/BMNG-JUNE-2004.jpg`, then run:

```sh
godot --headless --path . -s tools/prepare_world_textures.gd
```

The builder verifies SHA-256 before reading the source and leaves the existing
runtime texture untouched if the source is missing or different. The downloaded
master is ignored by Git; it is not needed to run or export the simulator.

Source pages:

- [NASA Blue Marble Next Generation with topography](https://science.nasa.gov/earth/earth-observatory/blue-marble-next-generation/base-topography/)
- [NASA Blue Marble cloud mask](https://eoimages.gsfc.nasa.gov/images/imagerecords/57000/57747/cloud_combined_2048.jpg)
- [NASA SVS Deep Star Maps](https://svs.gsfc.nasa.gov/3895/)
- [NASA/JSC Gemini IV archive](https://archive.org/details/Gemini4)
- [NASA media-use guidance](https://www.nasa.gov/nasa-brand-center/images-and-media/)

## Validation

The focused tests cover actual Ogg decoding and duration, missing payloads,
preview/scheduled speech arbitration, pause/rate/restore seeking, crew controls,
map orientation, and the ephemeris/attitude inputs. Python checks reconcile
bundled media against provenance hashes.

Run the full Main-scene wiring check with:

```sh
godot --headless --xr-mode off --path . --audio-driver Dummy tools/media_acceptance.tscn
```

With a display, omit `--headless` to additionally capture the Earth and sky from
the command-pilot window view. CI runs this rendered version. Headless passes
establish state/input/decoding behavior, not speaker audibility or headset image
quality. Quest performance and physical-headset viewing still need verification.
