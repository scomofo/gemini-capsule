# SC-4 source checklist

Primary McDonnell/NASA installation documents for the Gemini IV (SC-4) crew
station are not obtainable for this simulator (owner decision 2026-09-24).
The working basis is the dimensions register,
[`REQUIRED_DIMENSIONS_REGISTER_v2.md`](../reference/incoming/sc4/cabin/REQUIRED_DIMENSIONS_REGISTER_v2.md)
(v2.1, 2026-09-24), with its evidence alongside it under
`reference/incoming/sc4/cabin/`. It uses a ladder of evidence levels:

- **L0:** a primary source, where one exists;
- **L1:** proxies such as measured hardware or museum records;
- **L2:** derivations, with the arithmetic shown;
- **selected simulacra:** stand-in values, each with a bound and a named way to replace it.

This checklist tracks the work that turns the register into runtime geometry.

**Gates:** M1C (cabin and crew-station calibration) and M3C (panel geometry to under 1 cm) stay open. Proxy and
derived geometry supports a working build; it does not close either gate
(register, "Test tripwires").

**Evidence rules:** every value carries its register row, its source or
derivation, a bound, and the datum-sheet tag it earns:
- `[drawing]` for a dimension printed in a primary source;
- `[derived]` for shown arithmetic;
- `[estimated]` for a selected simulacrum;
- `[owner]` for an owner working datum.

Photos without a solved camera, proportions taken from perspective line
art, and web prose or AI summaries are not evidence.

---

## 1. Crew-station geometry, staged

| # | Register row | Value | Status |
|---|---|---|---|
| [x] 1 | D7 window extent | 0.356 × 0.203 m across × along (14 × 8 in inner pane, TN D-3669) | applied, `[drawing]` |
| [x] 2 | D7 window shape and tilt | truncated-ellipse outline fitted to the TN D-5471 schlieren photos, `[estimated]`; narrow end inboard `[owner]` (unsourced). The ~35° is the viewing incidence (NASA Ames 1968), not a pane rotation; the model's eye-to-window incidence is ~18°, a D1 input | applied |
| [ ] 3 | D1 design eye point | stays (−0.42, +0.20, 0) `[owner]`. Only the eye-to-pan vector is estimated (ΔY ≈ +0.43 m, ΔZ ≈ +0.65 m, ±0.10 m at least), and it is an assumption-laden working estimate, not a derivation | redone in v2.1; no runtime change |
| [ ] 4 | D3 seat pan / reference point | the model's pan sits ~0.10 m aft of the eye; a 34°-reclined torso puts it several decimeters forward. Directional finding only: the provisional cut target is withdrawn | seat re-pitch (owner decision) |
| [ ] 5 | D2 backrest 34° from the thrust/vehicle axis | TN D-4031 p. 18 and Fig. 32; value high confidence, datum reading medium-high, not closed. Not `seat_back_angle_deg` (that is backrest-vs-spine): representing it means re-pitching the whole seat with the 12°/8° cants kept | seat re-pitch (owner decision), ideally after 52-87155 |
| [ ] 6 | D4 seat spacing | 0.84 m retained `[owner]`; no source confirms or refutes | graduation path only |
| [x] 7 | D5 centre tower/panel width | 0.295 m wide (was 0.36) and, from the sheet 3 aspect, 0.473 m tall (was 0.726); centre controls re-mapped, pedestal raised to meet it, wings 32.5 mm inboard | applied, positions `[estimated]` |
| [x] 8 | D5 remaining panel extents | measured on sheets 3–4 (`tools/measure_sedr_panels.py`, datum sheet table) and applied to the pedestal, water management, overhead and both wings; side switch/CB panels are perspective views, no metric extent | applied where the sheets are front views |
| [x] 8a | D5 panel positions via the Fig. 2-4 stations grid | cabin frame registered to the Z stations (eye at Z135.8 ±2 in, two anchors agreeing to 1.3 cm); every panel face gated inside the outer mould line (`CabinStations`, `test_cabin_station_grid`). The figure places no panel, so positions stay `[estimated]` inside that bound; the wings and side CB panels sit against the skin. The vessel cone now follows the drawn 20.5° OML 1 cm inside it, from Z108.24 to Z173.99 (was 11.6°, and outside the OML forward of ~Z137). The 1 cm inset is unsourced | registered and gated; vessel cone applied |
| [ ] 9 | D5 panel angles | unattested anywhere; carry ±10° bounds | graduation path only |
| [ ] 10 | D6 hatch clear opening | open. 0.70 × 1.20 m stays `[owner]`; the 28 × 33 in web figure is withdrawn (no source traced) | graduation path only |
| [ ] 11 | D8 reach | 0.95 m `[estimated]`, ±0.10 m; a reach derivation from RP-1024 arm-reach tables is future work | future |

## 2. Evidence files

The deep-hunt evidence is in the repo under `reference/incoming/sc4/cabin/`,
with the PDFs and images in Git LFS:

- [x] `eye-point/`: the RP-1024 eye-height evidence and the search trail
- [x] `hatch-window/`: TN D-3669, the NASA Ames (Oct 1968) edge-constraints report, and the GT-7/8/9/12 window evaluation, with `SOURCE.txt`
- [x] `panels-deep/`: the scale verification and deep report, SEDR 300 Vol. 2, Gemini Design Features, switch specifications and the working imagery
- [x] `seat/SETP-seegemini.pdf`
- [x] TN D-4031 at `reference/SEAT/`

## 3. Cockpit controls to trace

Inventory completeness after the 2026-09-24 tracing pass: 47 of 72 spec rows
historical, 15 proxied, 10 missing, 2 untraced and 2 development rows
(`test_cockpit_layout.gd` prints the current figure). The earlier "25 of 49"
count predated later inventory work.

**Traced 2026-09-24 from SEDR 300 Fig. 3-5 sheets 3-4** (`COCKPIT_SPEC.md`,
"Power and mode controls traced from Figure 3-5"). Each runtime row is now a
`proxy` of the drawn control:
- [x] PLATFORM (`PlatformOn`) and RETRO ATT ALIGN (`RetroAttAlign`) → pedestal PLATFORM selector, OFF / CAGE / SEF / BEF / CAGE / FREE
- [x] ATT CONTROL SOURCE (`AceSource`) → pedestal CONTROL POWER OAMS, MANUVR & ATT / ATT / OFF (RCS A/B: ACME / OFF / DIRECT)
- [x] Breakers: ACE → right ACME INV; ATT IND → ATT IND WITH FDI / OFF / W/O FDI; CABIN LTS → overhead LIGHTS CABIN; COMPUTER → pedestal COMPUTER ON / OFF; PLATFORM → right AC POWER IGS / OFF / ACME; UHF → left AUDIO & UHF T/R 1-2; SUIT FAN → overhead SUIT FANS 1-2
- [x] INSTR and SEQ: no SC-4 control found; retired, with their loads unswitched (see "Stand-in breakers (2026-09-25)" below)
- [x] Left switch/circuit breaker panel (2026-09-25): sheet 4 draws its "breakers" as lever switch/breakers, not push-pull heads. A new `switch_breaker` control (lever up = closed, a trip drops it) takes every drawn left-panel circuit, at positions measured off the 600 dpi render: three rows on `LeftCircuitBreakerPanel` (y = 23.8, -39.8, -105 mm, about 36 mm apart along a row; re-spaced to the sheet scale on 2026-09-26, see "Side panels at the sheet scale" below) and the arming/squib row on `LeftSwitchPanel`. The drawing is fitted with one uniform scale to a 400 mm span; the panel plates themselves stay estimated. Live: AUDIO & UHF T/R 1/2, BOOST CUTOFF 1/2, RETRO AUTO/MAN, TR-5, SEQ LIGHTS PWR/CNTL, PARA CNTL, ATT IND CNTL RETRO, BOOST-INSERT CNTL 1/2, RETRO SEQ CNTL 1/2, LANDING SEQ CNTL 1/2, SEQ LIGHTS TEST and BRIGHT/DIM, ATT IND. Passive levers only (circuits not modelled): COAX CNTL, UHF RELAY, TONE VOX, HF XMTR RCVR ADAPT/RE-ENTRY, ANT CNTL, WHIP ANTENNAS HF/UHF/DIPLEX, both ELECT TIMER, ECS IND LTS, IND LT TEST, ATT IND CNTL LDG. Rows the left panel does not draw (ACE, INSTR, CABIN LTS, COMPUTER, PLATFORM, SUIT FAN, SEQ, EVENT TIMER, O2 HI RATE, RCS SQUIB 1/2, ACME CNTL) sit in a provisional top row until the right-panel and overhead pass.
- [x] Right switch/circuit breaker panel (2026-09-25): laid out from sheet 4 the same way, at about the same scale (rows y = 22.6, -42.3, -105 mm, re-spaced 2026-09-26 as below; MAIN and SQUIB BATTERIES on `RightSwitchPanel`). ACME INV (`CbAce`, now a lever switch/breaker), AC POWER IGS / OFF / ACME (`AcPower`, replaces `CbPlatform`; the platform load needs IGS), the pilot's ATT IND (`AttIndPlt`) and BUSS TIE 1/2 are live. Twenty-five drawn switches are passive levers (BOOST/RETRO/LDG & REC/BIO MED INST, DCS PWR, FC O2 & H2, SCAN HTR, COOLANT INT, EXP PWR/CNTL, RADAR PWR, RCS HTRS A/B, TAPE RCDR, FUEL CELL, FC PANEL, SPT-MAG BOOM, BIO MED RCDR, RCS HTR, E-S SENSOR). Known difference: the drawing puts MAIN BATT ON at the top; the model's lever still has TEST at the top.
- [x] Overhead breakers (2026-09-25): legends read off the 600 dpi render (upper three rows printed inverted). Six live breakers (now levers: see "Overhead levers" below) take their drawn heads: LIGHTS CABIN (`CbCabinLights`), SUIT FANS 1 (`CbSuitFan`), RCS SQUIB 1/2 (`CbSeqFeed17`/`18`), and, matched by legend only, O2 RATE CNTL for the O2 HI RATE feed (`CbSeqFeed16`) and ACME 1 CNTL for the ACME CNTL feed (`CbSeqFeed19`). 41 heads stay passive (superseded: 40 once SUIT FANS 2 went live, and all of them are now levers; see "Overhead levers" below). Still provisional on the left panel's top row: INSTR, COMPUTER, SEQ and EVENT TIMER, which no sheet 4 legend matches.
- [x] CONTROL POWER and PROPELLANT (2026-09-25): the pedestal blocks as drawn on sheet 3. `CtlPwrOams` (MANUVR & ATT / ATT / OFF), `CtlPwrRcsA`/`B` (ACME / OFF / DIRECT) and the PROPELLANT switches `OamsProp`, `RcsRingA`/`B` replace ACE POWER and the ATT CONTROL SOURCE knob (owner decision 2026-09-25). The ACE is powered when OAMS is at ATT or MANUVR & ATT or a ring is at ACME; it flies OAMS while OAMS control power is on, otherwise the ACME rings (re-entry modes: the rings). DIRECT fires that ring's jets straight from the hand controller (owner decision); MANUVR & ATT is needed for translation. Section VIII, which would define these, is missing, so the semantics are estimated.
- [x] Stand-in breakers (2026-09-25): EVENT TIMER (`CbEventTimer`, CB8-14) takes the second switch of the left panel's second row. SEDR 300 IV 4-42..4-43 lists that row as ELECTRONIC TIMER (CB8-43), EVENT TIMER (CB8-14), BOOST CUTOFF 1, 2..., while sheet 4 prints ELECT TIMER on both of the first two. COMPUTER, INSTR and SEQ are retired: no such breakers are drawn. The computer load is switched by the pedestal COMPUTER switch; the instrument-lighting and sequencer loads follow their buses. The temporary top row is empty, and every cockpit row is now historical apart from two development helpers (since retired; see "2 development helpers" below).
- [x] SUIT FAN selector (2026-09-25): the centre panel's upper-left SUIT FAN switch (SEDR 300 III: SUIT FAN NO. 1 / OFF / NO. 1 & 2; sheet 3 prints NO. 1 / OFF / NO. 2) is `SuitFanSel`, standing off 64 mm on the projecting upper bank (new layout parameter `z_mm`). NO. 1 runs fan 1 through overhead SUIT FANS 1; NO. 1 & 2 also runs fan 2 through SUIT FANS 2 (`CbSuitFan2`, now live). The O2 HI RATE equipment disconnect (IV 4-15: K7-7 removes power from both suit fan power supplies) inhibits both. Fan 2's current is estimated equal to fan 1's.
- [x] PLATFORM block (2026-09-25): sheet 3 draws ACC (lamp), RESET (pushbutton) and ATT (lamp) in a row above the selector, with the ORB RATE legend at its top detent. RESET and the lamps are placed (`PlatformReset`, `PlatformAcc`, `PlatformAtt`); what drives them is source-pending, so RESET is inert and the lamps light only on lamp test. ORB RATE follows `reference/gemini_platform_gimbal_kinematics.json`: anchored to the local vertical on selection, roll and yaw inertially free, pitch torqued down at 246.4 deg/hr. Retrofire (automatic at TR or MAN FIRE RETRO) "puts the platform in the free mode" (SEDR 300 sequence descriptions): guidance holds FREE from the first retro motor until the crew next moves the selector. Flown end to end, across mid-orbit and mid-burn checkpoints, in `tests/scenarios/test_orb_rate_retro_free.gd` (2026-09-26).
- [x] Overhead levers (2026-09-25): sheet 4 draws every overhead head with the side panels' lever glyph (hex nut, dark field, white bat), and SEDR 300 calls it the "overhead switch/circuit breaker panel", with breakers set "to the ON position". The 23 live overhead breakers (TCA 1-16, LIGHTS CABIN, SUIT FANS 1/2, O2 RATE CNTL, ACME 1 CNTL, RCS SQUIB 1/2) are now `switch_breaker` levers (`face_style=overhead`, `rot_deg` 180 in the inverted rows 0-2), and the 40 passive heads are drawn as levers in their drawn poses: up (closed/ON) except the centred ACME BIAS PWR and the SEC/PRI drivers, ACME LOGIC and JETS selectors, drawn at PRI or YAW-ROLL. The TCA numerals are printed below their heads; the push-pull caps and their white band are gone. SEDR 300 never gives the ON direction for the overhead; "up relative to the head's own legend = closed/ON" is inferred from the T/M AC head (ON printed above, OFF below) and the side panels' "closed (up) position".
- [x] MAIN BATT order (2026-09-25): the switches read TEST / OFF / ON from bottom to top, so ON is up as on every other lever; bus values are unchanged (0 OFF, 1 ON, 2 TEST).
- [x] Lever head size (2026-09-25): measured on the 600 dpi render of sheet 4 at the sheet scale (0.3263 mm per 300 dpi px, so 0.163 mm per 600 dpi px; `tools/measure_sedr_panels.py`). The lever switch/breaker glyph is the same on the overhead and both side panels: 101-102 px across corners and 88-89 px across flats to the outer edge of a ~4 px line (medians over 30-40 heads on each panel), so ~97 px (15.8 mm) across corners and ~84 px (13.7 mm) across flats on the line centres. The nut is now 15.8 mm across corners (was 18 mm on the overhead, 15 mm on the passive side levers, a 16 mm round bushing on the live side levers), with the dark field scaled with it (11.4 mm, was 13 mm). One set of constants and meshes (`CabinOverheadEquipment.NUT_*`, `FIELD_*`, `LEVER_*`, `nut_mesh()`, `field_mesh()`, `lever_mesh()`) now draws the overhead heads, the live `switch_breaker` (both faces) and the passive side levers: a 15 mm lever at a 25° throw on the same pivot, replacing the live side lever's 30 mm stick on an 8 mm bushing and the passive side lever's ~22 mm stack. The live side lever kept its 30 x 60 x 50 mm touch volume at the time. The TCA numerals sit 35 px (11.4 mm) below their heads, the drawn head-to-numeral spacing (was 36 px). Checklist steps now read ON / OFF for lever switch/breakers (PULL / PUSH stays for a push-pull `circuit_breaker`), and the cockpit guide's reader says ON / CLOSED and OFF / OPEN for them. The side levers' 30 x 60 x 50 mm touch volume has since been shrunk for the sheet-scale pitch. Resolved (2026-09-26): the side panels were laid out ~1.5 times the sheet scale (about 146 px at 600 dpi, 23.8 mm at the sheet scale, between neighbouring levers along a row, against the model's ~36 mm pitch); the 400 mm fit was too generous, and sheet 4 draws the side panels at the overhead's scale. See "Side panels at the sheet scale" below.
- [x] Side panels at the sheet scale (2026-09-26): sheet 4 draws the side switch/circuit breaker panels at the same scale as the overhead, and the 2026-09-25 fit that stretched them to a 400 mm span (0.493 mm per 300 dpi px, 1.51 times the 0.3263 mm/px sheet scale) was too generous. Evidence: the lever nut glyph is identical in pixels on all three panels (88-89 px across flats at 600 dpi) and at the sheet scale is within 4% of the 9/16 in panel nut on a 15/32 in bushing, so a true-size nut would be drawn ~59 px across flats if the side panels were drawn smaller; the along-row pitch and glyph size stay constant along a row (metric along rows); and photo S65-18695 (right panel, MAIN and SQUIB BATTERIES) gives a toggle pitch of 1.8 nut diameters, ~27-31 mm, against the sheet's 26-30 mm and the old model's 37-45 mm. Owner decisions (2026-09-26): (1) every live side-panel control (41: 29 left, 12 right) and the passive side art (`LEFT_PASSIVE`, `RIGHT_PASSIVE`, `LEFT_GROUPS`, `RIGHT_GROUPS`, the row rules and the end rails in `CabinSideEquipment`) is re-spaced by 0.662 (0.3263 / 0.493) about each panel's fit centre, x about the plate centre line; (2) on the CB plates y re-spaces about the third CB row (y = -105 mm, the fit's datum), so the CB rows are ~42 mm apart as drawn (left rows y = -19.7, -61.8, -105 mm; right -20.5, -63.5, -105 mm), while the switch-panel rows keep their y and the `LeftSwitchPanel` / `RightSwitchPanel` plates keep their datum gap; (3) the estimated 0.48 m plates stay for now (open item below). Lever pitch is now ~24 mm (closest live pair 23.4 mm), the batteries ~25-30 mm. The standard `switch_breaker` face's touch volume shrinks from 30 x 60 x 50 mm to 21 x 26 x 28 mm and its pinch reach from 18 mm to 11 mm (the overhead face's scaled from 18.6 mm to ~24 mm), so neighbouring levers' volumes do not meet (`test_touch_arbitration.gd`). Lettering follows the sheet: per-lever legends and live captions on the side panels are 4 mm (capitals ~2.8 mm; the sheet prints ~2.9 mm) and wrap inside the gap to their nearest neighbour, group headings stay 4.3 mm (the sheet's are ~4.2 mm capitals, slightly larger; kept smaller so neighbouring headings clear at the new pitch), and no side-panel text overlaps another or a lever head (`test_cockpit_lettering.gd`). The row rules, headings and end rails re-space with the controls, leaving wider blank margins at the plate ends; the plate-edge fasteners stay on the unchanged plates.
- [ ] Side panel plate re-fit (follow-up to "Side panels at the sheet scale"): sheet 4 draws the left switch/CB panel ~0.36 m long (top edge 0.364 m, bottom 0.324 m) and ~0.20-0.24 m deep including the arming row, which it puts ~38 mm below the last CB row, not on a separate plate ~130 mm below. The `CabinDatum` plates are still the estimated 0.48 x 0.30 m CB plates and 0.48 x 0.16 m switch plates. Re-fit the outlines (and the switch-row gap) against the NASM panorama, then re-run the sill, pressure-vessel and outer-mould-line, hatch-frame and reach gates (`test_cabin_station_grid.gd`, `test_panorama_layout.gd`, `test_hatch_detail.gd`, `test_cabin_blockout.gd`).
- [ ] Amp ratings and buses for all of the above: not on the sheets; still needed from Section V or a breaker schedule

