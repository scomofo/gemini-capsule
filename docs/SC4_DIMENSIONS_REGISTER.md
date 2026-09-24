# Gemini IV Crew-Station Required-Dimensions Register — v2

**Date:** 2026-09-23 (MDT); repo copy and review notes 2026-09-24
**Status:** working document — supersedes v1. It is the project's working basis for crew-station geometry now that primary McDonnell/NASA installation documents are not obtainable (owner decision 2026-09-24). **D1 (eye point) and D3 (seat pan) need re-derivation before use**: see "Review notes (2026-09-24)" below.
**Standard:** Scott's direction — "not a pass to be lazy on estimates; we should be able to individually find all of this data or very close to it." Four deep hunts ran 2026-09-23/24 with a find-it-or-document-exhaustion bar. v1's lazy blocks are replaced below with sourced values, computed derivations, or documented exhaustion.

## Review notes (2026-09-24)

Checked in the repo before adoption:

- **D2 verified.** NASA TN D-4031 p. 18 (PDF p. 26), "Body Slump Tests": "A Gemini seat with contours was mounted on a tower inclined 20° from vertical. The seat was mounted tilted back 34 (fig. 32)". The 34° is between the seat back and the thrust/vehicle axis (Fig. 32, Section A-A), not lab vertical; the tower's 20° is rig geometry. In flight that is the angle between the seat back and the vehicle axis, which is what the sim's recline means. The D2 wording below is corrected accordingly.
- **D7 verified.** NASA TN D-3669 (NTRS 19660028852), "Window description": inner panes 14 × 8 in major/minor axes, outer ~15¾ × 8½ in, "approximately elliptical", top "tilted approximately 35° toward the astronaut". The PDF is committed at `reference/incoming/sc4/cabin/hatch-window/NASA-TN-D-3669.pdf` (SHA-256 in `SOURCE.txt`). Orientation: the report's horizontal 14 in major axis runs across the hatch (inboard-outboard) and the 8 in minor axis along it, in the plane of the 35° tilt; the Ames quote and TN D-3669 Fig. 1 make this a sourced orientation.
- **D1 and D3 need re-derivation.** D1 projected sitting eye height with cos(12°), the old recline. At the sourced 34° recline, 80.95 cm × cos 34° ≈ 67.1 cm, not 79.2 cm. That moves D1's eye-Y band and D3's pan-drop target by roughly 12 cm. Until they are redone, the eye point stays `[owner]` and the seat pan is not moved.
- **Evidence files.** Only TN D-4031 (`reference/SEAT/`) and TN D-3669 (above) are in the repo. The other files this register cites (`eye-point/`, `panels-deep/`, `seat/`, the Ames and TN D-5471 PDFs) are not yet committed; add them under `reference/incoming/sc4/cabin/` with their SHA-256 before the rows that depend on them change.

### Applied in the repo so far

| Item | Runtime | Datum-sheet tag |
|---|---|---|
| D7 window extent 0.356 × 0.203 m (across × along) | applied (`CabinDatum.window_size`); shape and 35° tilt still to model | `[drawing]` |
| D2 recline 34° | **documented, not applied**: at 34° the backrest, rotating about its own centre, swings its lower edge into the seat pan, and hinged at the pan it would sit ~0.6 m behind the eye. The recline lands with the D1/D3 seat PR | `[owner]` (12°) until then |
| D6 hatch 28 × 33 in figure | withdrawn from the checklist | unchanged `[owner]` |
| D1 eye re-tag, D3 pan drop, D5 centre panel 0.295 m | not applied (D1/D3 re-derivation; centre-panel control re-layout) | unchanged |

## v1 → v2 changelog (the material corrections)

