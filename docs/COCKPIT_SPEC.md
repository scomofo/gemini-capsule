# Cockpit Specification

Human-readable SC-4 cockpit inventory. Runtime placement is generated from
`assets/data/cockpit/controls.csv`; every historical/proxy row carries a
`spec_id` from this document. Geometry remains placeholder/confidence D until
dimensioned crew-station installation evidence is available.

Configuration baseline: **Spacecraft 4 (Gemini IV)**. Source locators below
refer to the reviewed SEDR 300 Volume I copy unless another source ID is named.
The uploaded Volume I explicitly omits the detailed Section VIII guidance and
control supplement, so selector identity and mission use may be source-backed
while ACE gains/deadbands/control-law scaling remain source-pending.

Confidence: `A` dimensioned drawing, `B` drawing/manual/photo, `C` inferred,
`D` placeholder/guess.

## Panel regions

SEDR 300 Figure 3-5 (S/C 4 sheets 3/5 and 4/5) establishes panel identity and
qualitative topology. Section IV p. 4-41 further states that the **Sequence
Panel is on the left side of the Center Panel**. Metric panel planes are not
established by these figures.

Runtime panel scene names remain `LeftInstrumentPanel`,
`CentreInstrumentPanel`, `RightInstrumentPanel`,
`OverheadPanel`, `Pedestal`, `LeftConsole`, `RightConsole`,
`LeftCircuitBreakerPanel`, `RightCircuitBreakerPanel`, and
`WaterManagementPanel`. `LeftSwitchPanel` and `RightSwitchPanel` merged into
the side circuit-breaker plates on 2026-09-26: sheet 4 draws each side
switch/circuit breaker panel, arming or battery row included, as one plate
(`SC4_SOURCE_CHECKLIST.md`, "Side panel plate re-fit").

## Command-pilot instruments

| id | type | label | range / notes | channel | src | conf |
|---|---|---|---|---|---|---|
| L_FDAI | fdai | FLIGHT DIRECTOR ATTITUDE INDICATOR | 8-ball plus rate/error needles; detailed Section VIII behavior source-pending | guid.att.*, guid.rate.*, guid.err.* | FAM VIII supplement missing | C |
| L_FDI_REF | rotary_switch | REF | flight director reference RDR / PLAT / CMP, one beside each FDAI; S/C 4 has no radar and CMP steering is not modelled, so only PLAT drives the needles | ctl.fdi.{cmd,plt}.ref | SEDR 300 Fig. 3-5 sheet 3 | B |
| L_FDI_MODE | rotary_switch | MODE | flight director needles RATE / MIX / ATT, one beside each FDAI; S/C 4 has no separate rate indicator (MIX split estimated) | ctl.fdi.{cmd,plt}.mode | SEDR 300 Fig. 3-5 sheet 3; IV (roll mix) | B |
| L_ALT | gauge_round | ALTITUDE | standard aircraft altimeter used during landing | dyn.alt_m | FAM IV 4-59 | B |
| L_DESCENT | gauge_round | DESCENT FT/SEC | 0 to 70 ft/s, non-linear dial (10, 20, 30, 50, 70 marks measured off the drawing); reads the rate of fall along the local vertical, pneumatic lag not modelled | dyn.descent_mps | SEDR 300 Fig. 3-5 sheet 3 | C |
| L_ACCEL | gauge_round | LONG ACCEL | −6 to +16 g, positive/negative memory pointers | dyn.accel_g | FAM IV 4-51 | B |
| L_EVT_TIMER | event_timer | EVENT TIMER | starts from liftoff; current extra set/start/stop controls remain structural until exact panel operation is located | time.event_timer | FAM IV 4-42..4-43 | C |
| L_GET | elapsed_time | ELAPSED TIME | mission elapsed display | time.get | FAM | C |
| L_ABORT | lamp | ABORT | two red indicators, one per pilot, illuminate on abort command | seq.abort_lamp | FAM IV 4-50 | B |
| L_40K | lamp | 40K FT | amber cue from 40,000-ft barostat when landing control/light circuits are armed | seq.ind.40k | FAM IV 4-59 | B |
| L_10_6K | lamp | 10.6K FT | amber cue from 10,600-ft barostat; cue only, does not deploy a chute | seq.ind.10_6k | FAM IV 4-59 | B |
| L_IVI | ivi | INCREMENTAL VELOCITY INDICATOR | three-axis ft/s counters with FWD/AFT, L/R, UP/DN direction lamps; counts down on sensed thrust, loaded by the computer (loading estimated) | guid.ivi.* | SEDR 300 sheet 3 | B |
| L_IVI_INSERT | toggle_switch | IVI MANUAL INSERT | three spring-return rockers AFT/FWD, L/R, DN/UP under the IVI counters | ctl.ivi.* | SEDR 300 sheet 3 | B |