To promote a proxy to `historical`, the runtime control has to become the drawn
one: the right type and positions, on the right panel.

**8 proxies.** For each, find the real control or instrument it stands in for:
- [x] CABIN LIGHTS [x] PITCH RATE [x] VOLT/AMP SEL [x] RETRO DV FT/S
- [x] PERIGEE DV FT/S [x] APOGEE DV FT/S [x] ABORT CONTROL [x] UHF
  - RETRO / PERIGEE / APOGEE DV (2026-09-24): the three numeric readouts stood in for the IVI. Sheet 3 draws one three-axis Incremental Velocity Indicator: FWD/AFT, L/R and DN/UP three-digit counters with their direction lamps, and three spring-return rockers under them.
    - `Ivi` (display) and `IviFwdAft` / `IviLeftRight` / `IviDnUp` (rockers) replace the readouts at the drawn spots.
    - The counters show velocity still to gain along the body axes and count down on thrust (`dyn.thrust_accel_body`).
    - A new orbit-adjust solution loads its perigee burn into FWD/AFT. How the flown computer resolved a solution into IVI axes is in the missing Section VIII, so that loading and the 10 ft/s-per-second rocker slew are estimated.
    - The IVI holds no checkpoint state: a restore shows blank counters until the next load.
  - PITCH RATE (2026-09-24): S/C 4 has no separate rate instrument. Each wing carries a REF (RDR / PLAT / CMP) and a MODE (RATE / MIX / ATT) selector beside its FDAI (sheet 3), and the crew read rates and attitude errors on the flight director needles.
    - Both FDAIs now carry roll, pitch and yaw needles (the pilot's FDAI is now live), driven by `FlightDirector` through each wing's `FdiRef*` / `FdiMode*` selectors.
    - RATE shows body rates; ATT shows attitude error to the platform target, which is the retro attitude once retro bias is applied, so the needles null at retro attitude as the SEDR describes.
    - MIX shows roll rate with pitch and yaw error. The SEDR only says the roll channel goes to mix mode for re-entry, so that split is estimated, as are the needle full scales (10 deg/s, 10 deg).
    - RDR has no source on S/C 4 and CMP steering is not modelled.
    - The round PITCH RATE gauge is retired. Its spot on sheet 3 is now the DESCENT FT/SEC gauge (`Descent`, dial marks measured off the drawing).
  - CABIN LIGHTS (2026-09-24): SEDR 300 p. 3-20 describes three flood lamps, each with a rheostat on the lamp fixture. The two hatch floodlights have WHITE-OFF-RED selectors, and the centre floodlight's WHITE-OFF-RED switch is in the overhead's forward row. Sheet 4 draws it as CTR LIGHT (WHT / OFF / RED), third row, first head. `CabinLights` is now that switch at its drawn head, publishing 1 WHT / 0 OFF / 2 RED; the model's floodlight turns red on RED. The lamp-mounted rheostats and hatch floodlight selectors are not modelled.
  - ABORT CONTROL (2026-09-24): SEDR 300 Fig. 4-1 draws the S/C 3 and 4 handle as a ball knob in a V gate on a yellow-and-black striped plate. NORMAL is at the top of the left arm, SHUTDOWN at the bottom and ABORT at the top of the right arm, so ABORT is reached only through SHUTDOWN. The Section IV text places it on the command pilot's side, next to the left switch/CB panel in the figure. `AbortHandle` is now a `gate_lever` with that gate, on the left console where it already was. Plate and gate dimensions are estimated from the figure's proportions. The long rod on sheet 3's wing edge also appears on the sequence-panel column in Fig. 4-1, so it is not the abort handle.
  - VOLT/AMP SEL (2026-09-24): S/C 3 and 4 carry "a conventional voltmeter and ammeter, with associated selector switches" (SEDR 300 V 5-7). Sheet 3 draws both full-circle dials, read at 600 dpi and against V 5-18/5-19:
    - ammeter, 7 positions 51.4° apart: 2A, 2B, 2C, BT, 1A, 1B, 1C;
    - voltmeter, 11 positions 32.7° apart: 1A, 1B, 1C, 2A, 2B, 2C, BT, M, S1, S2, C.
    `MeterSel` is the voltmeter selector and the new `AmpSel` (`ctl.elec.amp_sel`) the ammeter's. The meters take their sourced ranges: 0-50 V and, on S/C 4, 0-20 A.
  - UHF (2026-09-24): the centre panel's UHF block draws a 3-position NO.1 / OFF / NO.2 toggle (sheet 3). `UhfSel` is now that toggle, thrown sideways at the drawn spot; NO.1 and NO.2 both power the UHF load. The squelch thumbwheel stays passive art.

**2 development helpers.** Confirm that nothing real sits in these places:
- [x] RE-ENT BANK [x] BLACKOUT
  - Retired (2026-09-25): sheets 3 and 4 draw nothing at the two `LeftConsole` spots, so `BankMode` and `BlackoutLamp` are gone and no `dev` row remains.
  - RE-ENT BANK: the real re-entry roll chain is ATT CONTROL RE-ENT RATE CMD, then RE-ENT, with COMPUTER MODE at RE-ENT (SEDR 300 IV re-entry sequence, sedr1.txt:5188-5214): the crew rolls by hand in RE-ENT RATE CMD, then the computer computes and commands roll in RE-ENT. `guid.bank_cmd_deg` now comes from a stand-in law (not the historical onboard law, PHYSICS.md 3.4): full lift (bank 0) while the computer is powered and running (START COMP latched) in RE-ENT and ATT CONTROL is at RE-ENT; otherwise RE-ENT only damps roll. `ctl.guid.bank_mode` stays as a row-less test/dev override (0 LIFT UP, 1 HALF 60, 2 LIFT DOWN 180) with no cockpit control. `entry_chutes` starts the computer in RE-ENT instead of setting the helper; `entry_zero_lift_manual` stays in RE-ENT RATE CMD with a manual roll hold, since the GT-4 computer failed.
  - BLACKOUT: SEDR 300 treats re-entry blackout as a communications phenomenon only (sedr1.txt:14580-14600: ionization blackout and the R & R antenna gap), with no cockpit indicator. `aero.blackout` stays and still feeds the ground network, the checklist and the procedures.

**Also:**
- [x] Which SC-4 switches had guards or lever locks (2026-09-25).
  - Hinged covers, high confidence (sheet 3 and photo S65-18695): HI ALT DROGUE, PARA, LDG ATT (hinge below) and PARA JETT (hinge above). `pushbutton.gd` gained `guarded` / `guard_hinge`: the first actuation lifts the cover and a press registers only with it up; wheel-up or a finger drawn across the face shuts it. The procedure runner lifts a closed cover before pressing, and the checklist reads "LIFT COVER, PRESS".
  - Hinged cover, medium confidence (sheet 3 only): MAN FIRE RETRO (hinge left).
  - Newly drawn: JETT FAIRING (`JettFairing`, guarded pushbutton at the top of the sequence strip, channel only: no fairing is modelled); SEC GUIDANCE (`SecGuidance`, guarded RGS / centre / IGS switch with momentary RGS on the abort handle plate, SEDR 300 III; a stand-in that publishes its channel only); OAMS REG PULSE / SQUIB (`OamsReg`, a toggle in a fixed black slotted channel guard, drawn and inert because its function is unsourced). It starts at SQUIB, as the flown S/C 4 at NASM shows it (panorama A19670209000); the sheet 3 drawing shows PULSE (owner decision 2026-09-25).
  - Placement: JETT FAIRING sits on the strip's column 31.1 mm above SEP SPCFT, the drawn spacing (the sheet conversion, 600 dpi px at 0.1632 mm/px from the centre panel's border, puts it at -119.8 / 395.2 mm, but the strip rows sit ~13 mm above that conversion). OAMS REG takes the centre art's passive OAMS REG toggle and its PULSE / SQUIB ink, as `UhfSel` and `SuitFanSel` took theirs, and keeps the art position 32.8 / 235.3 mm (owner decision); the direct sheet-3 conversion gives 58.5 / 228.2 mm, about 26 mm outboard, so the centre art row may be offset. SEC GUIDANCE is offset from the abort knob at the sheet scale in the plate's frame (87.1 mm right, 3.5 mm up), since the abort plate itself is estimated.
  - No lever locks on the ARM / SQUIB switches (owner decision 2026-09-25).
