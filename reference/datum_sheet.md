# Datum sheet

Master dimensions for the Gemini spacecraft. All modelling and scene
placement derives from these values. Units: metres internally; inches shown
as given in the source. Station numbers (Sta.) are inches along the
spacecraft X axis as used in the McDonnell drawings.

Confidence: `[measured]` from a museum object, `[drawing]` from a
dimensioned drawing, `[derived]` computed from other rows, `[estimated]`
placeholder to be replaced.

## Overall

| Item | Value | Source | Confidence |
|---|---|---|---|
| Re-entry module length (nose to heat shield) | 3.35 m (132 in) | GSFC-NEWS | [drawing] |
| Heat shield diameter | 2.286 m (90 in) | FAM | [drawing] |
| Spacecraft overall length with adapter | 5.79 m (228 in) | GSFC-NEWS | [drawing] |
| Adapter max diameter | 3.05 m (120 in) | GSFC-NEWS | [drawing] |
| Cabin pressure vessel, max internal width | TBD | SEDR-DWG | [estimated] |

## Crew station

| Item | Value | Source | Confidence |
|---|---|---|---|
| Design eye point, command pilot, relative to seat reference | TBD | SEDR-DWG | [estimated] |
| Seat back angle | TBD | SEAT | [estimated] |
| Distance eye point to centre panel plane | TBD | SEDR-DWG | [estimated] |
| Centre panel tilt from vertical | TBD | FAM-PANEL | [estimated] |
| Left/right panel tilt and toe-in | TBD | FAM-PANEL | [estimated] |
| Hatch window, clear opening | TBD | SEDR-DWG | [estimated] |

Placeholder used in code until filled: `design_eye_height = 1.05 m` above
the cabin floor anchor (`scenes/player/*.gd`).

## Mass properties (Gemini IV)

| Item | Value | Source | Confidence |
|---|---|---|---|
| Launch mass | 3,574 kg | GSFC-NEWS | [drawing] |
| Re-entry module at entry | TBD | MR | [estimated] |
| CG offset for re-entry lift | TBD | MR | [estimated] |

## Orbit (Gemini IV, insertion)

| Item | Value | Source | Confidence |
|---|---|---|---|
| Perigee / apogee | 162 × 282 km | MR | [drawing] |
| Inclination | 32.53° | MR | [drawing] |
| Liftoff | 1965-06-03 15:15:59 UTC | MR | [drawing] |

## Cabin blockout v0 (all `[estimated]`)

The values in `src/cabin/cabin_datum.gd` are placeholders chosen to be
consistent with the overall dimensions above and with cabin photographs.
They exist so the reach test and the interaction work can proceed; each row
must be replaced from SEDR-DWG / FAM-PANEL and its tag updated.

| Item | v0 value | Basis |
|---|---|---|
| Pressure vessel inner radius, aft / forward | 1.00 m / 0.65 m | Heat-shield OML 1.143 m less structure and insulation; forward bulkhead diameter from cutaway proportions |
| Vessel length modelled | 1.70 m (aft_z +0.70 to forward_z −1.00 from the eye station) | Cabin section proportion of the 3.35 m re-entry module |
| Seat spacing | 0.84 m | Shoulder-to-shoulder seating in photographs |
| Design eye point (cmd pilot) | (−0.42, +0.20, 0) in the cabin frame | Seat spacing; head above the spacecraft axis |
| Reach radius from shoulder | 0.85 m | 5th–95th percentile 1960s male reach with lean, suited |
| Hatch | 0.70 × 1.20 m, tilted 20° | Photographs of the open hatch relative to the seated crew |
| Window | 0.28 × 0.22 m | Photographs; the real window was a trapezoid |
| Panel planes | see `panels` in the datum | Panel diagram proportions in FAM-PANEL; distance set so all command-pilot panels satisfy the reach test |
