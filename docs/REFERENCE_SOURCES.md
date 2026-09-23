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
| FAM | *Project Gemini Familiarization Manual*, McDonnell SEDR 300, Vol. 1 (Spacecraft) and Vol. 2 (Launch Vehicle/Systems), 1965–66 | Systems descriptions, panel layouts, thruster locations, ECS, electrical schematics, ACE control-law scaling. The single most important source. |
| FAM-PANEL | SEDR 300 Section on Displays and Controls, including panel drawings for spacecraft 3 through 12 (panels changed between missions) | Exact switch/gauge placement per spacecraft number |
| GSFC-NEWS | NASA Gemini mission press kits (Gemini 3–12) | Mass, orbit parameters, mission timeline, crew |
| MR | NASA Gemini Mission Reports (MSC-G-R-65-xx series) | Post-flight trajectory data, ΔV, re-entry timeline, anomalies |
| GT4-FP | *Final GT-4 Flight Plan*, May 19, 1965 | Mission-specific crew procedures, normal power-down configuration, planned activities and consumables. Treat as planned procedure/configuration, not post-flight evidence. |
| NESC-B | NASA/TM-20220013375 / NESC-IB-22-05 Appendix B, *Gemini Spacecraft Data* | Modern-frame Gemini thruster geometry, force vectors and command maps. RCS locations/directions trace to a Gemini propulsion specification and are described as accurate; OAMS location/vector tables are NESC engineering estimates rather than drawing-grade installation truth. |
| NASA-TMX-58100 | NASA-TM-X-58100 / MSC-07467, *Summary Analysis of the Gemini Entry Aerodynamics* (1972) | Post-program flight-derived Gemini entry L/D and angle-of-attack analysis; primary source family for replacing interim entry-aero constants. |
| NASA-TN-D-3334 | NASA TN D-3334, *Aerodynamic damping and oscillatory stability in pitch and yaw of Gemini configurations at Mach numbers from 0.50 to 4.63* (1966) | Gemini re-entry dynamic-stability and damping coefficients versus Mach. |
| TRANS | Gemini air-to-ground voice transcripts | CAPCOM scripting, event timing |
| ORBIT-MECH | *Gemini Spacecraft Flight Dynamics* / Mission Planning documents, Gemini Program Mission Reports (trajectory sections) | Orbital elements, retrofire attitude, re-entry guidance |
| IGS-ASCENT-E | IBM Gemini IGS guidance-equation Appendix E, including drawing 62-564-0020 | Early ASC orbit-adjust operational description and nominal timing. Functional reconstruction scope and mathematical substitutions are recorded in COMPUTER_PROGRAMS.md. SOURCE.txt records the inspected scan and SHA-256; PDF payload awaits Git LFS publication. |
| MF3-DETAIL | Gemini IGS detailed math flow, drawing 6444540 / 62-542-3 | Earlier program structure; not the SC4 flown revision. The archive's MF-2/MF-3 family labels conflict; identify by drawing and revision (see OBC_SOURCE_SEARCH.md). SOURCE.txt records the inspected scan and SHA-256; PDF payload awaits Git LFS publication. |
| IBM-SOFTWARE-HISTORY | H. F. Branniff, 10 February 1966 memo, *Abbreviated Summary of Gemini Software History* | Primary program/version mapping: GT-4 used MF-3 Mod II, 6444909 revision C. Linked in COMPUTER_PROGRAMS.md and the orbit-adjust reference fixture. |
| IBM-OBC-PROGRAMMING | C. A. Leist / J. C. Condell, *Gemini Programming Manual*, IBM 66-542-01A, 24 May 1966 | Original instruction and hardware-restriction descriptions; distinguishes pre-ATM Gemini from Gemini/ATM. PDF pp.4-9 inspected. Reconstructed 2011 page 12 is not treated as an original page or SC4 code. |
| FAM-OBC | *Project Gemini Familiarization Manual*, SEDR 300, Vol. I, Section VIII, separate `GeminiManualVol1Sec2.pdf` scan | Instruction encoding, 140 microsecond cycle, memory/sequencing, executor and program applicability. Printed pp.8-73 through 8-108. This source contains the guidance section absent from the previously acquired main volume; it is not an SC4 flown listing or constant set. |
| GEMINI-GEOPHYSICS | *Geophysical Constants for Use in Gemini Mission Planning Studies*, undated two-page scan | Visually checked period gravity/conversion constants. No linkage to 6444909 C, memory addresses or binary scales. Candidate transcription and limits in OBC_SOURCE_SEARCH.md. |
| IGS-ASCENT-SIM-1963 | IBM 63-564-0159, *Preliminary Ascent Guidance Simulation Report*, Analytic Report No. 6, 31 January 1963 | Full parent report of the earlier Appendix E, with Appendix F data and Stage 2 initialization constants. Preliminary simulation, not the SC4 flight load; printed estimates/corrections are retained as caveats. |
| IGS-NAV-1962 | E. H. Mertz, *Summary of Fixed Point Orbital Navigation Using Modified Euler Integration and a Two Term Potential Function*, 26 October 1962 | Early fixed-point navigation research; not an SC4 program or constant set. Equations require further visual verification before implementation. |
| SEDR-DWG | McDonnell inboard profile and structural drawings (as reproduced in SEDR 300, NASA technical reports, and the Smithsonian collection) | Master dimensions, station numbers. The NARA Fort Worth copies of McDonnell 52-00103 Rev B (scan) and 52-00005 (six zone photographs) ingested 2026-09-10 are filed under this ID; transcription in `reference/datum_sheet.md`. |
| SP-4002 | NASA SP-4002 *Project Gemini Technology and Operations: A Chronology* | Configuration changes by spacecraft number |
| SP-4203 | NASA SP-4203 *On the Shoulders of Titans* | Programme history, context |
| CREW-MAN | Gemini Crew Operations / Flight Crew Procedures and Checklists (per mission) | Checklist order for procedure tests |

