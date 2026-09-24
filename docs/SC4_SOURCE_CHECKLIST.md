# SC-4 source checklist

What the Gemini IV sim still needs from real SC-4 sources, taken from the repo's own records:
`reference/incoming/sc4/crew_station_primary_acquisition_targets.json`, `reference/datum_sheet.md`,
`assets/data/cockpit/controls.csv` and the SC-4 evidence docs.

**Why it matters:** these sources close gates M1C (cabin and crew-station calibration) and M3C
(panel geometry to under 1 cm). They also graduate the cockpit controls that are not yet traced to a source.

**Evidence rules:** values must come from a readable source that shows the printed dimension,
page or zone, revision and SC-4 effectivity. These do not count:
- photos without a solved camera;
- proportions taken from perspective line art;
- web prose or summaries from an AI model.

---

## 1. Crew-station dimensions (the core blocker)

The McDonnell drawings 52-00103 Rev B and 52-00005 are already in hand; neither has
crew-station dimensions. The SEDR 300 panel figures give panel identity and layout only.

| # | Needed | Sim uses now | Closes |
|---|---|---|---|
| [ ] 1 | Command pilot design eye point, relative to the seat reference | eye (−0.42, 0.20, 0.00) m | M1C |
| [ ] 2 | Seat back angle | 12° | M1C |
| [ ] 3 | Eye to centre instrument panel distance; panel tilt | ~0.72 m; 16° | M1C, M3C |
| [ ] 4 | Left/right instrument panels: position, tilt, toe-in, roll, size | (∓0.405, 0.035, −0.686) m; 16°/0°/±15°; 0.60 × 0.60 m | M3C |
| [ ] 5 | Centre tower, pedestal, overhead panel, side switch banks, circuit-breaker banks, consoles, water-management panel: position, angles, size | `datum_sheet.md` panel table, all `[estimated]` | M3C |
| [ ] 6 | Hatch opening size, hatch centre and tilt; window size and position | 0.70 × 1.20 m; tilt 20°; window 0.28 × 0.22 m | M1C |
| [ ] 7 | Pressure-vessel inner radius (aft and forward) and length | model envelope | M1C |
| [ ] 8 | Hand-controller and T-handle mounts; stick travel; T-handle throw | stick ±10°; T-handle 15 mm | feel of A7/A8 |
| [ ] 9 | Hatch actuator handle location and travel | 15 cm inboard of hatch centre, 7 cm below its face; 3 cm pull | hatch handle |

> **Check first:** an unverified web figure puts the hatch opening at about 28 × 33 in
> (0.71 × 0.84 m). The sim uses 0.70 × 1.20 m. If a source confirms the smaller
> size, the hatch geometry needs rework.

## 2. Where to look, best first

- [ ] **McDonnell Report 8635**, *Gemini Spacecraft–Crew Station System Specification*, preferably Revised April 1964
  (F. E. Jones, contract NAS 9-170). Most likely to contain items 1–5 directly.
  It is cited in NASA SP-4002 and NASA CR 19660002838; no public scan has been found.
  Places to ask:
  - [ ] the NARA office that supplied 52-00103 and 52-00005 (same collection);
  - [ ] the UH–Clear Lake JSC History Collection;
  - [ ] the NASA JSC History Office;
  - [ ] Boeing Historical Archives, which hold McDonnell records.
- [ ] **A dimensioned crew-station or panel installation drawing**, with title block, drawing number, revision, sheet and effectivity visible:
  - [ ] McDonnell Print 52-87155, *Schematic of Gemini Capsule, Bottom View Seat Assembly*: Purdue Archives, Neil A. Armstrong papers, MSA 5, Box 18a OS, Folder 2, Item 15.
        <https://archives.lib.purdue.edu/repositories/2/archival_objects/36856>
  - [ ] Historic Space Systems, *Panel Assy – Instrument Display* (private archive; request it).
  - [ ] SC-4 field-change drawings, e.g. the 52-00001 changes dated May 1965 in the same NARA set.
        These outrank the 1962 baseline for anything they change.
- [ ] **Gemini Operations Handbook, Section II: Controls and Displays** (9 March 1964).
  A catalogued copy exists; no public full text has been found. It would give control positions, labels,
  breaker ratings and buses, and possibly drawing numbers. It covers most of section 3 below.
- [ ] **Measuring the real spacecraft.** The Gemini IV capsule is at the National Air and Space Museum.
  What counts: a curator-supplied measured survey, or scaled photogrammetry with known targets. Snapshots do not.
  See `docs/CABIN_GEOMETRY_SOURCE_LADDER.md` for how owner measurements are treated.

## 3. Cockpit controls to trace

Inventory completeness is currently 25 of 49 spec rows.

**12 untraced rows.** For each, give the SC-4 panel, the exact label and the positions and labels.
For breakers, also give the amp rating and the bus.
- [ ] PLATFORM switch (`PlatformOn`)
- [ ] ATT CONTROL SOURCE, OAMS/RCS (`AceSource`)
- [ ] RETRO ATT ALIGN (`RetroAttAlign`)
- [ ] Breakers: [ ] ACE [ ] ATT IND [ ] INSTR [ ] CABIN LTS [ ] COMPUTER [ ] PLATFORM [ ] UHF [ ] SUIT FAN [ ] SEQ

**8 proxies.** For each, find the real control or instrument it stands in for:
- [ ] CABIN LIGHTS [ ] PITCH RATE [ ] VOLT/AMP SEL [ ] RETRO DV FT/S
- [ ] PERIGEE DV FT/S [ ] APOGEE DV FT/S [ ] ABORT CONTROL [ ] UHF

**2 development helpers.** Confirm that nothing real sits in these places:
- [ ] RE-ENT BANK [ ] BLACKOUT

**Also:**
- [ ] Which SC-4 switches had guards or lever locks. None are marked now; the code supports both.
- [ ] The ATT CONTROL selector: its seven flown detents and their order.

## 4. Secondary calibration numbers (these do not block the gates)

Likely sources are SEDR 300 Section V and the flight reports.
- [ ] Electrical values. The topology is already sourced; see `docs/PRIORITY4_ELECTRICAL_STATUS.md`.
  - [ ] battery internal resistance
  - [ ] per-load currents
  - [ ] MAIN TEST load resistance
  - [ ] breaker trip thresholds
- [ ] OAMS thruster installation coordinates, other than the attitude-jet station and the TCA 9/10 arm.

---

## How to hand a source over

Drop the file in `reference/incoming/sc4/cabin/` or send a link, with:
1. a scan or photo of each relevant page or sheet, with the printed numbers readable;
2. the title block or title page: document number, revision, date, sheet;
3. anything saying which spacecraft it applies to (SC-4 or "S/C 3 & 4");
4. where it came from (archive, box and folder, or URL).

Claude then transcribes the values through `cabin_geometry_transcription_template.csv` with
locators and reconciles the frames. `datum_sheet.md`, `CabinDatum` and the traceability test are
updated together, and the M3C overlay tool is run.
