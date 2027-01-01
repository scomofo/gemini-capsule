# Earth view and mission audio

## Listen inside the simulator

Open the guide with **C** and choose **Audio** in the first menu. Select
one of nine historical radio exchanges and press **Play clip**. The same
button stops it. In VR, open **Audio** on the wrist, cycle with **CLIP >** and select
**PLAY CLIP**. Open **CHECKLIST** to see the title.

**Subtitles** shows timed CAPCOM and Gemini 4 dialogue on desktop or in the
headset. Captions cover selected exchanges on all 26 scheduled recordings,
including all nine action clips. The [listening guide](RADIO_CAPTIONS.md)
lists the times and transcript pages. Other passages have no captions. The cues in
`assets/data/missions/gemini_4/radio_captions.json` are edited for reading
speed and aligned approximately to the recordings using the
[Gemini IV technical transcript](https://www.nasa.gov/wp-content/uploads/2026/01/gt04-tec.pdf).

**Replay last** (wrist **REPLAY**) repeats the latest clip or captioned
exchange, even during a quiet gap. Before the first indexed exchange it
uses up to 12 seconds of recent pass audio. Scripted text-only CAPCOM
messages can be replayed with subtitles on.
Replaying a call leaves your flight and checklist untouched. **Authentic**
suppresses automatic action clips. You can still play the recordings yourself.

**Auto-play on flight events** (**CALLS** on the wrist) starts on. The
following actions play related Gemini IV recordings. Treat the voices and
times as historical examples. Follow the live checklist for your own flight.

| In the simulator | Archive exchange |
| --- | --- |
| Computer receives power with COMPUTER ON | Computer and AC power check |
| C RNTY moves to CONT or ANT SEL moves to RNTY | Reentry tracking configuration |
| Both aft thrusters fire together | Thrusters 9 and 10 check |
| SEP ADAPT separates the equipment section during retro preparation | Pre-retro checklist report |
| START begins a powered event timer run | Timer setup and entry data |
| JETT RETRO separates the retro section after normal retrofire | Planned blackout, chute and splashdown times |

The computer shutdown anomaly, malfunction report and Revolution 62 map
update are manual selections only. Automatic playback requires a powered
UHF at 1×. It pauses with the flight and stops on radio power loss,
blackout or time acceleration. A new event can replace an earlier clip.
A scheduled radio pass takes priority over automatic clips. Starting or
loading a flight does not replay earlier actions.

**Listen to mission recording (3:57)** or wrist **ARCHIVE** plays the full
GET **097:00:09** sample. Manual playback of a clip or the full sample works
independently of the flight, radio settings and clock. Only one recording
plays at once. Stopping or finishing manual playback rejoins any scheduled
pass at the current mission time.

## Recordings and source timing

All 26 scheduled Carnarvon passes are bundled. Scheduled audio follows
mission time with a powered UHF at 1×. It pauses with the flight and seeks
to current GET on return to 1× or checkpoint restore.

The action files in `assets/audio/comms/gemini_4/actions/` ship with
ordinary Git clones. To rebuild them with FFmpeg, hydrate the JSC masters
`1322.flac` and `1330.flac` and run `python3 tools/build_action_clips.py`.
The builder uses the pass offsets from `art/audio/provenance/`, isolates the
speech channel and adjusts levels on the reel excerpts. For pass 26 it
copies MP3 frames from the existing Carnarvon file without re-encoding.
See the [owner's Carnarvon source review](../reference/OWNER_DECISION-20260923-carnarvon-audio-rights.md).

`assets/data/missions/gemini_4/action_clips.json` links the nine
`audio_lines.csv` IDs to their cut points in seconds from the start of the
recorded pass. These approximate speech boundaries can differ substantially
from transcript GET offsets, especially in pass 23. The original recordings,
scheduled pass times and transcript alignment remain unchanged.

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