## Center panel — Sequence Panel (SC-4)

SEDR 300 IV pp. 4-53..4-56 describes the following crew-visible behavior.
`telelight_switch` means the illuminated face is also the crew push control;
amber is a cue and green is confirmation only where the source says so.

| id | type | label | behavior | channel | src | conf |
|---|---|---|---|---|---|---|
| C_IND_RETRO_ATT | telelight_switch | IND RETRO ATT | TR−5 amber on S/C 3/4; press selects retro FDI bias; green confirms selection | ctl.seq.ind_retro_att / seq.ind.ind_retro_att | FAM IV 4-53..4-54 | B |
| C_SEP_SPCFT | telelight_switch | SEP SPCFT | press after SECO with BOOST–INSERT armed to separate spacecraft from launch vehicle; green-only confirmation from separation sensors | ctl.seq.sep_spcft / seq.ind.sep_spcft | FAM IV 4-10..4-12; 4-53; III Fig. 3-5 sheet 3 p. 3-23 | B |
| C_O2_HI_RATE | telelight_switch | O2 HI RATE | powered selection opens high-rate routing; TR−5 amber; green follows the powered post-TR−5 confirmation latch, reset by powered RECOCK | ctl.seq.o2_hi_rate / seq.ind.o2_hi_rate | FAM IV Fig. 4-5 and 4-54; VI Fig. 6-8 and 6-27..6-28 | B |
| C_BTRY_PWR | telelight | BTRY PWR | TR−5 amber; green only when all four MAIN BATTERIES switches are ON | seq.ind.btry_pwr | FAM IV 4-54; V 5-14 | B |
| C_RCS | telelight_switch | RCS | TR−5 amber; held powered RETRO squib contact fires both rings' isolation; Common Control separately latches green confirmation | ctl.seq.rcs_activate / seq.ind.rcs | FAM IV Fig. 4-5 p. 4-14; 4-16; 4-54 | B |
| C_SEP_OAMS | telelight_switch | SEP OAMS LINES | TR−30 amber; press seals/severs propellant lines and lower wiring; green | ctl.seq.sep_oams / seq.ind.sep_oams | FAM IV 4-55 | B |
| C_SEP_ELEC | telelight_switch | SEP ELECT | TR−30 amber; press fires upper wire guillotines; green | ctl.seq.sep_elec / seq.ind.sep_elec | FAM IV 4-55 | B |
| C_SEP_ADAPT | telelight_switch | SEP ADAPT | TR−30 amber; press fires adapter separation pyros; green after 2-of-3 separation sensing | ctl.seq.sep_adapt / seq.ind.sep_adapt | FAM IV 4-55 | B |
| C_ARM_AUTO_RETRO | telelight_switch | ARM AUTO RETRO | TR−30 amber; press arms electronic-timer retrofire path; green | ctl.seq.arm_auto_retro / seq.ind.arm_auto_retro | FAM IV 4-55..4-56 | B |
| C_MAN_FIRE_RETRO | pushbutton | MAN FIRE RETRO | redundant manual start of retro sequence when retro buses/rocket squibs are armed; hinged cover (hinge left) drawn on sheet 3, no photo confirms it (medium confidence) | ctl.seq.man_fire_retro | FAM IV 4-56; Fig. 3-5 sheet 3 | B |
| C_JETT_FAIRING | pushbutton | JETT FAIRING | guarded (hinged cover, hinge left) at the top of the sequence strip; IV 4-12: fires the nose fairing and scanner cover jettison relays. Publishes its channel only: no nose fairing or scanner cover is modelled | ctl.seq.jett_fairing | FAM IV 4-12; Fig. 3-5 sheet 3; photo S65-18695 | B |
| C_JETT_RETRO | telelight_switch | JETT RETRO | amber after 45-s timer; press severs/jettisons retro section and scanner heads and removes retro-bias indications | ctl.seq.jett_retro / seq.ind.jett_retro | FAM IV 4-56 | B |

