# Spacecraft 4 Panel Evidence Matrix

This audit compares the generated cockpit inventory introduced by M3B with `docs/COCKPIT_SPEC.md` and currently available Gemini IV / SEDR 300 evidence.

It does **not** validate placement. Every generated row is currently confidence D, so the main purpose is to distinguish:

- functionally plausible SC-4 items;
- generated proxies that do not match the historical instrument/control type;
- rows with no spec trace;
- source/configuration mismatches that should be fixed before M3C geometry QA.

## Evidence sources used

- `docs/COCKPIT_SPEC.md` — project master inventory.
- SEDR 300 Volume I — GT-3 / GT-4 / GT-7 configuration family:
  https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf
- Gemini IV Mission Report, MSC-G-R-65-3:
  https://ntrs.nasa.gov/citations/19670095754
- M3B generated inventory: `assets/data/cockpit/controls.csv`.

## Status vocabulary

- **functional-only** — source supports the control/display family or function, but exact SC-4 label/placement/dimensions are not yet sourced.
- **proxy-mismatch** — current generated object is a development proxy for a different historical instrument/control type.
- **inventory-blocked** — source evidence shows the present inventory/topology needs correction or more specific tracing before it should be treated as SC-4.
- **untraced** — no `COCKPIT_SPEC.md` row currently owns the generated object.
- **geometry-blocked** — function may be valid, but M3C placement remains confidence D.

## Generated inventory audit