## Engineering / artifact cross-check sources

| ID | Title | Use |
|---|---|---|
| NASM-TE385 | Smithsonian/NASM Gemini TE-385 / TE-M-385 retro motor artifact records A19720503000 and A19731447000 | Motor designation and preserved-hardware performance description: 2,580 lbf thrust, 5.4–5.7 s burn range. |
| AGARD-GEMINI-1968 | *Reynolds and Mach number simulation of Apollo and Gemini re-entry and comparison with flight* (NTRS 19690000862) | Mach/Reynolds-dependent Gemini wind-tunnel/flight comparison; center-of-pressure and L/D behavior. |
| AIAA-67-165 | *Free-flight measurements of aerodynamic viscous effects on lifting re-entry bodies* | Gemini/Apollo shock-tunnel free-flight lift, drag, L/D and angle-of-attack viscous effects. |

## Secondary sources

| ID | Title | Use |
|---|---|---|
| NASM | Smithsonian National Air and Space Museum object records and 3D scans (Gemini IV, Gemini VII on display) | Photogrammetry, exterior verification. Ingested 2026-09-10: Gemini IV object record A19670209000 (dimensions, mass, curatorial materials list), the stitched interior panorama, and three 2022 interior/exterior stills. Smithsonian marks this imagery "usage conditions apply"; per project direction it is ingested for private hobby reference use only and must be dropped from `reference/NASM/` before any public distribution (see the addendum in that package). |
| MUSEUMS | Other displayed capsules: Gemini 3 (Grissom Memorial, Mitchell IN), Gemini 5 (Space Center Houston), Gemini 6 (Stafford Museum, Weatherford OK), Gemini 8 (Neil Armstrong Museum, Wapakoneta OH), Gemini 9 (KSC Visitor Complex), Gemini 10 (Cosmosphere, Hutchinson KS), Gemini 12 (Adler Planetarium, Chicago) | Photographs, per-vehicle differences |
| NASA-IMG | NASA Image and Video Library, Gemini archive (S65-, S66- series) | Cabin interior and exterior photographs. Ingested 2026-09-10 from images.nasa.gov at original resolution: S65-29642, S65-29650, S65-30548 (required seat-view set) plus S65-30549, S65-27493 (optional); S65-05971 not found in the library. |
| NASA-HIST-DIAG | NASA History Office "Project Gemini Diagrams" page (nasa.gov/history/diagrams/gemini.html) | Eight undimensioned figures, mostly from the Gemini Familiarization Manual (revision 31 December 1964): interior arrangement, cabin equipment (2 sheets), instrument panels and controls, access doors (2 sheets) and parachute landing system, plus the 1966 Press Reference Book equipment arrangement. Cabin-recreation layout and labelling aid; no dimensions, and the panel figure is the generic layout rather than SC-4-specific. Ingested 2026-09-23. |
| HERITAGE | *heroicrelics.org* Gemini section (field-guide photographs of displayed hardware, with captions) | Detail reference for panels, hatches, seats |
| SPACEMODELS | Modeller reference compilations and cutaways (e.g. the Gemini cutaway by John Gardiner / Space Modelers) | Cross-check only, not authoritative |
| SEAT | Weber ejection seat documentation, Gemini seat and egress kit descriptions | Seat geometry, harness, D-ring positions |
| TITAN | Titan II GLV Familiarization / Martin Marietta reports | Launch profile for the scripted ascent |
| SRM-REVIEW-2021 | *Solid rocket propulsion technology for de-orbiting spacecraft* (2021), Table 1 | Secondary cross-check for TE-385 total impulse, nominal thrust, mass and Isp; do not use alone to promote historical runtime values. |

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
| STARS | NASA/Goddard SVS *Deep Star Maps* (2012), entry 3895, derived from Bright Star, Tycho-2 and UCAC3 catalogues | Delivered 4096x2048 celestial star map, J2000 right ascension/declination; SOURCE.txt records the exact image. Display brightness is qualitative. |
| BLUEMARBLE | NASA Blue Marble Next Generation June 2004 with topography; NASA Blue Marble cloud composite (2002) | Photographic Earth terrain and clouds. The 21600x10800 terrain master is reduced to 8192x4096 for runtime. These are modern composites, not reconstructed June 1965 weather. See EARTH_AND_MISSION_AUDIO.md and SOURCE.txt. |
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
  entry interface; CG offset used to generate re-entry lift.

Each value gets a source ID and a confidence tag: `[measured]`,
`[drawing]`, `[derived]`, `[estimated]`.