SEDR 300 p. 4-41 says the sequence system has two pushbuttons, eight
telelight/switches and one telelight, while the detailed pp. 4-53..4-56 text
names more illuminated functions across the Main Instrument Panel. Until the
exact SC-4 panel figure is transcribed control-by-control, do **not** use that
count to delete a named function or claim exact ordering.

## Center/right system instruments

| id | type | label | range / notes | channel | src | conf |
|---|---|---|---|---|---|---|
| C_OAMS_PRESS | gauge_dual | OAMS FUEL / OXID PRESS | 0–600 psia | prop.oams.press_* | FAM | C |
| C_OAMS_QTY | gauge_round | OAMS PROP QTY | 0–100 % | prop.oams.qty_pct | FAM X | B |
| C_RCS_PRESS | gauge_dual | RCS A / B PRESS | psia | prop.rcs_*.press | FAM | C |
| C_ECS_CABIN_PRESS | gauge_round | CABIN PRESS | 0–15 psia | ecs.cabin.press | FAM VI | B |
| C_ECS_O2 | gauge_dual | O2 QTY / PRESS | | ecs.o2.* | FAM VI | B |
| C_ELEC_VOLTS | gauge_round | VOLTMETER | S/C 3/4 main/common-control/OAMS-squib buses; BT plus MAIN BATTERY TEST; adapter 1A–2C | elec.meter.volts | FAM V 5-18 | B |
| C_ELEC_AMPS | gauge_round | AMMETER | S/C 3/4 battery/adapter monitoring; selector is separate historically | elec.meter.amps | FAM V 5-15..5-18 | B |
| C_METER_SEL | rotary_switch | VOLTMETER SELECTOR | 11 positions: 1A–2C, BT, M (main), S1/S2 (OAMS squib buses), C (common control) | ctl.elec.meter_sel | FAM V 5-18/5-19; SEDR 300 sheet 3 | B |
| C_AMMETER_SEL | rotary_switch | AMMETER SELECTOR | 7 positions: BT and adapter batteries 1A–2C | ctl.elec.amp_sel | FAM V 5-18 | B |
| C_MDIU | mdiu | MANUAL DATA INSERTION UNIT | detailed behavior requires Section VIII or equivalent source | guid.mdiu.* | FAM VIII supplement missing | C |
| C_COMP_MODE | rotary_switch | COMPUTER MODE | PRE-LN / ASC / CTCH-UP / RNDZ / RE-ENT; detailed behavior source-pending | ctl.comp.mode | FAM VIII supplement missing | C |
| C_COMP_ON | toggle_switch | COMPUTER | ON / OFF | ctl.comp.on | FAM IV 4-22 (re-entry OFF action) | C |
| C_START_COMP | pushbutton | START COMP | momentary lamped control; detailed computer behavior source-pending | ctl.comp.start | FAM IV 4-22 | C |

## Attitude / propulsion controls

| id | panel | type | label | positions / notes | channel | src | conf |
|---|---|---|---|---|---|---|---|
| C_ATT_MODE | Pedestal | rotary_switch | ATTITUDE CONTROL | DIRECT / PULSE / RATE CMD / RE-ENT RATE CMD / RE-ENT / HORIZ SCAN / PLATFORM | ctl.ace.mode | FAM IV 4-22; X 10-26 | B |
| L_RCS_A, L_RCS_B | Pedestal | toggle_switch | CONTROL POWER RCS A / B | ACME / OFF / DIRECT under the pedestal CONTROL POWER legend; crew place both to ACME to check the RCS thrusters | ctl.ctlpwr.rcs_a, ctl.ctlpwr.rcs_b (ACME powers the ACE on that ring; DIRECT fires it from the hand controller, estimated) | FAM III Fig. 3-5 sheet 3 p. 3-23; IV (RCS RING A/B to ACME) | B |
| P_PROPELLANT | Pedestal | toggle_switch | PROPELLANT OAMS, RCS A / B | ON / OFF; a system's jets fire only with its propellant switch ON. PROPELLANT OAMS is armed by the overhead OAMS CNTL PROP breaker (O_OAMS_CNTL_PROP) | ctl.prop.oams, ctl.prop.rcs_a, ctl.prop.rcs_b | FAM III Fig. 3-5 sheet 3 p. 3-23 | B |
| L_ATT_HAND_CTL | pedestal | hand_controller | ATTITUDE HAND CONTROLLER | 3-axis; detailed scaling source-pending | ctl.hand_controller.* | FAM X 10-32 crew-control telemetry; VIII supplement missing | C |
| L_MANEUVER_CTL | command station | translation_controller | MANEUVER CONTROLLER | 3-axis; detailed mapping source-pending | ctl.maneuver.* | FAM VIII supplement missing | C |