1. **Seat back angle: 12° → 34° from the thrust/vehicle axis.** The sim's 12° was never a sourced recline; the 12° in SEDR 300 is the *outboard installation cant*. TN D-4031 §"Body Slump Tests" (p.18) + Fig. 32 (p.69, Section A-A) give 34° tilt-back of a flight-representative seat, measured from the thrust/vehicle axis, not lab vertical (the tower's 20° is rig geometry). Primary-sourced.
2. **Window pane: SOLVED.** Sim's 0.28×0.22 m rectangle was wrong in size *and* shape. Two independent NASA reports (TN D-3669 1966; NASA Ames Oct 1968): inner panes 14×8 in (0.356×0.203 m), outer ~15¾×8½ in, rounded-trapezoid/"approximately elliptical", top tilted ~35° toward the astronaut. Primary-sourced; graduates off `[owner]`.
3. **Seat pan: FALSIFIED as modeled** *(needs re-derivation at 34°, see Review notes)*. Anthropometric derivation (NASA RP-1024, 1967 USAF aircrew data) demands eye-to-pan-top 0.72–0.84 m; the model has 0.40 m. Pan top must drop to ≈ −0.59 m (`seat_pan_centre.y` −0.45 → ≈ −0.64). This is a required model fix, not a bound.
4. **Hatch opening: v1's 0.71×0.84 m estimate WITHDRAWN.** The "28×33 in" figure was traced to origin and found to have none — unsourced web repetition. Do not use. Hatch remains genuinely open.
5. **Panel sheets: orthographic, not oblique.** SEDR 300 Fig. 3-5 sheets 3–4 (S/C 4) were directly verified as flat orthographic front views — extent-measurable. Two-method convergence: center panel 0.295±0.025 m vs sim's 0.36 m (20% oversized). Extents ±2–3 cm achievable; all sim panel *angles* remain unattested anywhere.
6. **Eye point: re-tag `[owner]` → `[derived]` proposed** with computed uncertainties (±0.03, ±0.10, 0-def) m. *Held: the derivation used cos 12°; redo at 34° first.*

## Estimation hierarchy (unchanged)

- **L0 — primary source:** dimensioned drawing, spec table, or test report with stated effectivity. Closes a row.
- **L1 — proxy:** measured hardware, same-part other S/C, dimensioned museum record. Carries explicit bound + provenance; never presented as truth.
- **L2 — derivation:** computed from L0/L1 inputs with shown arithmetic and a real uncertainty budget. Tag `[derived]`.
- **S — selected simulacrum:** the working value when L0–L2 can't close the row. Tag `[estimated]`, with bound and a named graduation path.

## Dimension register

### D1 — Design eye point (command pilot)
> **Needs re-derivation (2026-09-24):** the projection below uses cos(12°); at the sourced 34° recline it becomes cos(34°) (80.95 cm → ≈ 67.1 cm). The re-tag is held until this is redone.

- **Simulacrum:** (−0.42, +0.20, 0.0) m — **retained; re-tag to `[derived]` proposed**
- **Uncertainty (computed):** X ±0.03 m (½ of seat spacing), Y ±0.10 m, Z exact (frame origin defined at eye station)
- **Derivation:** NASA RP-1024 Vol. 1 (Webb Associates, Jul 1978; NTRS 19790003563): 1967 USAF rated aircrewmen sitting eye height M=80.95 cm (5th 76.1, 95th 86.1, SD 3.04 cm). ×cos(12° recline) = 79.2 cm; −2 cm suit/slump allowance (disclosed judgment) → 77.2 cm ±0.06 m above pan top. Pan top −0.70±0.07 m (structural allowance) → eye Y = +0.07±0.09 m, band [+0.00, +0.18]. Owner +0.20 sits at the upper edge (~1.4σ) — not falsifiable; retained with ±0.10 covering both. Full arithmetic + quotes + SHA in `reference/incoming/sc4/cabin/eye-point/NASA-RP-1024-VOL1_eye-height_evidence.txt`.
- **Exhaustion:** no primary McDonnell/NASA eye-point document exists in NTRS/web/DTIC/NARA/archive.org (log in `eye-point/SEARCH_TRAIL.md`).
- **Graduation:** Purdue 52-87155 (seat installation anchor) would collapse the dominant ±0.07 structural allowance.

### D2 — Seat back angle
- **Value: 34° between the seat back and the thrust/vehicle axis (recline), primary-sourced — CLOSED as L0.** Measured from the thrust/vehicle axis (Fig. 32, Section A-A), not lab vertical; the tower's 20° is rig geometry.
- **Provenance:** NASA TN D-4031, *Development and Qualification of Gemini Escape System*, MSC, Jun 1967 (NTRS 19670019706): report p.18 (PDF p.26), "Body Slump Tests" — "seat was mounted tilted back 34° (fig. 32)"; Fig. 32 (report p.69, PDF p.77, dwg NASA-S-66-12850) confirms. In-repo copy `reference/SEAT/NASA-TN-D-4031.pdf` verified.
- **Caveat:** test-setup positioning of a flight-representative seat, not a dimensioned installation drawing — medium-high confidence, the only defensible number in existence.
- **Keep separate, never merge:** 34° back recline | 12° outboard cant | 8° forward cant (cants from SEDR 300 Vol. I §III p.3-3, 30 Sep 1965 ed.: "seats are canted 12° outboard and 8° forward to assure separation").

### D3 — Seat reference point / pan centre
> **Needs re-derivation (2026-09-24):** the pan-drop target comes from D1's cos(12°) projection; at 34° it shifts by roughly 12 cm. The pan is not moved until this is redone.