- [x] DC-DC CONV (2026-09-25): the overhead DC-DC CONV breaker (row 0 head 0, `CbDcdcConv`) and the row 2 SEC / OFF / PRI selector (`DcdcConv`) are live. Sheet 4 draws the selector as a black bar with side lugs (research crop s4_dcdc_conv.png), the bar-knob rotary style of COMPUTER, ATT CONTROL and PROPELLANT, so the passive "guarded device" art is gone; `DcdcConv` draws a bar knob (`knob_style=bar`) at the measured knob centre with the legend and detents in the bank's inverted ink.
  - Function (SEDR 300 X 10-60..10-62, sedr1.txt:21697-21742; v2.txt:23904-23948): two converters, one a standby, supply the instrumentation system with regulated +5 / +24 / -24 VDC. The breaker's ON position supplies their input power and arms the switch; SEC or PRI powers that converter. Modelled as two 0 A main-bus loads behind the breaker (input bus and current unsourced: 0 A keeps the energy budget), plus `elec.dcdc.powered` / `elec.dcdc.converter`.
  - Defaults: breaker ON, selector PRI. The GT-4 Flight Plan power configuration lists DC-DC CONVERTER PRI (`SC4_SOURCE_EXTRACTION_2.md`); SEDR runs the instrumentation throughout the mission (sedr1.txt:18345-18347) and turns AC power and instrumentation OFF only after impact (Fig. 4-2); that post-landing step is not in the procedures.
  - Not connected: SEDR's loads for the output (sensors, signal conditioners, PCM multiplexers / encoders, telemetry references) are not modelled. The `instr` load (instrument lighting and displays) stays on the main bus: no source puts it behind the converters.
  - Overhead counts are now 24 live lever switch/breakers (the 23 above plus DC-DC CONV), 39 passive heads, the live CTR LIGHT and DC-DC CONV selectors and the live recock handle. The remaining passive heads go live only where a modelled load exists, after the owner settles the ambiguous mappings.