## S/C-4 electrical crew controls

Section V establishes the **crew switching topology**, not just battery count.

| id | panel | type | label | positions / behavior | channel | src | conf |
|---|---|---|---|---|---|---|---|
| R_MAIN_BATTERIES | right switch/CB panel | toggle[] | MAIN BATTERIES 1–4 | TEST / OFF / ON (bottom to top, ON up as drawn); TEST works with meter BT selection; all four ON makes BTRY PWR green | ctl.elec.main_batt_1..4 | FAM V 5-7; 5-14..5-18 | B |
| R_SQUIB_BATTERIES | right switch/CB panel | toggle[] | SQUIB BATTERIES | No.1/2 include UMB for prelaunch external squib-bus power; batteries remain ON through mission until landing | ctl.elec.squib_batt_1..3 | FAM V 5-10..5-13 | B |
| R_BUS_TIES | right switch/CB panel | toggle[] | BUS-TIE | normally OFF; each provides Main Bus power to an OAMS squib bus when required | ctl.elec.bus_tie_1/2 | FAM V 5-12 | B |
| O_OAMS_TCA_BREAKERS | overhead switch/CB panel | switch_breaker[] | TCA 1–16 | individually labelled OAMS attitude 1–8 and maneuver 9–16 thruster circuit breakers; runtime open inhibits matching thruster; ratings and detailed feed topology unmodelled | ctl.elec.cb.oams_tca_1..16 | FAM III Fig. 3-5 sheet 4 p. 3-24 | B |
| O_O2_RECOCK | overhead switch/CB panel | pull_handle | O2 HI RATE RECOCK | rightmost cable ring mechanically closes high-rate path and restores normal recirculation; held reset contact requires Common Control/O2-HI-RATE feed to reset electrical latches | ctl.ecs.o2_recock | FAM III Fig. 3-5 sheet 4 p. 3-24; IV 4-14..4-15; VI 6-29 and 6-41 | B |
| R_ADAPTER_POWER | right instrument panel | toggle[] | SECT 1/2 PWR, CNTL, stacks 1A–2C | on S/C 3/4 these fuel-cell-labelled controls switch the six adapter-module batteries; stack released=ON, depressed=OFF | ctl.elec.sect* / ctl.elec.stack_* | FAM V 5-7; 5-11..5-13 | B |

The runtime may retain estimated internal resistance/load currents, but it must
not expose one invented cockpit toggle per adapter battery.

## Left switch/circuit-breaker panel — sequence power and squib arming

