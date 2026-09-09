# Reference Sources

All geometry, systems behaviour, and mission timelines must trace back to a
listed source. Add new sources here with a short ID, and cite the ID in
COCKPIT_SPEC.md, code comments, and asset metadata.

Provenance rule: store every downloaded reference under `reference/<ID>/`
(Git LFS) with a `SOURCE.txt` giving the URL, date retrieved, and licence.
NASA-produced material is public domain; McDonnell material distributed by
NASA is treated the same but is noted as such.

## Primary documents (highest authority)

| ID | Title | Use |
|---|---|---|
| FAM | *Project Gemini Familiarization Manual*, McDonnell SEDR 300, Vol. 1 (Spacecraft) and Vol. 2 (Launch Vehicle/Systems), 1965–66 | Systems descriptions, panel layouts, thruster locations, ECS, electrical schematics. The single most important source. |
| FAM-PANEL | SEDR 300 Section on Displays and Controls, including panel drawings for spacecraft 3 through 12 (panels changed between missions) | Exact switch/gauge placement per spacecraft number |
| GSFC-NEWS | NASA Gemini mission press kits (Gemini 3–12) | Mass, orbit parameters, mission timeline, crew |
| MR | NASA Gemini Mission Reports (MSC-G-R-65-xx series) | Post-flight trajectory data, ΔV, re-entry timeline, anomalies |
| GT4-FP | *Final GT-4 Flight Plan*, May 19, 1965 | Mission-specific crew procedures, normal power-down configuration, planned activities and consumables. Treat as planned procedure/configuration, not post-flight evidence. |
| NESC-B | NASA/TM-20220013375 / NESC-IB-22-05 Appendix B, *Gemini Spacecraft Data* | Modern-frame Gemini thruster geometry, force vectors and command maps. RCS locations/directions trace to a Gemini propulsion specification and are described as accurate; OAMS location/vector tables are NESC engineering estimates rather than drawing-grade installation truth. |
| TRANS | Gemini air-to-ground voice transcripts | CAPCOM scripting, event timing |
| ORBIT-MECH | *Gemini Spacecraft Flight Dynamics* / Mission Planning documents, Gemini Program Mission Reports (trajectory sections) | Orbital elements, retrofire attitude, re-entry guidance |
| SEDR-DWG | McDonnell inboard profile and structural drawings (as reproduced in SEDR 300, NASA technical reports, and the Smithsonian collection) | Master dimensions, station numbers |
| SP-4002 | NASA SP-4002 *Project Gemini Technology and Operations: A Chronology* | Configuration changes by spacecraft number |
| SP-4203 | NASA SP-4203 *On the Shoulders of Titans* | Programme history, context |
| CREW-MAN | Gemini Crew Operations / Flight Crew Procedures and Checklists (per mission) | Checklist order for procedure tests |

## Secondary sources

| ID | Title | Use |
|---|---|---|
| NASM | Smithsonian National Air and Space Museum object records and 3D scans (Gemini IV, Gemini VII on display) | Photogrammetry, exterior verification |
| MUSEUMS | Other displayed capsules: Gemini 3 (Grissom Memorial, Mitchell IN), Gemini 5 (Space Center Houston), Gemini 6 (Stafford Museum, Weatherford OK), Gemini 8 (Neil Armstrong Museum, Wapakoneta OH), Gemini 9 (KSC Visitor Complex), Gemini 10 (Cosmosphere, Hutchinson KS), Gemini 12 (Adler Planetarium, Chicago) | Photographs, per-vehicle differences |
| NASA-IMG | NASA Image and Video Library, Gemini archive (S65-, S66- series) | Cabin interior and exterior photographs |
| HERITAGE | *heroicrelics.org* Gemini section (field-guide photographs of displayed hardware, with captions) | Detail reference for panels, hatches, seats |
| SPACEMODELS | Modeller reference compilations and cutaways (e.g. the Gemini cutaway by John Gardiner / Space Modelers) | Cross-check only, not authoritative |
| SEAT | Weber ejection seat documentation, Gemini seat and egress kit descriptions | Seat geometry, harness, D-ring positions |
| TITAN | Titan II GLV Familiarization / Martin Marietta reports | Launch profile for the scripted ascent |