- [x] Overhead passive heads (2026-09-26): each of the 39 passive heads was mapped against its SEDR function and the loads the sim models (research table; rule: a head goes live only where its load is modelled). Owner decisions:
  - LIGHTS ATT IND (row 2 head 1, `CbAttIndLights`) is live. SEDR does not describe it (Section III covers only the floods). It gates a new attitude-indicator lighting load, `att_ind_light`, split out of the instrument-lighting load `instr`; the rest of `instr` stays on the main bus with no breaker. Split current [estimated]: no source gives lighting currents, so the two FDAIs take an equal share of the 2.0 A `instr` estimate per lit display instrument (2 of 11: two FDAIs, six gauges, two clocks, the IVI) = 0.36 A, rounded to 0.4 A; `instr` keeps 1.6 A, so the budget is unchanged with the breaker closed. Rated 5 A like LIGHTS CABIN (synthetic protection only). Nothing renders lighting per instrument (the cabin backlight follows `instr` as a whole), so the load publishes `elec.load.att_ind_light.powered` and nothing consumes it yet.
  - OAMS CNTL PROP (row 3 head 4, `CbOamsCntlProp`) is live. It arms the pedestal PROPELLANT OAMS switch (`ctl.prop.oams`): open, the switch has no effect and OAMS propellant is off to the ACE and the translation jets (`oams_propellant.gd`). Inferred from the legend only, because Section VIII is not available. Default closed, no load current, no rating (0 A like the other logic breakers).
  - ACME BIAS PWR, JETS, ACME 2 CNTL and RCS A 1-3 / RCS B 1-3 stay passive until Section VIII (or another source for the ACME and RCS control circuits) turns up.
  - The other 28 heads stay passive: no modelled load (beacons, telemetry transmitters, coolant pumps and valves, cryogenics, heaters, cabin fan (live since, see CABIN FAN below), AUX RECP, CALIB, OAMS CNTL REG 1/2, drivers, ACME LOGIC).
  - Both breakers default closed and restore from the bus (or closed) in sparse checkpoints, so missions are unchanged. Overhead counts are now 26 live lever switch/breakers, 37 passive heads, the live CTR LIGHT and DC-DC CONV selectors and the live recock handle.
