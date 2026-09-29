# D8 crew reach: derivation from NASA RP-1024

Closes the "citation pending" on `CabinDatum.reach` (register row D8,
`SC4_SOURCE_CHECKLIST.md` row 11) with a sourced bound. It does **not** change
the value: `reach` stays 0.95 m `[owner]`. The derivation shows what that number
means, and it means more than the code comment assumed.

Evidence: [`reference/incoming/sc4/cabin/reach/NASA-RP-1024-VOL1_arm-reach_evidence.txt`](../reference/incoming/sc4/cabin/reach/NASA-RP-1024-VOL1_arm-reach_evidence.txt)
(RP-1024 Vol. I, Ch. V; Kennedy 1964 men's grasping reach). Arithmetic:
`python3 tools/derive_reach_d8.py`, pinned by `tests/python/test_derive_reach_d8.py`.

## Result

Maximum grasp radius from the shoulder pivot with the shoulders held against the
seat back (one g, light clothing), directly forward:

| Percentile | Pivot radius | Rotating a knob (-6.4 cm) | Full lever grasp (-12.7 cm) |
|---|---|---|---|
| 5th | 0.68 - 0.73 m | 0.62 - 0.67 m | 0.55 - 0.60 m |
| 50th | 0.76 - 0.81 m | 0.69 - 0.74 m | 0.63 - 0.68 m |
| 95th | 0.84 - 0.89 m | 0.77 - 0.82 m | 0.71 - 0.76 m |

The model's 0.95 m sits **0.06 - 0.11 m beyond a 95th-percentile fixed-shoulder
extension**, and 0.14 - 0.19 m beyond the median. It is therefore not a
fixed-shoulder reach at any percentile. It stands for the median crewman leaning
roughly 0.15 - 0.20 m toward the panels. Whether the Gemini restraints allowed
that is not answered by RP-1024.

The two panels the 2026-09-12 note quotes (Centre 0.895 m, Left 0.863 m; those
figures predate later panel moves and were not re-measured here) fall between the
95th-percentile fixed-shoulder bound and the model radius. Controls on them are
reachable only with shoulder travel for every crewman below about the 95th
percentile, and never as a lever grasp without it.

## Derivation

1. **Table values.** Kennedy's men's forward (0 deg) reach to the planes at
   50.8 and 63.5 cm above the seat reference point, which bracket seated shoulder
   height, measured from the seat reference vertical, backrest at 103 deg:
   5th 64.8 (lower of the two planes), 50th 72.4, 95th 80.5 cm (higher of the two
   for the 95th).
2. **Move the reference to the back of the shoulder.** RP-1024 gives +1.02 cm per
   degree of backrest change for direct-forward reach, and states the 13 deg change
   to vertical as +13.2 cm for a fixed shoulder. That gives 78.1, 85.7 and 93.8 cm
   from a vertical plane behind the shoulders.
3. **Move to the shoulder pivot.** Subtract the depth of the joint ahead of that
   plane. RP-1024 does not give it; **0.05 - 0.10 m is assumed** (`[estimated]`,
   not sourced). It is the largest single uncertainty and sets the width of each
   range above.
4. **Task reductions** are RP-1024's own: 6.4 cm for turning a knob between thumb
   and forefinger, 12.7 cm for a full-hand grasp.

Cross-check: RP-1024's wall-to-thumb-tip reach for the 1985 male projection is
74.3 / 80.7 / 87.4 cm (5th / mean / 95th). The Kennedy-derived plane values above
run 3.8 / 5.0 / 6.4 cm higher, because Kennedy's task was a pushed grasp. If the
thumb-tip figures are the better proxy for a light touch, every range above drops
by about 5 cm, which widens the gap to 0.95 m.

## Not covered (each makes reach smaller or unknown)

- **Pressure suit, lap belt and harness.** No G4C effect is in the extracted
  evidence. RP-1024 cites Alexander et al. (1976) and AMRL-TR-69-6; neither is
  held. Any suit effect lowers the table above. Search on 2026-09-29 identified the
  first as report AMRL-TR-76-118 (May 1976: 32 USAF pilots in operational flight gear
  and restraints, arm and leg reach). It is probably DTIC ADA036682, unconfirmed:
  `apps.dtic.mil` returned 403 to this environment and no other public copy was
  found. It measures operational flight gear, not a Gemini G4C suit, so it would give
  an indicative reduction only.
  **Owner-accepted value (2026-09-29):** a locked shoulder harness reduces forward
  reach by about 0.13 m at the 50th percentile, from AMRL-TR-76-118 as the owner reports
  it. The report has not been read here, so the value is `[owner]`, not `[drawing]`, and
  its table, page and reach definition are unchecked. Applied to the median columns of
  the table above it gives a pivot radius of 0.63 - 0.68 m, 0.56 - 0.61 m for a knob and
  0.50 - 0.55 m for a full lever grasp, with the harness locked. Against the re-pitched
  worst panel distances (Centre about 0.70 m, Left about 0.66 m, measured before the
  torso-length and seat-width changes) that leaves the Centre panel beyond the median
  crewman's locked-harness radius by 0.02 - 0.07 m and the Left panel within it to 0.03 m
  beyond. `reach` is unchanged at 0.95 m; the owner has not asked for it to move. AMRL-TR-69-6 (pressure-suited personnel) was not
  located by search.
- **Recline.** The data are for a 13 deg backrest; TN D-4031 puts the Gemini
  backrest 34 deg from the thrust axis. Extending Table 20 linearly to 21 deg more
  recline would cost about 0.2 m of forward reach, but that is outside the table's
  stated range and the reach direction relative to the torso differs, so it is a
  warning, not a number. It interacts with the open seat re-pitch decision
  (`M1C_NEXT_STEPS.md`).
- **Zero g.** RP-1024 reports about 0.4 m of extra reach in a neutral posture
  (Skylab). It is a foot-restrained, unsuited standing posture and is not applied.
- **Transcription.** The Table 6 and 7 values the derivation uses were checked against the page scans (leaves 405 and 407) and match. The prose corrections (Table 20 factor, +13.2 cm, task reductions) were read from OCR text only.

## What changes

- Register row D8 and checklist row 11: the `[estimated]` +/-0.10 m simulacrum is
  replaced by this derived bound, with the gap to 0.95 m recorded.
- `datum_sheet.md`: the reach row points here. Its `[owner]` tag is unchanged.
- No code or test changes. Lowering `reach` to a fixed-shoulder value would fail the
  reach test on panels the owner has already accepted. That would be a panel-placement
  finding, and belongs with the seat re-pitch and D1/D3 work, not a radius tweak.

## Decision for the owner

Keep 0.95 m with this note, or open a panel-placement review against the
fixed-shoulder bound (about 0.75 - 0.85 m). Recommendation: keep it until the seat
re-pitch is decided, because both change the shoulder position that the radius is
measured from.

## With the seat re-pitched (PR 204, merged)

The seat re-pitch is merged ([PR 204](https://github.com/scomofo/gemini-capsule/pull/204)); the
results above describe the seat before it, and Purdue 52-87155 is not obtainable, so the 34 deg
angle stays an owner value. With it: the backrest lies 34 deg from the thrust axis, the shoulder
pivot moves 0.23 m forward and 0.09 m down, and the worst panel distances fall from 0.899 m
(Centre) and 0.861 m (Left) to 0.700 m and 0.662 m, inside the fixed-shoulder envelope above
(0.68 - 0.89 m). The "0.95 m implies 0.15 - 0.20 m of lean" reading would then no longer hold,
and a `reach` near 0.85 - 0.90 m would cover the panels with the median crewman's shoulder held.
`reach` stays 0.95 m by the owner's decision. Open either way: the suit and harness effect, and
the pan/torso length.
