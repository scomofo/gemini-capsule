# Cockpit Specification

This is the human-readable master list of controls and displays, cited by
source. Placement lives in `assets/data/cockpit/controls.csv`, whose rows
carry a `spec_id` pointing at an id in this document (or `-` for a row
not yet specified here); CI fails if a `spec_id` is not found below. Bus
channels used by either file must be registered in
`assets/data/cockpit/channels.csv`. Panels are generated from the CSV by
`CockpitLayout`; nothing is placed by hand.

Configuration baseline: **Spacecraft 4 (Gemini IV)**. Differences for other
spacecraft are recorded in a `variant` column. Gemini 3 (batteries, no
fuel cells, simpler panel) and Gemini 8+ (docking, radar) panels differ
materially.

Each row: `id | panel | type | label | positions/range | bus channel | source | confidence`.

Confidence: `A` drawing with dimensions, `B` drawing without dimensions or
clear photo, `C` inferred from description or partial photo, `D` guess.

## Panel regions (from FAM-PANEL, spacecraft 4)

```
              ┌───────────── Overhead ─────────────┐
   Left      ┌──────┐   Centre   ┌──────┐     Right
 (Cmd Pilot) │ Left │ ┌────────┐ │Right │   (Pilot)
   Panel     │ Sw.  │ │ Centre │ │ Sw.  │    Panel
             │Panel │ │ Panel  │ │Panel │
             └──────┘ └────────┘ └──────┘
        ┌── Left ──┐  ┌ Pedestal ┐  ┌── Right ──┐
        │ Console  │  │  Panel   │  │  Console  │
        └──────────┘  └──────────┘  └───────────┘
```

Model each as a separate scene keyed by name: `OverheadPanel`,
`LeftInstrumentPanel`, `LeftSwitchPanel`, `CentreInstrumentPanel`,
`RightSwitchPanel`, `RightInstrumentPanel`, `LeftConsole`, `Pedestal`,
`RightConsole`, plus `LeftCircuitBreakerPanel`, `RightCircuitBreakerPanel`
(on the side walls), and `WaterManagementPanel` (right side).

## Left instrument panel (command pilot) — displays

| id | type | label | range / notes | channel | src | conf |
|---|---|---|---|---|---|---|
| L_FDAI | fdai | FLIGHT DIRECTOR ATTITUDE INDICATOR | 8-ball, 3 rate needles, 3 error needles | guid.att.*, guid.rate.*, guid.err.* | FAM §5 | B |
| L_ARI | attitude_rate | RATE | ±10°/s pitch/yaw, ±20°/s roll (scale to confirm) | guid.rate.* | FAM §5 | C |
| L_ALT | gauge_round | ALTITUDE | 0–100,000 ft ×1000 (barometric, re-entry) | env.alt_baro | FAM §5 | B |
| L_ACCEL | gauge_round | ACCELEROMETER | −2 to +12 g | dyn.accel_x | FAM §5 | B |
| L_IVI | ivi | INCREMENTAL VELOCITY INDICATOR | 3-axis ft/s counters | guid.ivi.* | FAM §5 | B |
| L_EVT_TIMER | event_timer | EVENT TIMER | mm:ss up/down | time.event_timer | FAM §5 | B |
| L_GET | elapsed_time | ELAPSED TIME | hhh:mm:ss | time.get | FAM §5 | B |
| L_ABORT | lamp | ABORT | red, from ground command | seq.abort_lamp | FAM §5 | B |
| L_SEQ_LIGHTS | lamp[] | Sequence indicator column (e.g. SEP OAMS LINE, SEP ELECT, SEP ADAPT, ARM AUTO RETRO, RETRO ATT, IND RETRO ATT, SEP RETRO...) | amber/green, with press-to-test | seq.ind.* | FAM §5, FAM-PANEL | B |
| L_CLOCK | clock | GMT/ mission clock | | time.gmt | FAM §5 | C |

## Centre instrument panel — displays and controls

