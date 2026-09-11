# 2026-09-11 crew-station source pass

Inspected SEDR 300 Volume I §II–§III, NASA-CR-1106 (Gemini Technical
Summary) cabin/re-entry-module text, and NASA TN D-4031 (escape system).
Report 8635 remains unacquired as readable full text.

Machine-readable companion:
`reference/incoming/sc4/crew_station_source_pass.json`.

## What this pass does not do

It does **not** graduate the M1C design-eye, seat-back (spacecraft
installation), eye-to-panel, panel tilt/toe-in, or hatch-window
clear-opening rows. Those stay `[estimated]` / `TBD` on
`reference/datum_sheet.md`. `CabinDatum` is unchanged.

## Report 8635

Still bibliographic only. Exact-title / report-number search on 2026-09-11
did not surface a public scan. No metric row may be promoted from the
citation chain.

## SEDR 300 Volume I — printed values used

Locator: `reference/FAM/SEDR300-VOL1.pdf` /
`https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf`
SHA-256 `4206e4684fd24d35ade8242e9dceebc6466c6648cd7dc9b040f2101313c16907`.

| Printed item | Value | Locator | Use |
|---|---|---|---|
| Whole-seat cant | 12° outboard, 8° forward | §III Crew Seating, p. 3-3 | Already `[drawing]` on the datum sheet and in `CabinDatum` |
| Cabin pressure, orbital | 5.1 psia nominal | §III General, p. 3-3 | ECS, not geometry |
| Launch cabin differential | 5.5 psi | §III General, p. 3-3 | ECS |
| Hatch hinge | outboard side; manual handle + mechanical latch | §II Hatches, p. 2-17 | Qualitative installation |
| Window stack | inner + outer assemblies; outer = one flat pane; inner = two flat panes; Vycor 96% silica; right window optically ground | §II Windows, p. 2-18 | Construction, not clear opening |
| Heat shield | 90 in diameter, 144 in spherical radius | §II Heat Shield, p. 2-18 | Already on the envelope sheet |
| Fig. 3-5 sheets 3–4, S/C 4 | instrument / switch / breaker layout | printed pp. 3-23 / 3-24 | Configuration only; perspective art is not a millimetre source |

No printed design-eye coordinate, seat-back installation angle, panel-plane
distance, panel tilt, panel toe-in, or hatch/window clear opening appears
in §II or §III prose.

## NASA-CR-1106 — printed values used

Locator: NTRS `19680016105`, NASA-CR-1106, Malik & Souris, June 1968.

| Printed item | Value | Use |
|---|---|---|
| R&R section length including nose fairing | 47.31 in | Envelope cross-check; 0.31 in off the 52-00103 derived 47.00 in |
| RCS section length | 18.00 in | Different cut than the 52-00103 35.00 in abort/retro length — do not overwrite |
| Cabin section length at outer edge of heat shield | 70.53 in | Corroborates 52-00103 Z173.97→Z103.44. OML, not inner crew-station length |
| Accessible crew volume with crew aboard | ~55 cu ft | Cabin volume, not a panel datum |
| Pressure vessel ultimate burst / collapse | 12 psi / 3 psi | Structural criteria |
| Window | three panes, air space between each | Matches SEDR stack |
| Command-pilot inner pane | tempered aluminosilicate | Material, not size |
| Copilot inner pane | 96% silica, optical transmission >99%; thickness increased 0.22 → 0.38 in | Pane thickness **is not** `window_size` |

## NASA TN D-4031 — values that must not be copied into the cabin

Locator: `reference/SEAT/NASA-TN-D-4031.pdf`, Fig. 32 p. 69 plus the
body-slump paragraph.

> A Gemini seat with contours was mounted on a tower inclined 20° from
> vertical. The seat was mounted tilted back 34 (fig. 32) and mounted on
> the tower with a movable carriage.

Those 20° / 34° figures are **test-fixture** geometry. They are not the
spacecraft seat-back installation angle and they are not the SEDR 12°/8°
whole-seat cant. `CabinDatum.seat_back_angle_deg` (currently 12°) stays
`[estimated]` and must not be silently retargeted to 34°.

The report does confirm the seat rides a torque-box rail on six slotted
titanium blocks and is built around the rocket-catapult. That is
structural identity, not a millimetre installation.

## Gate after this pass

| Gate | Eligible? |
|---|---|
| Seat orientation (12°/8° cant) | yes (already applied) |
| Seat structural reference point | no |
| Command-pilot design eye | no |
| Primary panel planes | no |
| Hatch/window envelope | no |
| Quantitative seat-view overlay | no |

Next acquisition targets are unchanged: readable Report 8635 (Revised
April 1964 preferred) or a dimensioned crew-station / seat-installation
drawing (Purdue 52-87155 remains the best public catalog lead).
