# M1C next steps: what is decided, what is owed

A short view of [SC4_SOURCE_CHECKLIST.md](SC4_SOURCE_CHECKLIST.md) section 1,
so the remaining M1C work reads as decisions and inputs rather than a table
of rows. It adds no new evidence and changes no datum tag. Primary
installation documents are not obtainable (owner decision 2026-09-24), so
the register `reference/incoming/sc4/cabin/REQUIRED_DIMENSIONS_REGISTER_v2.md`
is the working basis and M1C/M3C stay open (checklist, "Gates").

## Already applied

D7 window extent (TN D-3669, `[drawing]`) and shape; D5 centre tower and the
measured front-view panel extents; D5 panel positions gated inside the outer
mould line via the Fig. 2-4 stations grid (positions themselves remain
`[estimated]`).

## Seat re-pitch: merged; the drawing is not obtainable

The owner decided to re-pitch (2026-09-29). It is merged
([PR 204](https://github.com/scomofo/gemini-capsule/pull/204)): backrest 34 deg from the thrust
axis via a 52 deg recline about the design eye, cants unchanged; it lowers the worst reach
distances to about 0.70 m. The owner has stated (2026-09-29) that acquiring Purdue 52-87155 is not feasible, so the
seat stays on this basis: #200's source pass records the TN D-4031 34 deg angle as a test-rig
value, so the angle stays `[owner]` and is not promoted to `[drawing]`, and M1C stays open.
Torso length now follows the D1 eye-to-pan vector (pan centre 0.77 m below the eye, back
lengthened to meet it), which cleared the seat parts out of the sightlines to the pedestal and
side-console controls. A render and penetration check then showed the longer torso swinging the
lower seat inboard into the centre console (the 12 deg cant), so the pan and back are 0.42 m wide
(0.48 m before). About 2.6 cm of overlap remains against box solids; it is an estimate. It would
be revisited only if a seat installation drawing ever surfaces.

## Earlier framing: the seat decision

**Seat re-pitch (rows D2, D3, and the D1 eye-to-pan vector).**

- Finding: the backrest sits 34 deg from the thrust/vehicle axis (TN D-4031 p. 18,
  Fig. 32); the model's seat does not represent this. The model's pan is about
  0.10 m aft of the eye, where a 34 deg reclined torso puts it several decimetres forward.
- It is not `seat_back_angle_deg` (backrest vs spine). Representing it means
  re-pitching the whole seat while keeping the 12 deg outboard / 8 deg forward cants
  (SEDR 300 Vol. I, sec. III p. 3-3).
- Open: whether to do it now on the register's evidence, or wait for the seat
  installation anchor (Purdue 52-87155), which the checklist says is ideal.
- The choice affects reach (R1/R2) and the seat-view overlay, so make it before
  the headset sitting if the sitting is meant to judge the final seat pose;
  otherwise state in the record that the seat is the pre-re-pitch model.

## Rows that need only a graduation source, no decision

| Row | Held value | Bound / status |
|---|---|---|
| D1 design eye | (-0.42, +0.20, 0) `[owner]` | eye-to-pan vector +/-0.10 m at least |
| D4 seat spacing | 0.84 m `[owner]` | no source confirms or refutes |
| D5 panel angles | unattested | carry +/-10 deg |
| D6 hatch clear opening | 0.70 x 1.20 m `[owner]` | 28 x 33 in web figure withdrawn, no source traced |
| D8 reach | 0.95 m `[owner]` | derived 2026-09-29: fixed-shoulder radius 0.68-0.89 m (5th-95th), so 0.95 m implies 0.06-0.27 m of shoulder travel ([derivation](D8_REACH_DERIVATION.md)) |

D8 is now derived. The value is unchanged, but it is no longer read as a fixed-shoulder
reach: it presumes the crewman leans toward the panels. Pressure-suit and harness effects
are not in the evidence (RP-1024 cites Alexander et al. 1976 and AMRL-TR-69-6, neither held),
and both would lower the bound.

## Lead from the seat-view comparison

`docs/SEAT_VIEW_OVERLAY.md` raised one lead (the right-hatch window's
installation position) and one orientation question (S65-29642 handedness).
No datum rows changed; both are worth resolving before the register is
next revised.

## Suggested order

1. (Dropped 2026-09-29: Purdue 52-87155 is not obtainable.) The 34 deg recline, torso length and seat width remain owner estimates.
2. Optionally obtain Alexander et al. (1976) to put a suit/harness effect on D8.
3. Run the headset sitting ([HEADSET_SITTING_SHEET.md](HEADSET_SITTING_SHEET.md)). Record the seat as the owner-decided 34 deg re-pitch, not a drawing-backed installation.
4. Re-run `tools/seat_view_overlay.py` and the traceability test
   (`tests/unit/test_cabin_datum_traceability.gd`) after any datum change.