- **Status: current model FALSIFIED — fix required, not a bound**
- **Finding:** model eye-to-pan-top = 0.40 m; RP-1024 derivation demands 0.72–0.84 m (5th–95th percentile). No suit/slump/secular-trend effect (few cm) bridges 0.37 m. Independent cross-check: with the model's current pan, a helmeted head would touch the hatch plane (+0.72); with the corrected pan, 0.39 m clearance — consistent stack.
- **Working target (L2):** pan top ≈ −0.59 m → `seat_pan_centre.y` ≈ −0.64 (from −0.45); re-seat backrest/headrest accordingly.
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
- **Provenance:** NASA TN D-3669 (1966), *The Effects of a Gemini Left-Hand Window on Experiments Requiring Accuracy in Sighting or Resolution* (Walsh, Warner, Davis) — Fig. 1 captioned "Standard Gemini window mounted in hatch" (common to both hatches); pane thicknesses 0.330/0.380/0.220 in. Independently repeated in NASA Ames (Oct 1968), *Effects of Edge Constraints on Optical Qualities of a Spacecraft Window*. Cross-check: TN D-5471 (Nov 1969) right-window schlieren photos show the same rounded-trapezoid outline (~1.75:1 aspect).
- **Orientation (sourced):** the 14 in major axis runs across the hatch (inboard-outboard); the 8 in axis runs along the hatch, in the plane of the 35° tilt. The sim's `window_size` is (across, along) = (0.356, 0.203) m.
- **Raw sources:** `reference/incoming/sc4/cabin/hatch-window/` — TN D-3669 committed with SHA-256; the Ames and TN D-5471 PDFs still to add.

### D8 — Crew reach
- **Simulacrum:** 0.95 m fingertip — retained `[estimated]`, ±0.10 m.
- **Note:** v1 flagged this as circular on the eye estimate. The eye is now `[derived]` (D1), which partially un-circularizes it; a full reach derivation from RP-1024 arm-reach tables remains future work.

## Archive ladder (ranked, updated)

1. **Purdue Aeon reproduction — 52-87155** (~$5, ~1 week): seat installation anchor → collapses D1's dominant uncertainty, closes D3/D4. (Seat assembly only — no M3C value.)
2. **Boeing Historical Services, St. Louis** (`historicalservices@boeing.com`): panel installation drawings / drawing index — the only identified route to `[drawing]`-grade panel pose (positions *and* angles). Email.
3. **NASM Technical and Scale Drawings customized search** (free, 2–3 weeks): SC-4 panel installation drawings + hatch object measurement sheets.
4. **NARA Fort Worth RG 255** (94-cu-ft JSC History Office Gemini collection): Report 8635 and crew-station drawings.
5. **Heritage Auctions lot 50040** hatch-shingle blueprints: live-browser inspection of listing images/title blocks (D6).
6. Dead ends for panels (documented, don't repeat): Purdue/Ohio State/Grissom drawing holdings; SDASM Flickr (Convair/Atlas, not McDonnell); Report 8635 (no public scan, full exhaustion log on file); GOH §II 9 Mar 1964 (no scan; closest is VT S/C 10 Rev A — wrong effectivity).

## Test tripwires (owner sign-off required — deliberate gates, not accidents)

- `test_cabin_datum_traceability.gd` asserts 12 fields are exactly `[owner]`. Adopting v2 re-tags: seat back angle → primary (34°), window dims → primary (14×8 in), eye point → `[derived]`. The OWNER_FIELDS list must be edited — do not do this silently. *(2026-09-24: `window_size` re-tagged `[drawing]` with owner sign-off; seat back angle and eye point stay `[owner]` until the D1/D3 seat PR.)*
- Model fixes v2 demands: seat back 12°→34° (keep 12°/8° cants as separate documented angles); seat pan drop (~−0.35 m); centre panel width 0.36→0.295 m; window geometry replace (rounded trapezoid, 35° tilt).
- M1C/M3C remain open. Proxy geometry supports a working build; it does not close gates.

## Source files produced by the deep hunts (all under `reference/incoming/sc4/cabin/`, SHA-256 recorded, no commits)

- `seat/SETP-seegemini.pdf` — SETP 1964 Gemini/Apollo engineering approaches (cant corroboration, no dims)
- `eye-point/NASA-RP-1024-VOL1_eye-height_evidence.txt`, `eye-point/SEARCH_TRAIL.md`
- `hatch-window/` — 3 NTRS PDFs (TN D-3669, Ames edge-constraints, TN D-5471)
- `panels-deep/SCALE_VERIFICATION_SEDR300.md`, `panels-deep/PANELS_DEEP_REPORT.md`, both SEDR 300 vols, NASA Gemini Design Features, switch spec PDFs, working imagery
