# Gemini IV Crew-Station Required-Dimensions Register — v2 (corrected 2026-09-24)

**Date:** 2026-09-24 UTC
**Status:** working document — supersedes v1. Committed at `reference/incoming/sc4/cabin/REQUIRED_DIMENSIONS_REGISTER_v2.md` on `scout/cabin-research`. **v2 follow-up correction (2026-09-24 UTC):** honesty pass over the 2026-09-24 (MDT) push — the Figure 32 datum reading is re-stated at medium-high confidence rather than as closed; the D1/D3 eye-to-pan vector is re-evaluated as an assumption-laden working estimate with widened uncertainty, and the provisional pan cut-target is withdrawn. **v2 as first written (2026-09-23) contained three errors, corrected below:** the 34° datum was misdescribed as "from vertical"; the eye-point/seat-pan derivation used a wrong projection (since withdrawn and rebuilt); the window axes were not given hatch-relative orientation.
**Standard:** Scott's direction — "not a pass to be lazy on estimates; we should be able to individually find all of this data or very close to it." Four deep hunts ran 2026-09-23/24 with a find-it-or-document-exhaustion bar. v1's lazy blocks are replaced below with sourced values, computed derivations, or documented exhaustion.

## v1 → v2 changelog (the material corrections)

1. **Seat back angle: 12° → 34°, with the datum corrected.** The sim's 12° was never recline — it is the *outboard installation cant* (SEDR 300). TN D-4031 §"Body Slump Tests" (p.18): "A Gemini seat with contours was mounted on a tower inclined 20° from vertical. The seat was mounted tilted back 34° (fig. 32)." **Figure 32 (p.69, dwg NASA-S-66-12850) reads the 34° against a reference line drawn parallel to the thrust arrow — i.e. 34° back from the tower/thrust direction, NOT from laboratory vertical** (direct inspection of the figure, 2026-09-24). In flight terms: seat back 34° back from the vehicle acceleration/longitudinal axis. **Confidence, honestly:** the *value* 34° is high (stated in the report text); the *datum-vs-thrust-arrow* reading is medium-high — it rests on one inspection of a small arc in a scanned figure, and a low-contrast scan can mislead; the *flight-installation* reading is medium-high (the body-slump test's purpose requires flight-representative G orientation, but it is still a test setup, not an installation drawing). **Not closed; does not graduate off `[owner]` to L0 until 52-87155 confirms.** **Correction to v2-as-first-written:** it said "34° from vertical" — struck. (The 2026-09-24 MDT push overstated this as "CLOSED as L0" — corrected here.) **Do not "fix" the model by setting `seat_back_angle_deg=34`** — that field is backrest-vs-seat-spine in the seat-local frame; the 34° is backrest-vs-thrust-axis. Different angles; see D2.
2. **Window pane: SOLVED, with hatch-relative orientation.** Sim's 0.28×0.22 m rectangle was wrong in size *and* shape. Two independent NASA reports (TN D-3669 1966; NASA Ames Oct 1968): inner panes 14×8 in (0.356×0.203 m), outer ~15¾×8½ in, rounded-trapezoid/"approximately elliptical", top tilted ~35° toward the astronaut. **Axis orientation in the hatch: the 14 in / 0.356 m major axis runs laterally (left-right) across the hatch; the 8 in / 0.203 m minor axis runs along the hatch (head-to-foot direction in the hatch plane).** (TN D-3669 Fig. 1, "Standard Gemini window mounted in hatch", is visibly wider than tall; Ames describes "horizontal major axis … vertical minor axis" with the hatch in its installed attitude.) Primary-sourced; graduates off `[owner]`.
3. **Seat pan / eye-to-pan geometry: v2's derivation WITHDRAWN; the replacement re-evaluated in v2.1.** v2-as-first-written projected sitting eye height with `cos(12°)` (inheriting the sim's mistaken 12°-as-recline) and used an unsourced "structural allowance" for the pan datum — both struck; the "13σ" and "pan must drop 0.35 m" claims are withdrawn. **Re-evaluation:** the rebuilt vector (torso reclined 34° from the thrust axis; sitting eye height 80.95 cm along the torso → ΔY≈+0.43 m, ΔZ≈+0.65 m) is kept **only as an assumption-laden working estimate, not an L2 derivation** — its inputs are sourced (34° Fig. 32, RP-1024) but the rigid-torso model (eye fixed at the end of a 34° segment, pan top = buttocks contact) is an untested assumption, and the old ±0.06 m bound covered only the percentile spread, not the assumption. Honest bound is wider (±0.10 m at least; the head/neck alone can shift the eye several cm when reclined). **The provisional pan cut-target (−0.42, −0.25, −0.65) is withdrawn** — it implied false precision; do not cut the model to it. What survives is the *directional* finding: the model's pan sits ~0.10 m *aft* of the eye while any 34°-reclined-torso geometry puts the pan several decimeters *forward* of the eye — a sign flip no suit/slump/secular effect (few cm) bridges. The seat needs re-pitching, not a datum tweak. Absolute anchor stays open pending 52-87155. See D1/D3.
4. **Hatch opening: v1's 0.71×0.84 m estimate WITHDRAWN.** The "28×33 in" figure was traced to origin and found to have none — unsourced web repetition. Do not use. Hatch remains genuinely open.
5. **Panel sheets: orthographic, not oblique.** SEDR 300 Fig. 3-5 sheets 3–4 (S/C 4) were directly verified as flat orthographic front views — extent-measurable. Two-method convergence: center panel 0.295±0.025 m vs sim's 0.36 m (20% oversized). Extents ±2–3 cm achievable; all sim panel *angles* remain unattested anywhere.
6. **Eye point: v2's `[derived]` absolute eye point WITHDRAWN.** v2-as-first-written derived an absolute eye Y from a fabricated "pan top −0.70±0.07 m (structural allowance)" — no such source exists; struck. What *is* derivable is the **eye-to-pan vector** (D1): ΔY≈+0.45 m, ΔZ≈+0.67 m (eye aft of pan) from the 34° torso + RP-1024. The absolute eye point stays `[owner]` until the seat installation anchor (Purdue 52-87155) is in hand.