- [x] CABIN FAN (2026-09-26): the overhead CABIN FAN head (row 1 head 7, `CbCabinFan`, rot_deg 180 in the inverted row) is a live lever switch/breaker feeding a new `cabin_fan` load, the way SUIT FANS 2 was done. It had stayed passive only because no cabin-fan load existed; the O2 HI RATE disconnect relay was already modelled.
  - Function: the cabin fan circulates cabin air through the cabin heat exchanger (SEDR 300 VI 6-35, ORBIT cabin loop, sedr1.txt:11377-11379). On S/C 3 and 4 the cabin fan and O2 HI RATE functions are separate; only S/C 7 combines them in one CABIN FAN-O2 HI RATE switch (sedr1.txt:7164-7166), so on S/C 4 the overhead breaker is the fan's switch. The equipment disconnect relay K7-7 "removes power from the cabin fan power supply and the two suit fan power supplies" (sedr1.txt:4808-4810): the load carries the same `ecs.equipment_disconnect` inhibit as the suit fans.
  - Default ON (breaker closed): the SEDR ORBIT cabin loop runs the fan in orbit, and the pre-launch cabin purge actuates it (sedr1.txt:11227-11231). No flight-plan line for the cabin fan was found. Missions start with it running; it stops with the suit fans at O2 HI RATE and restarts at RECOCK.
  - Current [estimated] 1.5 A on the main bus: neither sedr1.txt nor v2.txt gives a cabin-fan current or power, so it is half the estimated 3.0 A suit fan, for one small circulating fan. This adds 1.5 A to the main-bus budget throughout the mission. Rated 5 A, the synthetic fan-breaker rating of SUIT FANS 1 and 2 (`BREAKER_OVERLOAD_SCENARIOS.md`); the candidate package's "ECS CABIN FAN 10 A" stays unpromoted.
  - The audio director's fan hum also plays when only the cabin fan runs. Sparse checkpoints restore the lever from the bus, or closed when the save predates it. Overhead counts are now 27 live lever switch/breakers and 36 passive heads (27 with no modelled load).