| id | type | label | range / notes | channel | src | conf |
|---|---|---|---|---|---|---|
| C_OAMS_PRESS | gauge_dual | OAMS FUEL / OXID PRESS | 0–600 psia | prop.oams.press_* | FAM §7 | B |
| C_OAMS_QTY | gauge_round | OAMS PROP QTY | 0–100 % | prop.oams.qty_pct | FAM §7 | B |
| C_RCS_PRESS | gauge_dual | RCS A / B PRESS | psia | prop.rcs_*.press | FAM §7 | B |
| C_ECS_CABIN_PRESS | gauge_round | CABIN PRESS | 0–15 psia | ecs.cabin.press | FAM §9 | B |
| C_ECS_O2 | gauge_dual | O2 QTY / PRESS | | ecs.o2.* | FAM §9 | B |
| C_ELEC_VOLTS | gauge_round | MAIN BUS VOLTS | 0–35 V, selectable | elec.meter.volts | FAM §8 | B |
| C_ELEC_AMPS | gauge_round | MAIN BUS AMPS | 0–100 A, selectable | elec.meter.amps | FAM §8 | B |
| C_METER_SEL | rotary_switch | VOLT/AMP select | positions: MAIN A, MAIN B, FC1..., BATT... | elec.meter.sel | FAM §8 | B |
| C_ATT_MODE | rotary_switch | ATTITUDE CONTROL MODE | DIRECT, PULSE, RATE CMD, RE-ENT RATE CMD, RE-ENT, HORIZ SCAN, PLATFORM | ctl.ace.mode | FAM §6 | B |
| C_MDIU | mdiu | MANUAL DATA INSERTION UNIT | keyboard 0–9, CLEAR, ENTER, READ OUT; 7-digit readout; address selector | guid.mdiu.* | FAM §6 | B |
| C_COMP_MODE | rotary_switch | COMPUTER MODE | PRE-LN, ASC, CTCH-UP, RNDZ, RE-ENT | guid.comp.mode | FAM §6 | B |
| C_COMP_ON | toggle_switch | COMPUTER ON/OFF | | guid.comp.on | FAM §6 | B |
| C_START_COMP | pushbutton | START COMP | momentary, lamp | guid.comp.start | FAM §6 | B |
| C_MAL_LIGHTS | lamp[] | MALFUNCTION lights (e.g. FUEL CELL ΔP, O2 HI RATE, CABIN PRESS...) | | sys.mal.* | FAM §5 | C |

## Right instrument panel (pilot) — displays

Mirror of key flight instruments plus systems monitoring; v1.0 models
these as displays only. List to be completed from FAM-PANEL for spacecraft
4: FDAI (right), rate indicator, ECS suit/cabin temperature, propellant
temperature, electrical (fuel cell stack meters, Gemini 5+), radar
displays (Gemini 6+, variant).

## Left switch panel and left console (command pilot) — controls

