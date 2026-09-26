# SC-4 cockpit control placement pass

This pass corrects the **panel membership, grouping and relative order** of
the existing runtime inventory against SEDR 300 Fig. 3-5, sheets 3 and 4,
and the NASM Gemini IV interior reference. It preserves all 88 control IDs,
types, labels, channels, parameters, spec IDs, source fields, applicability,
roles and status/confidence values. Only `panel`, `x_mm`, `y_mm` and
`rot_deg` are eligible to change; 76 rows have new placement values.

Every row remains `placeholder` / confidence `D`. The new millimetre
coordinates are provisional positions inside the accompanying cabin
silhouettes. They are **not dimensions transcribed from the figure**, a
survey of the museum article, or a replacement for installation drawings.
Existing `source` fields continue to identify behavioural evidence; this
document supplies the additional visual-placement locators.

## References and interpretation

- `reference/incoming/sc4/cabin/panels/SEDR300_VOL1_FIG3-5_SHEET3_SC4_P3-23.png`:
  Fig. 3-5, sheet 3 of 5, **S/C 4**, printed p. 3-23. Supplies the joined
  command-astronaut, centre, second-astronaut and pedestal topology.
- `reference/incoming/sc4/cabin/panels/SEDR300_VOL1_FIG3-5_SHEET4_SC4_P3-24.png`:
  Fig. 3-5, sheet 4 of 5, **S/C 4**, printed p. 3-24. Supplies the left,
  right and overhead switch/circuit-breaker-bank topology.
- `reference/NASM/NASM-A19670209000-PANO.jpg`: the ingested 3400-square
  image is **one cube face**, not the complete panorama. It corroborates
  the tall centre equipment bank and its adjacency to the pilot's forward
  instruments. Its uniformly blue region is not evidence for glass tint.
- `reference/NASM/NASM2022-02298.jpg` supplies a wider view of the joined
  panel assembly; `NASM2022-02293.jpg` supplies the seat/centre-console and
  hatch-sill relationship. Museum appearance does not supersede SC-4
  system semantics.

Both figure PNGs are 4742 x 3300 pixels. The approximate regions below are
locators in those original images, with origin at the top left; no
pixel-to-metre scale is asserted.

| Figure region | Approximate image region, x/y pixels | Topology used |
|---|---|---|
| Sheet 3 command-astronaut panel | x 470-1680, y 900-2250 | FDAI central; attitude-rate display outboard; elapsed-time and altitude displays farther outboard/lower; timer inboard; acceleration display in upper inboard horn; IVI below the FDAI |
| Sheet 3 centre panel | x 1650-2620, y 470-1970 | Sequence strip down the left edge; propellant display toward the upper right; audio/communications controls in the lower main face |
| Sheet 3 second-astronaut panel | x 2600-3830, y 1180-2190 | Section/stack group inboard and high; round DC ammeter and voltmeter beneath it, with selector controls below |
| Sheet 3 pedestal | x 1710-2550, y 1960-2610 | Platform/computer group on the left; propellant/control-power group on the right; attitude-control selector lower left; landing controls across the bottom |
| Sheet 4 left switch/CB bank | x 820-2000, y 1620-2440 | Sequence-light controls above the lower arm/retro/landing/squib strip |
| Sheet 4 right switch/CB bank | x 2770-3880, y 1670-2520 | Main batteries across the left of the lowest band; squib batteries to their right; bus-tie controls just above |

## Placement changes