- [x] BEACONS legend (2026-09-26): sheet 4 prints the overhead BEACONS group (row 0 heads 1-4) as S, C, RESC and ACQ. That is the S/C 3 fit: SEDR 300 gives S/C 3 a C-band and an S-band beacon, armed by the BEACONS-C and BEACONS-S overhead breakers (sedr1.txt:13906-13952). For S/C 4 the text lists two C-band beacons and no S-band beacon (sedr1.txt:13688-13692), armed by the "BEACONS - C RNTY and C ADPT circuit breakers on S/C 4" (sedr1.txt:13872-13876). RESC (recovery) and ACQ (acquisition aid) agree for both. So sheet 4's beacon legends appear to be S/C 3's, not S/C 4's as flown. The four heads stay passive (no beacon load is modelled); the model prints only the BEACONS group heading, not the per-head legends, so the art needs no change.
- [ ] Open: the S/C 4 BEACONS legends. Find a source that shows the flown S/C 4 overhead (a photo of the panel, or an S/C 4-effective drawing) to settle whether heads 1 and 2 read C RNTY / C ADPT, and whether the rest of sheet 4's overhead legends are also S/C 3's.
- [ ] Open follow-up: the centre art row that holds OAMS REG. `OamsReg` sits at the art's 32.8 / 235.3 mm, but the direct sheet-3 conversion puts it at 58.5 / 228.2 mm, about 26 mm outboard. Re-register that art row against sheet 3 (and the NASM panorama) and move the row, and `OamsReg` with it, if the offset is confirmed.
- [x] The ATT CONTROL selector: its seven detents and their order. Sheet 3 draws them clockwise from lower left, 45° apart, with the knob at PULSE straight up: HOR SCAN, RATE CMD, DIRECT, PULSE, RATE CMD (RE-ENT), RE-ENT, PARA. The SEDR telemetry list (p. 361) gives the same order with PLATFORM in place of PARA.
  - Applied (2026-09-24): `AttControl` takes the drawn order and angles. A new rotary `values` parameter keeps `ctl.ace.mode` at ACE's mode numbers, so procedures, checkpoints and the bus are unchanged. The orbit-coast checkpoint's detent index is updated to match.
  - The 7th detent stays PLATFORM by owner decision (2026-09-24), because the Gemini IV retro and entry procedures fly in it. Sheet 3's PARA (pitch bias to the attitude balls for landing, SEDR p. 119, CB12-8) is recorded here as the drawn S/C 4 label and is not modelled.