| id | type | label | positions / behavior | channel | src | conf |
|---|---|---|---|---|---|---|
| L_SEQ_LIGHT_TEST | toggle_switch | SEQ LIGHTS TEST | AMBER / OFF / RED & GREEN | ctl.seq.lights_test | FAM IV 4-46 | B |
| L_SEQ_LIGHT_BRIGHT | toggle_switch | SEQ LIGHTS | BRIGHT / DIM | ctl.seq.lights_bright | FAM IV 4-46..4-47 | B |
| L_SEQUENCE_FEEDS | circuit_breakers | CB3-8/21 CB3-1/11 CB4-1/2/3/28 CB5-2/33/80 CB8-16 CB6-1 CB1-13 CB12-7 | source-identified ideal contacts; placement/rating uncalibrated | ctl.elec.cb.* | FAM IV 4-43..48 and Fig 4-10 | C |
| L_BOOST_INSERT_ARM | toggle_switch | BOOST-INSERT | SAFE / ARM | ctl.seq.boost_insert_arm | FAM IV 4-47 | B |
| L_RETRO_PWR_ARM | toggle_switch | RETRO PWR | SAFE / ARM; arms retro common-control and retro squib paths | ctl.seq.retro_power_arm | FAM IV 4-47 | B |
| L_RETRO_JETT_ARM | toggle_switch | RETRO JETT | SAFE / ARM; jettison interlock | ctl.seq.retro_jett_arm | FAM IV 4-48; V 5-13 | B |
| L_LANDING_ARM | toggle_switch | LANDING | SAFE / ARM; powers landing common-control and squib buses | ctl.seq.landing_arm | FAM IV 4-48; XII 12-2 | B |
| L_RETRO_SQUIB_ARM | toggle_switch[] | RETRO ROCKET SQUIB 1–4 | SAFE / ARM individually | ctl.seq.retro_squib_1..4 | FAM IV 4-48 | B |

## Landing sequence controls

| id | panel | type | label | behavior | channel | src | conf |
|---|---|---|---|---|---|---|---|
| P_HI_ALT_DROGUE | Pedestal | pushbutton | HI ALT DROGUE | fires drogue relays/mortar and cabin-air-inlet relays; hinged cover, hinge below (sheet 3, photo S65-18695) | ctl.seq.hi_alt_drogue | FAM IV 4-58 | B |
| P_PARA | Pedestal | pushbutton | PARA | disconnects drogue; starts 2.5-s delay before R&R/main-deploy pyros; hinged cover, hinge below (sheet 3, photo S65-18695) | ctl.seq.para | FAM IV 4-58 | B |
| P_LDG_ATT | Pedestal | pushbutton | LDG ATT | fires single-point release to establish two-point suspension; extends descent/recovery antennas; hinged cover, hinge below (sheet 3, photo S65-18695) | ctl.seq.landing_att | FAM IV 4-58 | B |
| P_PARA_JETT | Pedestal | pushbutton | PARA JETT | fires main-chute jettison and recovery-release pyros; hinged cover, hinge above (sheet 3, photo S65-18695) | ctl.seq.para_jett | FAM IV 4-59 | B |
| L_EMERG_DROGUE | command-pilot panel | pushbutton | EMERG 10.6K DROGUE | backup used if drogue fails; deploys pilot chute | ctl.seq.emerg_drogue | FAM IV 4-59 | B |

There is no source-backed normal `CHUTE AUTO` cockpit mode in these S/C-4
landing controls. The 40K and 10.6K indicators are crew cues, not automatic
parachute commands.

## Abort controls — keep the two mechanisms separate

| id | type | label | behavior | channel | src | conf |
|---|---|---|---|---|---|---|
| L_EJECT_D_RING | d_ring | EJECTION D-RING | one on each seat; initiates Mode I seat ejection below the applicable altitude | seq.eject.* | FAM IV 4-52; SEAT | B |
| L_SEC_GUIDANCE | toggle_switch | SEC GUIDANCE | guarded RGS / IGS switch on the abort handle plate: selects secondary (IGS) guidance; primary (RGS) is reselected by momentarily placing it at RGS. Stand-in: publishes its channel only, since secondary guidance is not modelled | ctl.guid.sec_guidance | SEDR 300 III RGS-IGS Guidance Switch; IV CB3-8 BOOST CUTOFF 1; Fig. 3-5 sheet 4 | B |
| L_ABORT_CONTROL | abort_handle | ABORT CONTROL HANDLE | NORMAL / SHUTDOWN / ABORT; SHUTDOWN commands LV engine cutoff, ABORT separates at adapter/retro interface and fires retros for applicable abort modes | ctl.seq.abort_handle | FAM IV 4-52 | B |

The D-rings and Abort Control Handle are not the same control.

## Cabin lighting

SEDR 300 III p. 3-20 establishes three incandescent floodlights with rheostat
intensity control. Hatch-mounted panel lights have WHITE–OFF–RED selectors;
the center WHITE–OFF–RED selector is in the forward row of the overhead panel.
The current single `CabinLights` toggle remains a **proxy**, not historical.

