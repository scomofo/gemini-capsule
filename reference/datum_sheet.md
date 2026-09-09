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
