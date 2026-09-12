# Owner decision 2026-09-11 — remaining crew-station working datums

**Decision:** graduate the runtime stand-ins below from `[estimated]` to `[owner]`. Numbers are the values already in `CabinDatum` on main after #85. No new measurements.

## Design eye

- `eye_point_cmd` = `(-0.42, +0.20, 0)` m in the cabin frame.
- Cabin origin stays on the long axis at this eye station.

## Seat reference

- Seat structural reference point := `eye_point_cmd` until a seat drawing splits them.
- `seat_spacing` = `0.84` m.
- `seat_back_angle_deg` = `12` (cushion vs cabin Z; not the 12° outboard cant).
- `seat_pan` = `(0.48, 0.10, 0.50)` m; `seat_pan_centre` = `(0, -0.45, 0.10)` m relative to eye.
- `seat_back` = `(0.48, 0.75, 0.08)` m; `seat_back_centre` = `(0, -0.10, 0.36)` m relative to eye.
- Whole-seat cant stays `[drawing]`: 12° outboard / 8° forward about this same point.

## Hatch / window

- `hatch_size` = `(0.70, 1.20)` m; `hatch_centre_cmd` = `(-0.42, 0.72, -0.05)` m; `hatch_tilt_deg` = `20`.
- `window_size` = `(0.28, 0.22)` m; `window_offset_along` = `-0.30` m from hatch centre toward the nose.
- Window remains a rectangle stand-in for a trapezoid pane.

## Plate sizes

Centres/tilts for the seven forward plates remain the #85 matrices. Sizes now locked:

| Plate | size (m) |
|---|---|
| LeftInstrumentPanel / RightInstrumentPanel | 0.36 × 0.40 |
| LeftSwitchPanel / RightSwitchPanel | 0.18 × 0.34 |
| CentreInstrumentPanel | 0.36 × 0.46 |
| OverheadPanel | 0.56 × 0.28 |
| Pedestal | 0.30 × 0.34 |
| LeftConsole / RightConsole | 0.36 × 0.18 |
| LeftCircuitBreakerPanel / RightCircuitBreakerPanel | 0.48 × 0.30 |
| WaterManagementPanel | 0.25 × 0.25 |

## GEO_PANELS

`GEO_PANELS` may move to `ready_for_authoring`. FAM-PANEL supplies identity and topology. This decision plus #85 supplies the working install planes and sizes. Report 8635 still supersedes any of these numbers. Authoring is not overlay-validated and is not a historical-accuracy claim.

## Not decided

Pressure-vessel inner radii, vessel length, shoulder offset, reach radius. Those stay `[estimated]`.
