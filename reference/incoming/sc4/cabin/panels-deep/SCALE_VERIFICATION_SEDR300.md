# SEDR 300 Fig 3-5 drawing-scale verification (M3C)

Date: 2026-09-23. Analyst session verification, not a repo edit.

## Projection verdict (direct inspection of pdf pp. 65-66, S/C 4)

Sheets 3 (p. 3-23) and 4 (p. 3-24) are FLAT ORTHOGRAPHIC FRONT VIEWS, one per
panel, composed on the page. They are NOT oblique/perspective. (Sheet 5, S/C 7,
is the oblique exploded one — the earlier "oblique line art" verdict conflated
them.) Consequence: per-panel SHAPE and EXTENT are measurable from the sheets;
inter-panel POSITIONS and ANGLES are not (the page composition is for legibility,
not installed geometry).

## Scale anchor: toggle hex nuts (144 samples, sheet 4 @400dpi)

- Median nut across-flats: 68 px @ 400 dpi = 4.318 mm of drawing.
- Spec: 9/16 in AF commercial = 14.29 mm (Safran catalog, panel-cutout page);
  MIL variant 0.593-0.607 in = 15.06-15.42 mm (OCR-garbled, use with care).
- Implied drawing scale: 4.318/14.29 = 0.302 (commercial) down to 0.280 (MIL).
  Adopted: 0.29 +/- 0.02 (drawing:real).
- Residual risk: toggle LEVERS are drawn ~2.3x oversize (drawn lever/nut = 0.98
  vs spec bat/nut = 0.427), i.e. small features are exaggerated for legibility.
  The nut scale therefore needs the cross-check below; do not treat as proven.

## Cross-check: center panel width, two independent methods

- Drawing (this note): panel borders at full-page x 2255 -> 3640 = 1385 px
  => 87.95 mm drawing / 0.29 = 0.303 m. Stated: 0.30 +/- 0.02 m.
- Photo (sibling agent, S65-18695, MS35058 bat-anchored 0.2032 mm/px):
  0.29 +/- 0.03 m.
- AGREEMENT at ~0.295 +/- 0.025 m. Sim uses 0.36 m (approx 20% over).
- NASM Static #5 artifact (49.8 cm wide) does NOT correspond to the full
  sheet-3 center panel (0.30 m drawn); correspondence unresolved — do NOT use
  as a scale anchor until resolved. Possibly includes structure/flanges or is a
  subassembly.

## Overhead panel (rough, needs proper edge detection)

- Approx width 1467 px @400dpi => ~0.32 +/- 0.03 m at adopted scale.
  Sim uses 0.36 x 0.34 m. Same direction as center panel (sim oversized).

## What this unlocks / does not unlock

- UNLOCKS: per-panel extents for all 8 regions from sheets 3-4 at +/-2-3 cm,
  via the nut anchor + photo cross-checks. Method is proven; the remaining
  regions are unmeasured (mechanical follow-up, no new sources needed).
- DOES NOT UNLOCK: panel positions (composition is illustrative), panel
  tilt/toe/roll (front views carry no angle information; no source found
  anywhere for any panel angle).

Method files: ephemeral (/tmp/sheet3_400-065.png, /tmp/sheet400-066.png,
/tmp/centertop*.png, /tmp/toggle*.png). Source PDF:
SEDR300_FamiliarizationManual_Vol1_1965-09-30_ibiblio_GeminiManualVol1.pdf
SHA-256 4206e4684fd24d35ade8242e9dceebc6466c6648cd7dc9b040f2101313c16907.