## Estimation hierarchy (unchanged)

- **L0 — primary source:** dimensioned drawing, spec table, or test report with stated effectivity. Closes a row.
- **L1 — proxy:** measured hardware, same-part other S/C, dimensioned museum record. Carries explicit bound + provenance; never presented as truth.
- **L2 — derivation:** computed from L0/L1 inputs with shown arithmetic and a real uncertainty budget. Tag `[derived]`.
- **S — selected simulacrum:** the working value when L0–L2 can't close the row. Tag `[estimated]`, with bound and a named graduation path.

## Dimension register

### D1 — Design eye point (command pilot)
- **Simulacrum:** (−0.42, +0.20, 0.0) m — retained **`[owner]`** (v2's `[derived]` absolute tag withdrawn, see changelog item 6)
- **Working estimate (assumption-laden — NOT an L2 derivation): the eye-to-pan vector.** Torso reclined 34° back from the thrust axis (D2); torso treated as rigid, eye-to-pan length = sitting eye height. NASA RP-1024 Vol. 1 (Webb Associates, Jul 1978; NTRS 19790003563): 1967 USAF rated aircrewmen sitting eye height M=80.95 cm (5th 76.1, 95th 86.1, SD 3.04 cm). Projected on the 34° torso:
  - ΔY (eye above pan top) = 80.95 × sin(34°) = **45.3 cm** (5th–95th: 42.6–48.1 cm)
  - ΔZ (eye aft of pan, toward heat shield) = 80.95 × cos(34°) = **67.1 cm** (5th–95th: 63.1–71.4 cm)
  - minus ~2 cm suit/slump allowance (disclosed judgment) → **ΔY ≈ +0.43 m, ΔZ ≈ +0.65 m**
- **Uncertainty, honestly:** the 5th–95th spread is ±0.03 m, but that is *not* the bound — the rigid-torso assumption dominates. Treat the vector as **±0.10 m at minimum**; the true error could be larger (head/neck articulation when reclined, pan-top vs buttocks-contact offset, secular trends in 1960s aircrew vs RP-1024's 1967 sample). This is why it is a working estimate, not a derivation that closes anything.
- **Assumptions (explicit):** torso direction ≈ backrest direction (Fig. 32 contoured seat); sitting eye height measured erect applies to the reclined torso; pan top ≈ buttocks contact. None is primary-sourced; the vector is a working projection, not a measurement.
- **Model implication:** the model's eye-to-pan is ΔY=+0.65 m, ΔZ=**−0.10 m (pan aft of eye)**. The working estimate puts the pan several decimeters *forward* (toward the nose, −Z) of the eye — a sign flip in Z of ~0.5–0.8 m that no few-cm effect bridges, consistent with a seat that was built upright instead of reclined 34°. This is a seat re-pitch, not a datum tweak. (The old provisional pan target (−0.42, −0.25, −0.65) ±0.06 m is withdrawn — see changelog item 3.)
- **Exhaustion (absolute eye point):** no primary McDonnell/NASA eye-point document exists in NTRS/web/DTIC/NARA/archive.org (log in `eye-point/SEARCH_TRAIL.md`).
- **Graduation:** Purdue 52-87155 (seat installation anchor) fixes the pan in the capsule frame, which fixes the absolute eye point via the vector above.

### D2 — Seat back angle
- **Value: 34° back from the thrust/tower direction — best available, NOT closed.** Confidence: value 34° high (stated in TN D-4031 text); datum-vs-thrust-arrow medium-high (single direct inspection of a small arc in the scanned Fig. 32); flight-installation angle medium-high (the body-slump test's purpose requires flight-representative G orientation, but this is a test setup, not an installation drawing). Graduation: Purdue 52-87155. (The 2026-09-24 MDT push called this "CLOSED as L0" — overstated; corrected in the v2.1 pass.)
- **Provenance:** NASA TN D-4031, *Development and Qualification of Gemini Escape System*, MSC, Jun 1967 (NTRS 19670019706), p.18: "A Gemini seat with contours was mounted on a tower inclined 20° from vertical. The seat was mounted tilted back 34° (fig. 32)". **Figure 32 (p.69, dwg NASA-S-66-12850), verified by direct inspection 2026-09-24:** the 34° arc is drawn between the seat-back edge and a reference line parallel to the figure's thrust arrow; the tower is drawn steep with its own 20°-from-vertical arc. The 34° is therefore **relative to the tower/thrust direction, not laboratory vertical**. In flight terms: seat back 34° back from the vehicle acceleration (longitudinal) axis. In-repo copy `reference/SEAT/NASA-TN-D-4031.pdf` verified (SHA-256 `0486a40a…f5750`).
- **Caveat:** test-setup positioning of a flight-representative seat for the body-slump program, not a dimensioned installation drawing — high confidence on the value (stated in text), medium-high on the datum-vs-thrust-arrow reading (single inspection of a small arc in the scan), medium-high that it is the flight installation angle (the test's purpose requires flight-representative G orientation).
- **Keep separate, never merge:** 34° backrest-vs-thrust-axis | 12° outboard cant | 8° forward cant (cants from SEDR 300 Vol. I §III p.3-3, 30 Sep 1965 ed.: "seats are canted 12° outboard and 8° forward to assure separation").
- **Model-mapping warning (category error corrected):** the model's `seat_back_angle_deg` (comment: "seat back from the Z axis") is applied in code as the backrest's rotation *from the seat-local spine axis* (`Basis(Vector3.RIGHT, …)` on the Back box). The 34° is backrest-vs-*thrust-axis*. Setting `seat_back_angle_deg=34` would tilt the backrest 34° off the spine — not what Fig. 32 shows. To represent the real seat, the backrest must end up 34° from the cabin Z (thrust); the model's spine-from-box-placement is roughly 60° from Z, so the seat assembly needs re-pitching toward the thrust axis, with the 12°/8° cants retained. Owner modeling decision; not a one-number fix.

### Re-pitch applied (2026-09-29, owner decision)
- **What was done:** `CabinDatum.seat_back_from_thrust_deg` = 34° (TN D-4031 Fig. 32) and a derived **52° recline** of the seat body about the fixed `[owner]` design eye, `90 − 34 − 12 + 8` (`CabinDatum.seat_recline_deg()`). The 12° outboard / 8° forward cants are unchanged and still define the ejection-rail frame (`seat_installation_basis`); the seat node now carries that frame then the recline (`seat_body_basis`). The backrest long axis measures 34.0° from cabin +Z, leaning aft.
- **Effect (numbers from the model):** the command pilot's pan moves from 0.16 m aft of the eye to 0.24 m forward of it (D3's required sign change) and 0.19 m below; the shoulder pivot moves 0.23 m forward and 0.09 m down.
- **Not done:** the torso length. D1's eye-to-pan working vector is about 0.78 m against the model's 0.46 m, so the pan is still short of the register's 0.4–0.7 m forward / 0.4–0.5 m below bounds. Lengthening it means moving the pan and backrest seat-local offsets and re-checking clearance against the panels; it is not part of this change.
- **Still open:** confirm the anchor against Purdue 52-87155; D4 spacing and D6 hatch are untouched.

### D3 — Seat reference point / pan centre
- **Status: current model seat placement is geometrically inconsistent with D2 — re-pitch required, not a bound**
- **Finding:** D1's eye-to-pan vector (ΔY≈+0.43 m, ΔZ≈+0.65 m, eye aft of pan) vs the model's (ΔY=+0.65 m, ΔZ=−0.10 m, pan aft of eye). The model's pan sits ~0.75 m too far aft in Z and ~0.2 m too low relative to the eye for a 34°-reclined torso of 5th–95th-percentile eye height. No suit/slump/secular-trend effect (few cm) bridges this; it is a pitch error, not a tolerance.
- **Working target: WITHDRAWN in v2.1.** The provisional pan cut-target (−0.42, −0.25, −0.65) ±0.06 m is struck — the D1 vector's uncertainty is assumption-dominated and the number implied false precision. Retained, robust finding: the model's pan is ~0.10 m *aft* of the eye while a 34°-reclined torso puts the pan several decimeters *forward* of the eye (wide bounds, order ~0.4–0.7 m forward in Z and ~0.4–0.5 m below in Y — do not cut to a point). When the owner re-pitches the seat (backrest face 34° from cabin Z, 12°/8° cants retained), the pan must cross to the forward side of the eye. Confirm against 52-87155 before cutting.
- **Graduation:** Purdue Aeon reproduction of 52-87155 ("Bottom View Seat Assembly") — the only known primary source for the installation anchor. Still unordered.

### D4 — Seat spacing
- **Simulacrum:** 0.84 m — retained, **`[owner]`, no source confirms or refutes**
- **Exhaustion:** full-text SEDR 300, TN D-4031, 52-00005 zones (paraglider-era arrangement drawing — ruled out for pixel measurement: oblique/distorted, no front view, no scale), press kits, NASM, DTIC, web. Documented by the seat hunt.
- **Graduation:** 52-87155 (same Purdue order as D3).

### D5 — Panel regions (positions, angles, extents)
- **Projection correction:** SEDR 300 Fig. 3-5 sheets 3–4 (S/C 4, pp. 3-23/3-24) are **flat orthographic front views** — verified by direct inspection. Extent-measurable. (Sheet 5's S/C 7 view is the oblique one; the old "oblique line art" label applied to the wrong sheets. Positions/angles between panels are still *not* encoded — page composition is for legibility.)
- **Scale anchor:** 144 toggle hex-nut measurements on sheet 4 (median 68 px @ 400 dpi) vs sourced 9/16-in AF spec (14.29 mm) → drawing scale 0.29±0.02. Residual risk: toggle *levers* drawn ~2.3× oversize — nut anchor not standalone-proven; needs the photo cross-check, which it has.
- **Two-method convergence (centre tower/panel):** drawing/nut-scale 0.30±0.02 m wide; S65-18695 photo (MS35058-anchored, 0.2032 mm/px) 0.29±0.03 m → **0.295±0.025 m**. **Sim's 0.36 m is ~20% oversized — fix required.**
- **Per-region best data:**

| Region | Extent (best) | Bound | Position | Angles |
|---|---|---|---|---|
| Centre tower/panel | 0.295±0.025 m wide (converged) | ±2.5 cm | ±3–5 cm (Fig. 2-4 stations grid + vessel envelope) | 16° unattested → ±10° qualitative |
| Pedestal | 0.21±0.02 m wide, ~0.23 m visible height | ±2–3 cm | ±3–5 cm | −52° unattested |
| Instrument wings L/R | measurable by same proven method (not yet run) | ±2–3 cm achievable | ±3–5 cm | 16°/toe/roll unattested |
| Overhead bank | ~0.32±0.03 m (rough, needs edge detection) | ±3 cm | ±3–5 cm | 68.5° unattested |
| Side switch/CB banks | measurable, same method | ±2–3 cm achievable | ±3–5 cm | toe ±90° geometrically plausible, unsourced |
| Water-mgmt panel | measurable, same method | ±2–3 cm achievable | ±3–5 cm | n/a |
| Centre console | on sheet 3, same method | ±2–3 cm achievable | ±3–5 cm | n/a |

- **M3C verdict:** no region reaches sub-centimeter by proxy. Best case ±2–3 cm extents — 5× better than v1's ±15 cm, still 2–3× short of the bar. **Every panel angle in the sim has zero sourcing anywhere found.** Do not claim M3C closed.
- **Do-not-use:** NASM Static #5 artifact (49.8 cm wide) — correspondence to the sheet-3 centre panel unresolved.
- **Graduation:** installation drawings or physical measurement. Best route: **Boeing Historical Services, St. Louis** (`historicalservices@boeing.com`) — direct successor to the McDonnell drawings office; ask whether Gemini crew-station/panel installation drawings are retained and for a drawing index. Parallel (free): NASM Technical and Scale Drawings customized search (2–3 week reply). Third: NARA Fort Worth RG 255 (94-cu-ft JSC History Office Gemini collection).
- **No-new-source program (ready to run):** complete the nut-anchored sheet pass for remaining regions, register positions via the Fig. 2-4 stations grid, cross-check against photo measurements. End state: extents ±2–3 cm, positions ±3–5 cm, angles ±10°.

### D6 — Hatch clear opening
- **Status: OPEN. v1's 0.71×0.84 m `[estimated]` simulacrum is withdrawn.**
- **Adjudication:**

| Candidate | Verdict |
|---|---|
| 0.70×1.20 m (owner) | zero attestation; 1.20 m suspect (hatch bbox only 1.27 m *with* frame) |
| 0.71×0.84 m / 28×33 in (web) | **origin traced to nothing** — exhaustive exact-phrase search (web, NTRS, DTIC, Wikipedia EN/DE, Google Books, archive.org, museums) found no source. Unsourced web repetition. Do not use. |
| 15×51×37 in trapezoid (AIAA 2018) | **debunked** — identical values copy-pasted into the Skylab row of the same table |

- **Live leads (need browser/physical access):** Heritage Auctions lot 50040 — four full-scale McDonnell hatch-shingle blueprints (inspect listing images/title blocks); Purdue 52-87155 Aeon order; NASM hatch photo-measurement (right A19670209004, 21 images; left A19680035000, 4 images) with a scale reference.
- **TN D-4031 re-checked:** hatch-actuator mechanics only, no opening dimensions.

### D7 — Windows
- **SOLVED — primary-sourced (L0).** Replace sim's 0.28×0.22 m rectangle.
- **Values:** inner (cabin-visible) panes **14×8 in = 0.356×0.203 m**; outer pane ~15¾×8½ in = 0.400×0.216 m. Shape: **rounded trapezoid, "approximately elliptical"** — not rectangular. Top of window **tilted ~35° toward the astronaut** when mounted.
- **Axis orientation in the hatch (answers the datum question):** the **14 in / 0.356 m major axis runs laterally — left-right across the hatch**; the **8 in / 0.203 m minor axis runs along the hatch** (the head-to-foot direction in the hatch plane). NASA Ames (Oct 1968) describes "a horizontal major axis of about 14 inches, and a vertical minor axis of about 8 inches" with the hatch in its installed attitude, and TN D-3669 Fig. 1 ("Standard Gemini window mounted in hatch", common to both hatches) shows the installed window visibly wider than tall. In model terms: `window_size` ≈ Vector2(0.356, 0.203) (x = across/lateral, y = along), replacing Vector2(0.28, 0.22).
- **Provenance:** NASA TN D-3669 (1966), *The Effects of a Gemini Left-Hand Window on Experiments Requiring Accuracy in Sighting or Resolution* (Walsh, Warner, Davis) — Fig. 1 captioned "Standard Gemini window mounted in hatch" (common to both hatches); pane thicknesses 0.330/0.380/0.220 in. Independently repeated in NASA Ames (Oct 1968), *Effects of Edge Constraints on Optical Qualities of a Spacecraft Window*. Cross-check: TN D-5471 (Nov 1969) right-window schlieren photos show the same rounded-trapezoid outline (~1.75:1 aspect).
- **Raw sources:** `reference/incoming/sc4/cabin/hatch-window/` (3 NTRS PDFs, SHA-256 recorded).

### D8 — Crew reach
- **Simulacrum:** 0.95 m from the shoulder pivot, retained `[owner]`.
- **Derived bound (2026-09-29, RP-1024 Ch. V, Kennedy 1964 men's grasping reach):** with the shoulders held against the seat back, maximum forward grasp radius from the shoulder pivot is 0.68–0.73 m (5th), 0.76–0.81 m (50th) and 0.84–0.89 m (95th percentile); 6.4 cm less to turn a knob, 12.7 cm less for a full lever grasp. The range width is an unsourced 0.05–0.10 m shoulder-joint depth. 0.95 m therefore implies 0.06–0.11 m (95th) to 0.14–0.19 m (50th) of shoulder travel. Suit, harness and the 34° recline are not in the evidence and all reduce reach.
- **Derivation and limits:** `docs/D8_REACH_DERIVATION.md`; evidence `reach/NASA-RP-1024-VOL1_arm-reach_evidence.txt`; `tools/derive_reach_d8.py`.

## Archive ladder (ranked, updated)

1. **Purdue Aeon reproduction — 52-87155** (~$5, ~1 week): seat installation anchor → collapses D1's dominant uncertainty, closes D3/D4. (Seat assembly only — no M3C value.)
2. **Boeing Historical Services, St. Louis** (`historicalservices@boeing.com`): panel installation drawings / drawing index — the only identified route to `[drawing]`-grade panel pose (positions *and* angles). Email.
3. **NASM Technical and Scale Drawings customized search** (free, 2–3 weeks): SC-4 panel installation drawings + hatch object measurement sheets.
4. **NARA Fort Worth RG 255** (94-cu-ft JSC History Office Gemini collection): Report 8635 and crew-station drawings.
5. **Heritage Auctions lot 50040** hatch-shingle blueprints: live-browser inspection of listing images/title blocks (D6).
6. Dead ends for panels (documented, don't repeat): Purdue/Ohio State/Grissom drawing holdings; SDASM Flickr (Convair/Atlas, not McDonnell); Report 8635 (no public scan, full exhaustion log on file); GOH §II 9 Mar 1964 (no scan; closest is VT S/C 10 Rev A — wrong effectivity).

## Test tripwires (owner sign-off required — deliberate gates, not accidents)

- `test_cabin_datum_traceability.gd` asserts 12 fields are exactly `[owner]`. Adopting v2 re-tags: seat back angle → best-available medium-high (34° back from thrust axis, Fig. 32 — NOT L0-closed, see v2.1 pass), window dims → primary (14×8 in, 0.356 lateral × 0.203 along). Eye point stays `[owner]` (v2's `[derived]` tag withdrawn — only the eye-to-pan *vector* is a working estimate). The OWNER_FIELDS list must be edited — do not do this silently.
- Model fixes v2 demands: **window geometry** replace (0.356×0.203 m rounded trapezoid, 35° tilt, long axis lateral); **centre panel width** 0.36→0.295 m; **seat re-pitch** — backrest to 34° from the cabin Z (thrust) with 12°/8° cants retained; pan must move from ~0.10 m aft of the eye to several decimeters forward of it (wide bounds — the D1 vector is a working estimate, not a cut target; owner to confirm against 52-87155 before cutting). **Do NOT apply "seat_back_angle_deg = 34"** — category error (D2); the field is backrest-vs-spine, the 34° is backrest-vs-thrust.
- M1C/M3C remain open. Proxy geometry supports a working build; it does not close gates.

## Source files produced by the deep hunts (all under `reference/incoming/sc4/cabin/`, SHA-256 recorded, no commits)

- `seat/SETP-seegemini.pdf` — SETP 1964 Gemini/Apollo engineering approaches (cant corroboration, no dims)
- `eye-point/NASA-RP-1024-VOL1_eye-height_evidence.txt`, `eye-point/SEARCH_TRAIL.md`
- `hatch-window/` — 3 NTRS PDFs (TN D-3669, Ames edge-constraints, TN D-5471)
- `panels-deep/SCALE_VERIFICATION_SEDR300.md`, `panels-deep/PANELS_DEEP_REPORT.md`, both SEDR 300 vols, NASA Gemini Design Features, switch spec PDFs, working imagery