| id | type | label | notes | channel | src | conf |
|---|---|---|---|---|---|---|
| L_CABIN_LIGHTS | toggle_switch | CTR LIGHT | centre floodlight WHT / OFF / RED, overhead forward row; the lamp-mounted rheostats and hatch floodlight selectors are not modelled | ctl.elec.cabin_lights | FAM III 3-20; SEDR sheet 4 | B |

## Communications

S/C 3/4 use the center-panel Voice Control Center: dual AUDIO groups with
MODE selectors (RCD/UHF/INT/HF/HF-DF), thumbwheel volume controls, central
KEYING selector (PTT/VOX/CONT INT-PTT), HF/UHF selects and squelch controls
(FAM IX pp. 9-55..9-61). The existing two-position runtime UHF control is a
proxy and must not count as VCC completeness.

| id | type | label | notes | channel | src | conf |
|---|---|---|---|---|---|---|
| L_UHF_SEL | proxy | UHF | binary runtime stand-in only; at its drawn NO.1 / OFF / NO.2 toggle (-15.4, 145.5) mm on the voice control plate, re-registered to sheet 3 (2026-09-27); the plate ink letters its heading and positions | ctl.comms.uhf.on | FAM IX 9-55..9-61 | C |
| C_BEACON_CONTROL | toggle_switch[] | BEACON CONTROL | RESC ON / OFF / W/O LT; C-ADPT CONT / CMD; C RNTY CONT / CMD. Flown S/C 4 legends (NASM fisheye SI2006-6407, panorama A19670209000); sheet 3 prints S-BAND / C-BAND, the S/C 3 fit. At their drawn positions on the re-registered bank; drawn and inert, start lever down as displayed [estimated] | ctl.comms.beacon.resc, ctl.comms.beacon.c_adpt, ctl.comms.beacon.c_rnty | Fig. 3-5 sheet 3; SI2006-6407; NASM panorama | C |
| C_TM_CONTROL | toggle_switch[] | TM CONTROL | CALIB NO 1 / NO 2; STBY TM R/T / OFF / D/T; T/M R/T & AC / CMD / R/T & D/T. Flown legends as above; drawn and inert, start lever down [estimated] | ctl.tm.calib, ctl.tm.stby, ctl.tm.mode | Fig. 3-5 sheet 3; SI2006-6407; NASM panorama | C |
| C_TAPE_ANT | toggle_switch[] | TAPE PLYBK, ANT SEL, HF ANT | TAPE PLYBK CONT / CMD / RESET; ANT SEL RNTY / ADPT; HF ANT EXT / OFF / RET in a fixed black channel guard (flown photos; sheet 3 draws no guard). Drawn and inert, start lever down [estimated] | ctl.tm.tape_plybk, ctl.comms.ant_sel, ctl.comms.hf_ant | Fig. 3-5 sheet 3; SI2006-6407; NASM panorama | C |

## Power and mode controls traced from Figure 3-5 (2026-09-24)

Traced on 2026-09-24 so the runtime rows that had no spec row can be
classified. Identity, label,
panel and positions come from SEDR 300 Vol. I Fig. 3-5 sheets 3 and 4
(S/C 4, pp. 3-23/3-24) and the cited text. The sheets carry **no amp
ratings and no bus assignments**; none are claimed here. The runtime rows
that stand in for them are `proxy`: each is a single generic breaker or
toggle on an estimated panel, not the drawn control.