| id | type | label | positions | channel | src | conf |
|---|---|---|---|---|---|---|
| L_ATT_HAND_CTL | hand_controller | ATTITUDE HAND CONTROLLER | 3-axis, mounted on the centre pedestal between crew | ctl.hand_controller.* | FAM §6 | B |
| L_MANEUVER_CTL | translation_controller | MANEUVER CONTROLLER | 3-axis T-handle, left side | ctl.maneuver.* | FAM §6 | B |
| L_ACE_PWR | toggle_switch | ACE POWER | ON / OFF | ctl.ace.power | FAM §6 | B |
| L_RCS_A, L_RCS_B | toggle_switch | RCS RING A/B | ON / OFF (with SQUIB arm) | prop.rcs_a.enable | FAM §7 | B |
| L_OAMS_ENABLE | toggle_switch | OAMS | ON/OFF | prop.oams.enable | FAM §7 | B |
| L_RETRO_ARM | toggle_switch (guarded) | RETRO ROCKET ARM | AUTO / OFF / MANUAL | seq.retro.arm | FAM §10 | B |
| L_RETRO_FIRE | pushbutton (guarded) | RETRO FIRE | momentary | seq.retro.fire_manual | FAM §10 | B |
| L_SEP_OAMS | pushbutton | SEP OAMS LINE | | seq.sep_oams | FAM §10 | B |
| L_SEP_ELEC | pushbutton | SEP ELECT | | seq.sep_elec | FAM §10 | B |
| L_SEP_ADAPT | pushbutton | SEP ADAPT | | seq.sep_adapter | FAM §10 | B |
| L_SEP_RETRO | pushbutton | JETT RETRO | | seq.sep_retro | FAM §10 | B |
| L_DROGUE | pushbutton | DROGUE | | seq.chute.drogue | FAM §10 | B |
| L_PARA | pushbutton | PARA | | seq.chute.main | FAM §10 | B |
| L_LANDING_ATT | pushbutton | LANDING ATT | two-point suspension | seq.chute.landing_att | FAM §10 | B |
| L_LANDING_SQUIB | toggle_switch | LANDING SQUIB | ARM/SAFE | seq.landing_squib_arm | FAM §10 | B |
| L_BOOST_INSERT | toggle_switch | BOOST-INSERT | (sequence panel) | seq.boost_insert | FAM §10 | C |
| L_ABORT_HANDLE | d_ring | EJECTION D-RING | between the knees | seq.eject | SEAT | B |
| L_CABIN_LIGHTS | rotary/thumbwheel | CABIN / PANEL LIGHTING | 0–100 | cabin.lights.* | FAM §8 | C |
| L_VOX | rotary | UHF VOL / VOX sensitivity | | comms.* | FAM §11 | C |
| L_UHF_SEL | rotary_switch | UHF | OFF / T-R / RCV ... | comms.uhf.mode | FAM §11 | C |

## Overhead panel

Electrical power: fuel cell / battery selection, main bus ties, squib
bus arm, common control bus; plus ECS and water management switches.
Full row list to be extracted from FAM §8/§9 panel drawings.

## Pedestal

Attitude hand controller mount, IMU/platform controls (PLATFORM: ALIGN /
ORB RATE / FREE; CAGE), horizon-sensor switches, sequence bus arms, water
gun, and the abort-mode switches on some spacecraft.

## Right switch panel and right console (pilot)

Fuel cell controls (5+), cryogenic O2/H2 quantity readouts, biomed
recorder, experiment switches, radar (6+). Visual-only in v1.0 except
where a checklist item requires the pilot to operate it, in which case the
command pilot may reach it in the sim if the seat spacing permits (check
reach in blockout).

## Circuit breaker panels

Left wall (command pilot) and right wall (pilot) hold the majority of the
~100+ circuit breakers, grouped by system. Model all breakers as
`circuit_breaker` instances with the electrical system treating each as a
gate. Exact breaker list from FAM §8 schematics; label text from FAM-PANEL
photographs. Confidence C until photos are cross-checked.

## Non-panel interactables

| id | type | notes |
|---|---|---|
| HATCH_L / HATCH_R | hatch_handle | Locking handle, hinge, opening in pad/post-landing phases only |
| SEAT_L_ADJ | seat_adjust | Seat position (limited) for eye-point calibration |
| WINDOW_L / WINDOW_R | static | Three-pane window with correct frame and the outer pane's optical distortion effect; the left window was the primary one for the command pilot |
| WATER_GUN | grab | Drinking water dispenser (cosmetic v1.0) |
| CHECKLIST | grab | Flight-plan book, page-turn, mounted on the panel with velcro |
| SUN_FILTER | grab | Window sun shade (cosmetic) |

## Open questions (to resolve from sources before modelling)

1. Exact centre-panel angle and distance to design eye point (SEDR-DWG).
2. Which sequence-light labels and order were flown on SC-4 vs later.
3. Range and calibration of the accelerometer and altitude gauges.
4. FDAI ball markings and the colour convention on the Gemini ball (grey/black hemispheres with a different marking scheme from Apollo).
5. Whether the MDIU readout used electroluminescent digits or mechanical drums (affects the instrument prefab).