## Mission audio and transcript archives

Use these IDs for archival-audio provenance. Audio content authenticity and timestamp alignment confidence are tracked separately in cue metadata.

| ID | Repository / source | Mission coverage | Use |
|---|---|---|---|
| GT04-TEC | NASA History `GT04_TEC.PDF`, *Gemini IV Composite Air-to-Ground and Onboard Voice Tape Transcription* | Gemini IV | Canonical dialogue/event timing spine for historical cue indexing and speaker verification. |
| GT04-PAO | NASA History `GT04_PAO.PDF`, *Gemini IV PAO Mission Commentary Transcript* | Gemini IV | Public-affairs commentary timing and context when vault reels mix PAO with air-to-ground audio. |
| JSC-AUDIO-GT04 | NASA/JSC historical audio vault transfers, Internet Archive item `Gemini4` | Gemini IV | Continuous reel audio, preferably lossless FLAC/WAV; source for historical air-to-ground/PAO playback and reel-level timing. |
| CRO-GT04 | Honeysuckle Creek / Carnarvon Gemini IV pass archive | Gemini IV | Pass-by-pass air-to-ground clips with published start GET, duration and transcript page; fast second-level alignment seed set. |
| CRO-GT04-NET | Honeysuckle Creek Gemini IV network-audio archive | Gemini IV | Network relays / station context, including EVA-era communications not limited to local Carnarvon receiver audio. |
| FS-GT08 | CRSS / UT Dallas Fearless Steps Gemini VIII corpus | Gemini VIII | Multi-channel Mission Control audio; 30-track SoundScriber digitization and IRIG-synchronized console-loop reference model. |
| NARA-RG255-AUDIO | U.S. National Archives Record Group 255 NASA sound-recording holdings | Gemini / NASA missions | Archival-master provenance/fallback when public digital transfers are absent or ambiguous; includes manned-spaceflight air-to-ground series. |

For implementation rules and timing normalization, see `docs/AUDIO_ARCHIVE_AND_SYNC.md`.

## Environmental data

| ID | Source | Use |
|---|---|---|
| EGM | WGS84 ellipsoid parameters; J2 zonal harmonic | Gravity model |
| ATM | US Standard Atmosphere 1976 (or NRLMSISE-00 tables) | Re-entry density profile |
| STARS | Yale Bright Star Catalogue (BSC5), or HYG database | Star field |
| BLUEMARBLE | NASA Blue Marble Next Generation (monthly), night lights, cloud layers | Earth textures |
| EPHEM | JPL DE440 low-precision Sun/Moon formulae, or VSOP87 truncated | Sun and Moon positions for the 1965 mission date |

## What to extract first (the datum sheet)

Create `reference/datum_sheet.md` with, at minimum:

- Re-entry module: overall length, max diameter (heat shield), cabin
  pressure vessel dimensions, station numbers of hatch sill, window frame,
  seat pivot, panel planes.
- Design eye point for each crew member relative to the datum, and seat
  travel/adjustment range.
- Hatch: hinge line, opening angle, window dimensions and glass thickness
  (three-pane assembly).
- Panel angles (centre panel is angled toward each crew member; the
  overhead and pedestal panels are at documented tilt angles).
- Adapter section: equipment and retrograde section lengths, retro rocket
  locations and OAMS thruster locations and thrust directions.
- Mass properties: launch mass, mass at retrofire, re-entry module mass at
  entry interface; CG offset used to generate re-entry lift (Gemini flew
  with a deliberate CG offset for L/D ≈ 0.2).

Each value gets a source ID and a confidence tag: `[measured]`,
`[drawing]`, `[derived]`, `[estimated]`.