| id | panel | type | label | positions / behavior | channel | src | conf |
|---|---|---|---|---|---|---|---|
| P_PLATFORM_MODE | Pedestal | rotary_switch | PLATFORM | drawn positions OFF, CAGE, SEF (left arc) and BEF, CAGE, FREE (right arc); RESET pushbutton (`PlatformReset`, inert) between the ACC and ATT lamps (`PlatformAcc`, `PlatformAtt`, lamp test only; their signals are source-pending) and the ORB RATE legend at the top detent. BEF is the retro (blunt-end-forward) attitude; ORB RATE anchors to the local vertical on selection and torques pitch down at 246.4 deg/hr (Gemini IV); retrofire selects FREE until the selector is next moved | ctl.platform.on, ctl.guid.retro_align (proxies) | FAM III Fig. 3-5 sheet 3 p. 3-23; IV 4-53 (BEF = retro attitude); X 10-44 (platform mode select switch) | B |
| P_CONTROL_POWER_OAMS | Pedestal | toggle_switch | CONTROL POWER OAMS | MANUVR & ATT / ATT / OFF | ctl.ctlpwr.oams: ATT powers the ACE on OAMS; MANUVR & ATT adds the translation jets (estimated). S/C 4 has no separate ACE POWER switch | FAM III Fig. 3-5 sheet 3 p. 3-23 | B |
| P_PROPELLANT | Pedestal | toggle_switch[] | PROPELLANT OAMS, RCS A, RCS B | each ON / OFF | - | FAM III Fig. 3-5 sheet 3 p. 3-23 | B |
| R_AC_POWER | right switch/CB panel | toggle_switch | AC POWER | IGS / OFF / ACME at its drawn position; the platform load needs IGS. What ACME alone powers is not modelled | ctl.elec.ac_power | FAM III Fig. 3-5 sheet 4 p. 3-24; 5-8 (DC-AC inverters) | C |
| R_ACME_INV | right switch/CB panel | switch_breaker | ACME INV | ACME inverter feed, a lever switch/breaker at its drawn position (the ACE load; trips on overload) | ctl.elec.cb.ace | FAM III Fig. 3-5 sheet 4 p. 3-24 | C |
| L_ATT_IND_PWR | left switch/CB panel | toggle_switch | ATT IND | WITH FDI / OFF / W/O FDI at its drawn position: either ON position powers the attitude indicators, W/O FDI centres the command flight director needles (interpretation of the legend). The matching right-panel switch (`AttIndPlt`, `ctl.att_ind.plt`) does the same for the pilot's needles | ctl.att_ind.cmd | FAM III Fig. 3-5 sheet 4 p. 3-24 | B |
| L_AUDIO_UHF_TR | left switch/CB panel | switch_breaker[] | AUDIO & UHF T/R 1, 2 | lever switch/breakers at their drawn positions; T/R 1 feeds UHF NO.1 and T/R 2 feeds NO.2 | ctl.elec.cb.uhf_1, ctl.elec.cb.uhf_2 | FAM III Fig. 3-5 sheet 4 p. 3-24; IX 9-8..9-11 | B |
| O_SUIT_FANS | overhead switch/CB panel | switch_breaker[] | SUIT FANS 1, 2 | feed the suit fans selected by the centre panel SUIT FAN switch; both live at their drawn heads | ctl.elec.cb.suit_fan, ctl.elec.cb.suit_fan_2 | FAM III Fig. 3-5 sheets 3-4; VI 6-30..6-31 | B |
| O_CABIN_FAN | overhead switch/CB panel | switch_breaker | CABIN FAN | row 1 head 7 lever switch/breaker (`CbCabinFan`, rot_deg 180, default closed) runs the cabin fan (`cabin_fan`, 1.5 A [estimated]; no SEDR current), which circulates cabin air through the cabin heat exchanger in orbit. On S/C 3 and 4 the breaker is its only switch (the CABIN FAN-O2 HI RATE switch is S/C 7). The O2 HI RATE equipment disconnect (K7-7) removes its power with the suit fans; it adds to the fan hum | ctl.elec.cb.cabin_fan | SEDR 300 VI 6-35 (ORBIT cabin loop), IV (K7-7), VI (S/C 7 CABIN FAN-O2 HI RATE switch); Fig. 3-5 sheet 4 p. 3-24 | B |
| O_DCDC_CONV | overhead switch/CB panel | switch_breaker + rotary_switch | DC-DC CONV | the row 0 DC-DC CONV breaker supplies converter input power and arms the DC-DC CONV switch; the selector (a black bar knob with side lugs, SEC / OFF / PRI, not a guarded device) powers the primary or the standby converter, OFF removes the regulated output. Breaker ON and PRI by default (GT-4 Flight Plan power configuration: DC-DC CONVERTER PRI). Publishes `elec.dcdc.powered` / `elec.dcdc.converter`; the instrumentation loads SEDR says the converters feed are not modelled, so nothing consumes the output yet | ctl.elec.cb.dcdc_conv, ctl.elec.dcdc_conv | SEDR 300 X 10-60..10-62; Fig. 3-5 sheet 4 p. 3-24 | B |
| C_OAMS_REG | CentreInstrumentPanel | toggle_switch | OAMS REG | PULSE / SQUIB, tagged OAM REG, inside a fixed black slotted channel guard. Starts at SQUIB, as the flown S/C 4 shows it (NASM panorama); the drawing shows PULSE. At its drawn position (58.2, 225.2), the direct sheet-3 conversion; the centre art's HEATERS row was re-registered to sheet 3 around it (2026-09-26). Function unsourced: drawn and inert, nothing consumes the channel | ctl.oams.reg_pulse_squib | Fig. 3-5 sheet 3; NASM panorama | B |
| C_SUIT_FAN | centre panel upper bank | toggle_switch | SUIT FAN | NO. 1 / OFF / NO. 1 & 2 (sheet 3 prints NO. 1 / OFF / NO. 2): NO. 1 runs fan 1, NO. 1 & 2 runs both; O2 HI RATE equipment disconnect removes power from both; at its drawn position (-118.8, 437.3) mm on the upper bank, re-registered to sheet 3 (2026-09-27); it anchors the bank's photo re-spacing in x (2026-09-28) and does not move | ctl.ecs.suit_fan | SEDR 300 III SUIT FAN SWITCH; IV 4-15; Fig. 3-5 sheet 3 | B |
| O_LIGHTS | overhead switch/CB panel | switch_breaker[] | LIGHTS CABIN, ATT IND; CTR LIGHT | CABIN and ATT IND breakers; CTR LIGHT WHT / OFF / RED. Both breakers are live at their drawn heads. LIGHTS ATT IND (row 2 head 1, `CbAttIndLights`) gates only the attitude-indicator lighting load (`att_ind_light`, 0.4 A [estimated]) split out of the instrument-lighting load `instr` (now 1.6 A, so the 2.0 A budget is unchanged with the breaker closed; owner decision 2026-09-26). SEDR does not describe the breaker. No per-instrument lighting is rendered, so only `elec.load.att_ind_light.powered` is published | ctl.elec.cb.cabin_lights, ctl.elec.cb.att_ind_lights | FAM III Fig. 3-5 sheet 4 p. 3-24 | B |
| O_OAMS_CNTL_PROP | overhead switch/CB panel | switch_breaker | OAMS CNTL PROP | row 3 head 4 lever switch/breaker (`CbOamsCntlProp`, default closed): arms the pedestal PROPELLANT OAMS switch. Open, the switch has no effect and OAMS propellant is off to the ACE and the translation jets. Inferred from the legend only: SEDR 300 Section VIII is not available (owner decision 2026-09-26). No load current; no rating | ctl.elec.cb.oams_cntl_prop | FAM III Fig. 3-5 sheet 4 p. 3-24 | C |