| Generated ID | Spec ID | Evidence assessment | Current decision |
|---|---|---|---|
| `MainBatt1` | — | SEDR Vol I explicitly says SC-4 has four 45-Ah re-entry main batteries plus six 400-Ah adapter batteries. Current 3-switch model does not establish correct grouping/labels. | **inventory-blocked**; derive crew switch topology from SC-3/4 electrical figures before naming switches individually. |
| `MainBatt2` | — | Same as above. | **inventory-blocked**. |
| `MainBatt3` | — | Same as above; only three generated main-battery controls cannot be assumed historical. | **inventory-blocked**. |
| `MainBusLamp` | — | Main-bus monitoring/telelights exist in SEDR; exact SC-4 label and location not traced. | **untraced / geometry-blocked**. |
| `SquibBatt1` | — | SEDR Vol I specifies three 15-Ah squib batteries; exact crew switch grouping requires SC-3/4 figure evidence. | **inventory-blocked**. |
| `SquibBatt2` | — | Same; two generated controls must not be equated automatically with three batteries. | **inventory-blocked**. |
| `BusTie` | — | Bus-tie function is supported by Gemini electrical architecture; exact SC-4 switch label/location still needs figure locator. | **functional-only / untraced**. |
| `CcbLamp` | — | Common-control-bus monitoring is source-supported; exact telelight presentation untraced. | **functional-only / untraced**. |
| `CabinLights` | `L_CABIN_LIGHTS` | Spec describes cabin/panel lighting as rotary/thumbwheel 0–100; generated object is a 2-position toggle. | **proxy-mismatch**. |
| `CabinLightsLamp` | — | No owning spec row. | **untraced**; likely development feedback, not historical panel content. |
| `AcePower` | `L_ACE_PWR` | ACE power control is functionally supported by guidance/control documentation. | **functional-only / geometry-blocked**. |
| `AcePowerLamp` | — | No owning spec row. | **untraced**; verify whether SC-4 had a dedicated ACE indication or remove as a development-only aid. |
| `ComputerOn` | `C_COMP_ON` | Computer on/off control is present in the cockpit spec / guidance system. | **functional-only / geometry-blocked**. |
| `PlatformOn` | — | Platform controls belong to the pedestal/guidance system, but this exact generic `PLATFORM ON` row is not traced. | **untraced**; replace with source-correct platform control semantics. |
| `RcsRingA` | `L_RCS_A` | Independent RCS A/B ring operation is source-supported. | **functional-only / geometry-blocked**. |
| `RcsRingB` | `L_RCS_B` | Independent RCS A/B ring operation is source-supported. | **functional-only / geometry-blocked**. |
| `AttControl` | `C_ATT_MODE` | Historical spec lists DIRECT, PULSE, RATE CMD, RE-ENT RATE CMD, RE-ENT, HORIZ SCAN, PLATFORM. Generated rotary currently exposes only five positions. | **inventory-blocked**; current control is a functional subset, not the complete historical selector. |
| `LampTest` | — | Gemini indicators used test functions, but this exact dedicated button/location is not traced to an SC-4 row. | **untraced**; locate in panel figure before historical placement. |
| `FDAI` | `L_FDAI` | FDAI is strongly source-supported. | **functional-only / geometry-blocked**; ball markings, bezel dimensions and exact position still need source QA. |
| `FdaiOffFlag` | `L_FDAI` | OFF/unpowered indication is plausible as part of the FDAI installation, but should be traced to the actual instrument drawing/manual description. | **functional-only / geometry-blocked**. |
| `AltitudeNmi` | `L_ALT` | Spec calls for a round barometric/re-entry altitude gauge in feet; generated object is a numeric nautical-mile display. | **proxy-mismatch**; must not count as historical L_ALT completion. |
| `PitchRate` | `L_ARI` | Spec calls for the attitude-rate/cross-pointer instrument; generated object is a generic round pitch-rate gauge. | **proxy-mismatch**. |
| `MainBusVolts` | `C_ELEC_VOLTS` | Electrical voltmeter function is directly supported by SEDR. | **functional-only / geometry-blocked**. |
| `MainBusAmps` | `C_ELEC_AMPS` | Current monitoring is source-supported. | **functional-only / geometry-blocked**. |
| `MeterSel` | `C_METER_SEL` | Voltmeter/ammeter selector function is source-supported, but generated 5-position labels should be checked against the exact SC-4 monitor switch positions. | **functional-only**, exact detents **inventory-blocked** pending figure. |
| `OamsQty` | `C_OAMS_QTY` | OAMS quantity indication is source-supported; cockpit spec says 0–100%, generated gauge displays converted lbm to 450. | **proxy-mismatch** in calibration/units. |
| `CbAce` | — | Exact SC-4 breaker label/rating not traced. | **untraced / geometry-blocked**. |
| `CbAttInd` | — | Exact SC-4 breaker label/rating not traced. | **untraced / geometry-blocked**. |
| `CbInstr` | — | Retired 2026-09-25: sheets 3-4 draw no INSTR breaker (the right panel's BOOST / RETRO / LDG & REC / BIO MED INST breakers are instrumentation feeds, not this load). The instrument-lighting load follows the main bus. | **retired**. |
| `CbCabinLights` | — | Exact SC-4 breaker label/rating not traced. | **untraced / geometry-blocked**. |
| `CbComputer` | — | Retired 2026-09-25: no computer breaker is drawn; the pedestal COMPUTER ON / OFF switch (`ComputerOn`) switches the computer load. | **retired**. |
| `CbPlatform` | — | Exact SC-4 breaker label/rating not traced. | **untraced / geometry-blocked**. |
| `CbUhf` | — | Exact SC-4 breaker label/rating not traced. | **untraced / geometry-blocked**. |
| `CbSuitFan` | — | Exact SC-4 breaker label/rating not traced. | **untraced / geometry-blocked**. |
| `CbSequencer` | — | Retired 2026-09-25: sheet 4 draws the individual sequence breakers (the `CbSeqFeed` rows), not one SEQ breaker; the sequencer load follows the common-control bus. | **retired**. |

## High-priority corrections before M3C

### 1. Electrical control inventory

SEDR Volume I explicitly describes the SC-4 source configuration as:

- **four** 45-Ah, 16-cell main batteries in the re-entry module;
- **three** 15-Ah, 16-cell squib batteries;
- **six** 400-Ah, 16-cell adapter-module batteries used in lieu of fuel cells.

This does not by itself tell us that there must be one cockpit switch per battery. It does prove that the current generated names/counts cannot be treated as historical until the SC-3/4 electrical control figures establish the crew switching groups.

### 2. Historical instrument-type proxies

The following M3A/M3B objects are useful software demonstrations but should not contribute to historical cockpit completeness:

- `AltitudeNmi` -> must become the source-correct altitude gauge;
- `PitchRate` -> must become the correct rate/cross-pointer presentation;
- `OamsQty` -> must use the actual quantity scale/units;
- `CabinLights` -> must use the actual lighting control type/range.

### 3. ATT CONTROL selector completeness

The project cockpit spec currently lists seven modes, while the generated rotary has five. This may be intentional because only five ACE modes are implemented, but **implemented system modes and physical selector detents are different completeness measures**. The physical control should eventually represent the flown selector even if some positions initially produce an explicit `not_implemented` system state.

### 4. Circuit-breaker panel

The current breaker bank is a functional electrical test fixture. None of its rows currently has a `COCKPIT_SPEC.md` owner or exact SC-4 panel locator/rating source. M3C should treat it as **0% historically validated** until the SC-4 breaker schedule / panel photos are indexed.

## Evidence matrix by panel

| Panel | Functional inventory | Exact labels/detents | Dimensional placement | Historical status |
|---|---|---|---|---|
| Left switch panel | partial | partial / several untraced | none sourced | placeholder |
| Left instrument panel | core functions present, several proxy types | partial | none sourced | placeholder |
| Centre instrument panel | core electrical/OAMS monitor functions present | partial | none sourced | placeholder |
| Left circuit-breaker panel | functional fixture only | not traced | none sourced | placeholder |
| Other SC-4 panels | largely absent from generated inventory | not audited | not sourced | incomplete |

## M3C acceptance consequence

M3C should not be framed as merely "replace x/y coordinates." Before overlay QA can be meaningful, the generated inventory itself needs to be reconciled so that:

- every historical control has a stable `spec_id`;
- every development-only helper is marked as such and excluded from completeness;
- proxy instrument types no longer impersonate historical spec rows;
- SC-4 electrical controls reflect source-correct grouping and labels;
- the physical ATT CONTROL selector represents the correct detents;
- breaker rows are tied to an SC-4 breaker schedule or explicit photo/manual locator.

Only after those inventory corrections should the project promote placements from confidence D using drawing overlays.
## Reconciliation applied (calibration pass)

`controls.csv` now carries a `role` column validated by `CockpitLayout` and
reported by `CockpitLayout.coverage()` (`tests/unit/test_cockpit_layout.gd`
prints the inventory completeness). Decisions taken from the audit above:

| Audit decision | Applied as |
|---|---|
| Electrical inventory-blocked | SC-4 source inventory corrected (4 main, 3 squib, 6 adapter, `SC4_ELECTRICAL_EVIDENCE.md`); every battery switch, the bus tie, both bus lamps and the whole breaker bank are `untraced` until the SC-3/4 control figures and breaker schedule are indexed. |
| `AltitudeNmi` proxy-mismatch | Replaced by `AltitudeFt`, a round gauge in feet (0–100,000, L_ALT type), `historical`; dial markings still confidence D. |
| Guards (2026-09-25) | Hinged covers on `HiAltDrogue`, `Para`, `LandingAtt`, `ParaJett` (sheet 3, S65-18695) and `ManFireRetro` (sheet 3 only). Newly drawn: `JettFairing` (guarded, channel only), `SecGuidance` (guarded, momentary RGS; stand-in, channel only) and `OamsReg` (PULSE / SQUIB in a fixed channel guard; inert). `OamsReg` starts at SQUIB, as the flown S/C 4 at NASM shows it (panorama A19670209000; the sheet 3 drawing shows PULSE). It sits at its drawn position (58.2, 225.2) mm, the direct sheet-3 conversion of the guard's bushing. Re-registration 2026-09-26: the centre art's HEATERS toggles and their ink (with PULSE / SQUIB) were ~27 mm inboard of and ~14 mm above sheet 3 while the OAMS / RCS knob on the same row was within 3 mm; `HEATER_ROW_OFFSET` (27 mm right, 14 mm down) moves that group, confirmed by the NASM panorama's FC H2 / OAMS REG / knob spacing and the Static Article #5 main panel photo (NASM A19720490000, layout only) (see SC4_SOURCE_CHECKLIST "Centre HEATERS row re-registration"). |
| Voice control plate (2026-09-27) | The NO. 1 AUDIO / UHF-HF-KEYING / NO. 2 AUDIO art is re-authored from the direct sheet-3 conversion (`AUDIO_*` in `CabinCentreEquipment`, same numbers in the atlas generator): plate 196.3 to 36.6 mm high (was 211.5 to 49.2), -93.4 to 61.9 mm wide, wheel rows at the drawn 22.4 mm pitch, the drawn UHF / HF squelch wheels and UHF / HF / KEYING toggles. `UhfSel` moves from (-8, 191) to its drawn toggle (-15.4, 145.5). NASM panorama and Static Article #5 agree with the sheet, not the old art (see SC4_SOURCE_CHECKLIST "Voice control plate re-registration"). |
| BEACON / TM / TAPE bank (2026-09-27) | Re-authored from the direct sheet-3 conversion (`TELEMETRY_*` in `CabinCentreEquipment`, same numbers in the atlas generator): three abutting boxes x 63.0 to 141.0 mm, y 198.7 to 54.5 mm (was 80.7 to 138.9, 213.1 to 66.5 with gaps), nine passive toggles at their measured centres (were up to 17 mm high and 13 mm outboard). Its nine toggles are since drawn, inert controls (next row). Panorama and fisheye SI2006-6407 agree with the sheet layout (see SC4_SOURCE_CHECKLIST "BEACON / TM / TAPE bank re-registration"). |
| BEACON / TM / TAPE switches (2026-09-27) | Nine drawn, inert toggles (`BeaconResc`, `BeaconCAdpt`, `BeaconCRnty`, `TmCalib`, `TmStby`, `TmMode`, `TapePlybk`, `AntSel`, `HfAnt`) with the flown S/C 4 legends from NASM fisheye SI2006-6407 and the panorama. Beacon discrepancy closed in SEDR's favour: S/C 4 flew C-ADPT and C RNTY beacons, not sheet 3's S-BAND / C-BAND (the S/C 3 fit) or Static Article #5's C-BAND / C-BAND. HF ANT has the channel guard both flown photos show. All start lever down as displayed [estimated]. |
| Upper ECS bank (2026-09-27) | Re-authored from the direct sheet-3 conversion (`UPPER_*_MM` in `CabinCentreEquipment`, final face positions; same numbers in the atlas generator): toggles at 437.3 to 442.4 mm (were 446.7), lamps 470.3 to 473.1 mm, subplate down to the drawn bottom rule (423.5 mm). `SuitFanSel` moves from (-122.1, 446.7) to (-118.8, 437.3). Static Article #5 confirms the lamp-to-toggle spacing; it and the flown panorama show uneven toggle spacing in x where sheet 3 draws it even (owner item; see SC4_SOURCE_CHECKLIST "Upper ECS bank re-registration"). |
| Upper ECS bank x spacing (2026-09-28, owner decision) | Toggles, lamps and group outlines re-spaced in x from the photos, y unchanged: right half from the flown NASM panorama (rectified through the SECONDARY outline; spacing 1 : 1.08 : 1.43 : 1.00 from EVAP HEAT to CABIN FAN), left half from Static Article #5, both anchored at the sheet's SUIT FAN (-118.8), EVAP HEAT (-4.1) and CABIN FAN (113.6). Toggles x -88.4, -55.5, -28.2, -4.1, 22.0, 50.1, 87.4 (were -90.2, -61.7, -32.8, -4.1, 25.9, 54.7, 84.4); lamps -88.4, -71.9, -55.5, -4.8, 51.8, 69.1, 86.7 (were -93.4, -76.8, -60.4, -4.8, 51.9, 68.2, 84.5). `SuitFanSel` does not move. See SC4_SOURCE_CHECKLIST "Upper ECS bank x spacing". |
| Voice control plate details (2026-09-27) | MODE knobs at the drawn 7.9 mm radius with the flown RCD / UHF / INT / HF / HF DF legend around the pointer (NASM panorama; sheet 3 prints UHF / INT / HF / HF DT); UHF OFF / NO.1 / NO 2, HF OFF / ADPT / RNTY and KEYING PTT / VOX / CONT-INT-PTT position legends lettered from sheet 3. The knobs are passive art (no touch volume). |
| DC-DC CONV (2026-09-25) | `CbDcdcConv` is live on overhead row 0 head 0 and `DcdcConv` (SEC / OFF / PRI) replaces the passive "guarded device" art: sheet 4 draws a black bar knob with side lugs (600 dpi, ~(4421, 1616)), the bar-knob rotary style of COMPUTER and ATT CONTROL, not a guard. SEDR 300 X 10-61..10-62: the breaker's ON position supplies converter input power and arms the switch; PRI / SEC power that converter. Defaults ON / PRI (GT-4 Flight Plan, `SC4_SOURCE_EXTRACTION_2.md`). Output channel `elec.dcdc.powered`; its instrumentation loads are not modelled, and the `instr` load stays on the main bus. |
| Overhead LIGHTS ATT IND / OAMS CNTL PROP (2026-09-26) | Owner decisions on the passive-head mapping. `CbAttIndLights` (row 2 head 1, rot_deg 180) gates `att_ind_light`, the attitude-indicator lighting split out of `instr` (0.4 of 2.0 A, an equal per-instrument share for the two FDAIs; [estimated]; SEDR does not describe the breaker; only `elec.load.att_ind_light.powered` is published, as nothing renders lighting per instrument). `CbOamsCntlProp` (row 3 head 4, rot_deg 0) arms PROPELLANT OAMS: open, OAMS propellant is off with the switch ON. That reading is inferred from the legend only (Section VIII unavailable). Both default closed. ACME BIAS PWR, JETS, ACME 2 CNTL, RCS A/B 1-3 and 28 heads without a modelled load stay passive (37 in all). |
| Overhead CABIN FAN (2026-09-26) | `CbCabinFan` is live on row 1 head 7 (rot_deg 180) and feeds a new `cabin_fan` load: 1.5 A [estimated] (SEDR gives no current; half the estimated suit fan), rated 5 A like the suit fan breakers, behind the O2 HI RATE equipment disconnect (K7-7, sedr1.txt:4808-4810). Default ON: the SEDR ORBIT cabin loop runs the fan in orbit (VI 6-35, sedr1.txt:11377-11379). On S/C 3/4 the breaker is the fan's only switch (the combined CABIN FAN-O2 HI RATE switch is S/C 7). The fan hum plays for it too. 36 overhead heads stay passive. |
| SUIT FAN | `SuitFanSel` (NO. 1 / OFF / NO. 1 & 2) on the centre upper bank; `CbSuitFan2` live on the overhead SUIT FANS 2 head. |
| PLATFORM block | `PlatformReset` (RESET, inert) with the `PlatformAcc` / `PlatformAtt` lamps above the selector; ORB RATE and retrofire FREE are modelled in guidance. MAIN BATT 1-4 read TEST / OFF / ON bottom to top. |
| CONTROL POWER / PROPELLANT | `CtlPwrOams`, `CtlPwrRcsA`/`B` and `OamsProp` replace `AcePower` and `AceSource`; the ACE load follows the CONTROL POWER switches, RCS DIRECT fires a ring from the hand controller, translation needs MANUVR & ATT (semantics estimated). |
| Overhead breakers | `CbCabinLights`, `CbSuitFan` and `CbSeqFeed16`-`19` take their drawn overhead heads (O2 RATE CNTL and ACME 1 CNTL matched by legend) as lever switch/breakers, like every overhead head on sheet 4. SEDR 300 never gives the ON direction for the overhead; "up relative to the head's own legend = closed/ON" is inferred from the T/M AC head (ON printed above, OFF below) and the side panels' "closed (up) position". INSTR, COMPUTER, SEQ and EVENT TIMER stay in the left panel's provisional row. |
| Right switch/CB panel | Sheet 4 layout applied: `CbAce` is the ACME INV lever switch/breaker, `AcPower` (IGS / OFF / ACME) replaces `CbPlatform`, `AttIndPlt` gates the pilot's needles, BUSS TIE 1/2 move to their drawn row, and 25 drawn switches without modelled circuits are passive levers. Re-spaced to the sheet scale on 2026-09-26 (x 0.662 about the fit centre; CB rows ~42 mm apart; `SC4_SOURCE_CHECKLIST.md`, "Side panels at the sheet scale"). Plate re-fit, 2026-09-26: one plate, the drawn frame (331 × 220 mm aft, 195 mm forward; model 0.331 × 0.221 → 0.194 m), with MAIN and SQUIB BATTERIES on it 41.3 mm below the third CB row as sheet 4 draws them and S65-18695 shows them; `RightSwitchPanel` is merged in ("Side panel plate re-fit"). |
| Left switch/CB panel | Sheet 4 layout applied: lever `switch_breaker` controls at drawn positions, `AttIndCmd` (WITH FDI / OFF / W/O FDI) replaces `CbAttInd`, `CbUhf1`/`CbUhf2` (AUDIO & UHF T/R 1/2, one per UHF set) replace `CbUhf`. Fourteen drawn switches without modelled circuits are passive levers. Undrawn rows wait in a provisional top row. Re-spaced to the sheet scale on 2026-09-26 (x 0.662 about the fit centre; CB rows ~42 mm apart; `SC4_SOURCE_CHECKLIST.md`, "Side panels at the sheet scale"). Plate re-fit, 2026-09-26: one plate, the drawn frame (332 × 222 mm aft, 192 mm forward; model 0.331 × 0.221 → 0.194 m), with the arming/squib row on it 37.6 mm below the third CB row as drawn; `LeftSwitchPanel` is merged in ("Side panel plate re-fit"). |
| `Descent` | DESCENT FT/SEC (SEDR 300 sheet 3, the former PITCH RATE spot), 0–70 ft/s on the drawn non-linear dial: 0 at the top, 10, 20, 30, 50, 70 counter-clockwise at −42°, −85°, −116°, −148°, −178° (`scale_points`). Reads `dyn.descent_mps`, the rate of fall along the local vertical; the pneumatic lag and static-port behaviour are not modelled. Confidence C. |
| `OamsQty` proxy-mismatch (units) | Reads the new `prop.oams.qty_pct` channel on a 0–100 % scale (C_OAMS_QTY), `historical`. |
| `PitchRate` | Retired: S/C 4 shows rates on the FDAI needles (REF / MODE selectors on each wing, `FlightDirector`). Its sheet 3 spot is the DESCENT FT/SEC gauge (`Descent`). |
| `CabinLights` | The overhead CTR LIGHT WHT / OFF / RED switch (SEDR 300 p. 3-20, sheet 4); `historical`. The lamp-mounted rheostats and hatch floodlight selectors are not modelled. |
| `RetroDeltaV`, `ComputerDvPerigee`, `ComputerDvApogee` | Retired for the three-axis IVI (`Ivi`, `IviFwdAft`, `IviLeftRight`, `IviDnUp`; SEDR 300 sheet 3). Computer loading estimated. |
| `MeterSel` / `AmpSel` | Separate voltmeter (11 positions) and ammeter (7 positions) selectors as drawn on sheet 3 and described in SEDR 300 V 5-7, 5-18/5-19; `historical`. |
| ATT CONTROL selector | The seven detents in the SEDR 300 sheet 3 order and angles: clockwise from lower left, 45° apart, HORIZ SCAN, RATE CMD, DIRECT, PULSE, RE-ENT RATE CMD, RE-ENT, PLATFORM. The drawn 7th is PARA; PLATFORM is kept by owner decision 2026-09-24. `ctl.ace.mode` keeps ACE's mode numbers through the rotary `values` map. HORIZ SCAN publishes `ace.mode_implemented = false` and drives nothing. |
| `CabinLightsLamp`, `AcePowerLamp`, `LampTest`, `BankMode`, `BlackoutLamp` | `dev`: development-only helpers, excluded from completeness. All retired since: `BankMode` and `BlackoutLamp` on 2026-09-25 (nothing drawn at their `LeftConsole` spots; the RE-ENT bank command is now a stand-in law gated on COMPUTER MODE RE-ENT, the running computer and ATT CONTROL RE-ENT, with `ctl.guid.bank_mode` a row-less dev override; blackout is a comms phenomenon in SEDR 300 and `aero.blackout` has no cockpit indicator). No `dev` row remains. |
| `PlatformOn`, `AceSource`, `RetroAttAlign`, `RetroAuto`, `ChuteAuto` | `untraced`: functional stand-ins without a spec row (`RetroAuto` no longer claims L_RETRO_ARM). |
| Everything with a source-supported function and a matching prefab type | `historical`, still `placeholder` / confidence D until M3C geometry QA. |

Added after the audit, all `historical` / confidence D: `GetClock` (L_GET), `EventTimer` with `TimerDir`, `TimerStart`, `TimerStop`, `TimerReset`, `TimerSetMin`, `TimerSetSec` (L_EVT_TIMER), `CompMode` and `StartComp` (C_COMP_MODE, C_START_COMP). The computer itself is not modelled: the selector publishes its detent and `guid.comp.mode_implemented = false`.

M3C can now start from a reconciled inventory: the completeness report
separates realised, proxied and missing spec rows, and no proxy or helper
impersonates a historical control.