| Runtime IDs or group | New region | Reason and limits |
|---|---|---|
| `MainBusAmps`, `MainBusVolts`, `MeterSel` | `RightInstrumentPanel`, lower inboard area | Sheet 3 places the electrical meters on the second astronaut's panel, not on the centre tower. The existing single selector remains a proxy for the source arrangement. |
| `Sect1Pwr`, `Sect1Cntl`, `Sect2Pwr`, `Sect2Cntl`, `Stack1A`-`Stack2C` | `RightInstrumentPanel`, upper inboard area | Stack groups sit above their section power/control groups. Existing switch types and behaviour are preserved; the schematic's plate/indicator shapes are not newly implemented. |
| `FDAI`, `PitchRate`, `GetClock`, `AltitudeFt`, `GLoad`, `Alt40K`, `Alt106K`, `EmergDrogue`, `FdaiOffFlag` | `LeftInstrumentPanel` | Restores the flight-instrument hierarchy and upper inboard acceleration position. `PitchRate` remains a round proxy for the source rate display; digital clock geometry and the existing OFF flag are retained. |
| `EventTimer`, `TimerDir`, `TimerStart`, `TimerStop`, `TimerReset`, `TimerSetMin`, `TimerSetSec` | `LeftInstrumentPanel`, inboard timer group | Moves the timer family together to the inboard side of the FDAI. Its separate buttons/rotaries remain the simulator's existing functional decomposition, not a facsimile of the physical timer. |
| `RetroDeltaV` | `LeftInstrumentPanel`, below the FDAI | Moves the existing IVI-related numeric proxy into the lower flight-instrument area. It remains a limited retro-delta-V readout, not a complete incremental-velocity indicator. |
| `IndRetroAtt` through `JettRetro` | `CentreInstrumentPanel`, x = -150 mm | Preserves the left-edge sequence strip and its existing order, with a larger gap between `SepOamsLine` and `SepElec` visible in the figure. The changed wing outlines must leave this strip exposed. |
| `OamsQty` | `CentreInstrumentPanel`, upper right | Groups the existing propellant-quantity display with the figure's propellant-instrument region. The round prefab does not reproduce the rectangular instrument package. |
| `UhfSel` | `CentreInstrumentPanel`, lower audio region | Places the existing UHF proxy beside the source communications region. Its binary function does not become the full Voice Control Center. |
| `PlatformOn`, `ComputerOn`, `CompMode`, `StartComp`, `RcsRingA`, `RcsRingB`, `AttControl` | `Pedestal` | Follows the platform/computer, propellant and attitude-control groups in sheet 3. Preserves the historical `AttControl` pedestal membership. |
| `AcePower`, `AceSource`, `RetroAttAlign` | `Pedestal`, beside the related control groups | Provisional accommodation of existing helpers. The figure does not establish a one-to-one identification for these simulator rows, and their original source/confidence/role metadata is unchanged. |
| `HiAltDrogue`, `Para`, `LandingAtt`, `ParaJett` | `Pedestal`, bottom row | Preserves the source left-to-right landing-control order and moves the group below attitude controls. |
| `BoostInsertArm`, `RetroPowerArm`, `RetroJettArm`, `LandingArm`, `RetroSquib1`-`RetroSquib4` | `LeftSwitchPanel`, now the lower left-bank strip (superseded 2026-09-26: on `LeftCircuitBreakerPanel`, the drawn arming row 37.6 mm below the CB rows; the switch plate merged into the CB plate) | Moves the existing sequence arm/squib group with its physical bank. Two provisional rows provide room for the existing prefabs; their spacing is not a source measurement. |
| `SeqLightsTest`, `SeqLightsBright` | `LeftCircuitBreakerPanel`, above the lower strip | Keeps sequence lighting above the bank's arm/squib controls. |
| `CabinLights` | `LeftCircuitBreakerPanel` | Keeps this proxy with the left-bank lighting controls. It does not reproduce the source rheostats/colour selectors or establish an exact switch position. |
| `MainBatt1`-`MainBatt4`, `SquibBatt1`-`SquibBatt3`, `BusTie1`, `BusTie2` | `RightSwitchPanel`, now the lower right-bank strip (superseded 2026-09-26: on `RightCircuitBreakerPanel`, the drawn battery row 41.3 mm below the CB rows; the switch plate merged into the CB plate) | Main batteries run left to right, followed by the squib group; bus ties occupy a row just above. `MainBatt1` retains its required right switch/CB membership, now on the one drawn plate. |

The nine untraced breaker rows retain their existing relative arrangement.
`BankMode`, `BlackoutLamp` and the generic `AbortHandle` proxy retain their
existing console positions (`BankMode` and `BlackoutLamp` were retired on
2026-09-25). The figure does not justify turning these
helpers into newly sourced geometry.

The `OverheadPanel`, `RightCircuitBreakerPanel` and `WaterManagementPanel`
still lack the real inventory shown in sheet 4. The centre tower's upper
environmental-system bank and much of the right-hand instrument panel are
also unimplemented. This pass does not fill those gaps with unrelated
functional controls or advance inventory completeness.

## Verification contract

- Compare the CSV with its parent revision: IDs and all non-placement
  fields must be identical, including ordering and the 88-row total.
- Every control centre must lie within its actual panel contour, including
  the sloped wing tops and tapered pedestal. Rectangular bounding-box
  membership alone does not establish this.
- Existing cockpit tests must still verify row-to-node-to-bus binding,
  control modes, initial states and explicit source memberships.
- Review the sequence strip from the seated camera: other panel meshes
  must not hide its controls. Check close views of the battery banks and
  timer group for label overlap and interaction separation.
- Physical reach and headset legibility remain open; a placement passing
  automated bounds checks is not a source measurement or a VR acceptance.