No SC-4 control matches the runtime `INSTR` or `SEQ` breakers. Sheet 4's
instrumentation breakers (BOOST INST, RETRO INST, LDG & REC INST, BIO MED
INST) feed telemetry, not the panel instruments the `instr` load stands
for, and the sequence feeds already have their own source-identified rows
(`L_SEQUENCE_FEEDS`). Both stay `untraced`.

## Circuit breakers

The current small breaker bank remains a software/electrical fixture. Section
IV does provide exact sequence breaker names/functions (electronic timer,
event timer, retro auto/manual, TR-5, sequence lights power/control, parachute
control, retro/landing sequence control, attitude-indicate control), but the
full SC-4 breaker schedule, ratings and metric placement are not yet
transcribed. No generic breaker row should be promoted solely from a guessed
rating.

## Open source gates

1. Metric center/side/overhead/pedestal panel planes and design-eye distance.
2. Exact SC-4 Figure 3-5 control ordering and label transcription across every panel.
3. Section VIII-equivalent primary source for ACE controller breakout, gains, deadbands, pulse/minimum-impulse behavior and platform/horizon laws.
4. Full SC-4 Voice Control Center runtime inventory.
5. ECS/cooling runtime controls and indications.
6. Dedicated mechanical prefabs for the Abort Control Handle and ejection D-rings.