## 4. Secondary calibration numbers (these do not block the gates)

- [ ] Electrical values. The topology is already sourced; see `PRIORITY4_ELECTRICAL_STATUS.md`.
  - [ ] battery internal resistance
  - [ ] per-load currents
  - [ ] MAIN TEST load resistance
  - [ ] breaker trip thresholds
- [ ] OAMS thruster installation coordinates, other than the attitude-jet station and the TCA 9/10 arm.

## 5. Graduation paths (optional; no longer the plan)

These would upgrade rows if they ever arrive (register, "Archive ladder"):
1. Purdue Aeon reproduction of McDonnell Print 52-87155 (seat installation anchor), which would firm up D1, D3 and D4.
2. Boeing Historical Services, St. Louis: panel installation drawings (D5 positions and angles).
3. NASM Technical and Scale Drawings customized search: panel installation and hatch measurements.
4. NARA Fort Worth RG 255: Report 8635 and crew-station drawings.
5. Heritage Auctions lot 50040, hatch-shingle blueprints (D6).

## How to hand a source over

Drop the file in `reference/incoming/sc4/cabin/` or send a link, with:
1. a scan or photo of each relevant page or sheet, with the printed numbers readable;
2. the title block or title page: document number, revision, date, sheet;
3. anything saying which spacecraft it applies to (SC-4 or "S/C 3 & 4");
4. where it came from (archive, box and folder, or URL).

It is then transcribed through `reference/incoming/sc4/cabin_geometry_transcription_template.csv`
with locators. `reference/datum_sheet.md`, `CabinDatum` and
`tests/unit/test_cabin_datum_traceability.gd` are updated together.
