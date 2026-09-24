# Gemini Panel Extents — Precision Reconstruction from Sourced Hardware

Date: 2026-09-24. Analyst: Scout (subagent). No commits. No edits to `docs/` or reference metadata.
Working files live only under `reference/incoming/sc4/cabin/panels-deep/`.

## 1. Objective

Reconstruct physical extents of the Gemini center tower (pedestal panel) and one
instrument wing from a **sourced, visible manufactured dimension**, per the standing rule:
*never guess a dimension — every manufactured size must come from a sourced
datasheet/spec with URL.* Compare against the requested working extents
(centre 0.36×0.46 m, wings 0.36×0.40 m, overhead 0.56×0.28 m, switch panels
0.18×0.34 m) and give an honest precision assessment.

## 2. Source image

**NASA S65-18695** — "View of the cockpit of the Gemini spacecraft", dated 1965-03-25.
- URL: `https://images-assets.nasa.gov/image/S65-18695/S65-18695~orig.jpg`
- Local: `S65-18695_orig.jpg`, 2944×3000 px, 1,367,219 bytes
- SHA-256: `e32966a1610b3e1591427f5ce141ab9fc3ef7bd4fb6d8b899b39d87f289a7d7f`
- Chosen because it is the highest-resolution frontal/oblique view of the center
  stack available; the four nominal NASM JPGs in the repo are 132-byte Git LFS
  pointers locally and unusable.

## 3. Sourced manufactured dimensions (all with provenance)

### 3.1 Toggle-switch bat diameter — the calibration ruler

| Item | Value | Source |
|---|---|---|
| Bat (actuator) diameter | **0.240 in = 6.096 mm** | MS35058K detail spec / MIL-S-83731 toggle datasheet |
| Bushing thread | .468-32 (15/32 in nominal, Ø 11.887 mm) | same |
| Panel hole for 15/32 bushing | 0.480 in = 12.19 mm | Safran sealed-switch catalogue, panel-cutout page |
| Hex nut across-flats | 9/16 in = 14.29 mm (commercial panel nut); MIL hardware 0.593–0.607 in per MIL-DTL-83731C table (OCR-garbled, use with care) | ASMC/Safran catalogues |

Spec URLs:
- MS35058K (Eaton, via Verical): `https://www.verical.com/datasheet/eaton-toggle-ms35058-25-1900066.pdf`
  — **403-blocked at download time (Akamai); dimensions taken from the search-engine
  text extraction of the same document** (Figure 1: thread `.468-32 NS-2A`,
  actuator `.240 in`, actuator height `.69 ±.03 in`; notes: dims in inches,
  ±.02 on two-place / ±.005 on three-place decimals). Archived PDF not obtained;
  flagged below.
- MIL-S-83731 toggle datasheet (C&K, via Mouser): archived locally as
  `CK_MIL-S-83731_toggle_mouser-cn.pdf`,
  SHA-256 `2cd3047e8e10e5531d36cac1e00117f6ff9676b4fa1575d2510935aff3578be3`,
  source `https://www.mouser.cn/datasheet/2/60/mil_m83731-1382611.pdf`.
  A second MIL-S-83731 datasheet (Mouser MS-100746) text extraction gives the
  dimension callout `ø6.35 (ø.25) / 6.10 (.240)` — bat Ø **6.10 mm (0.240 in)**;
  its PDF download timed out and was not archived.
- MS24658G detail spec (2011-04-18, DoD approved; lever-lock, MIL-DTL-3950 family):
  archived as `MS24658_lever-lock_datasheets-com.pdf`,
  SHA-256 `13aecfc6b94355938a7495955f67aa305a19b1a69e08d4cafa85e2d6ca41e9a6`,
  source `https://static.datasheets.com/docs/pdfs/2011/6/23/4/14/49/663/dscc_/manual/ms24658.pdf`.
- Safran military sealed-switch catalogue (archived locally):
  `Safran_MIL-sealed-switches_catalog.pdf`,
  SHA-256 `d810d396b7d8f57cc8a47b5b8e529aace72c0a9e54e96dc438d2f1092b33bd95`,
  source `https://assets.alliedelec.com/v1658225902/Datasheets/aab004b06c53714e9089af5881c0a2b8.pdf`.
  Panel-cutout page: "15/32 DIA. BUSHING / 0.480 DIA. HOLE [12.19]". Lever-lock
  (MS24658 / MIL-DTL-3950) bushing: 15/32-32 UN-2A, shoulder Ø .470 in [11.94 mm].

### 3.2 What was NOT sourced (do not use)

- The smaller red-bezel toggles on the pedestal face (RATE GYROS PRI/SEC, STBY,
  OAMS PWR) and the SEP ELEC row could not be tied to a part number; the
  familiarization manual (SEDR 300, text-extracted to `manual.txt`) gives
  functions, not part numbers. They are **not** used for absolute calibration.
- Telelight bezels, pushbuttons, the "AGE 592" knob, panel screws: no sourced dims.

## 4. Switch-family identification in the photo

The SEP OAMS LINE row (upper center panel) carries large bat toggles with hex nuts.
Four were measured at 4× zoom (`scratch/bigbat0–3.jpg`): **30 ± 2 px bat width**,
~65 px nut across-flats (oblique view, foreshortened).

- Bat/nut ratio in photo: 30/65 ≈ 0.46 (using foreshortened nut) — consistent with
  MS35058-family proportions (0.240 / 0.5625 = 0.427).
- Nut ≈ 65 px → 13.2 mm at calibration scale: matches the 9/16 in (14.29 mm)
  commercial panel nut for 15/32 in bushings within oblique-view foreshortening.
- **Identification: MS35058 / MIL-S-83731 family, 15/32 in bushing, bat Ø 6.096 mm.**
  This is a *visual + dimensional* identification, not a part-number proof from
  McDonnell paperwork — stated as the residual provenance risk.

Counter-evidence handled: the SEP ELEC row, RATE GYROS PRI/SEC row, and wing
toggles are physically smaller (bat/nut ratios 0.33–0.53, inconsistent with one
family) and were excluded from calibration.

## 5. Calibration

- 4 bats × 30 ± 2 px, true Ø 6.096 mm (spec tol ±0.005 in = ±2.1%).
- **Scale at the SEP OAMS LINE row (image y ≈ 1000): 6.096 / 30 = 0.2032 mm/px
  (4.92 px/mm), ±7%** (±6.7% pixel edge blur ⊕ ±2.1% spec tolerance, RSS).

## 6. Region identification (from SEDR 300 panel diagram, rev 1964-12-31)

Local file: `nasa-gemini-main-control-panel-seDR300-1964-12-31.png`. The diagram
names the regions visible in S65-18695:

| Photo region | SEDR 300 name | Markers in photo |
|---|---|---|
| Center tower (measured) | **PEDESTAL PANEL** | RATE GYROS, OAMS PWR, ACME LOGIC, ATTITUDE CONTROL, DROGUE/PARA, REPRESS |
| Upper center (measured) | **CENTER PANEL** | SEP OAMS LINE / SEP ELEC / SEP ADAPT rows, ECS O₂, PROP, event timer |
| Left, upper (partial) | **COMMAND ASTRONAUT'S PANEL** | ΔV tape, event timer "2 0105", STBY/STOP, UP/START |
| Right side (partial) | side switch panel (2nd astronaut) | MAIN BATTERY toggles |
| Right, far (not measured) | SECOND ASTRONAUT'S PANEL | mostly out of frame |

## 7. Measurements

All pixel values are full-resolution (2944×3000) coordinates. Evidence crops with
rulers: `scratch/`.

### 7.1 Center panel width at the calibration row (y ≈ 1000)
- Left edge (flange with breaker strip): x = 700 ± 30
- Right edge (meets right structure): x = 2120 ± 60
- Width: **1420 ± 67 px → 0.288 m ± 0.025 m (≈ 0.29 ± 0.03 m)**

### 7.2 Pedestal (center tower) width at telelight row (y ≈ 1275)
- Left edge: x = 640 ± 20 (`scratch/pedrow_wide.jpg`)
- Right edge: x = 1661 ± 30, from the edge line (1700,1100)→(1566,1700)
  (`scratch/pedright.jpg`)
- Width: 1020 ± 36 px. Depth correction: this row sits ~275 image-px below the
  calibration row and slightly closer to the camera; apply ×1.03 ± 0.05.
- **Width: 0.213 m ± 0.020 m (≈ 0.21 ± 0.02 m)**

### 7.3 Pedestal width lower down (RING B row, y ≈ 1700)
- 816 ± 42 px → **≈ 0.17 ± 0.02 m**. The pedestal visibly tapers (diagram confirms
  trapezoidal planform); this is real taper, not just perspective.

### 7.4 Pedestal visible height
- Top (below SEP ELEC row, y ≈ 1100) to REPRESS bottom (y ≈ 2200, partially
  obscured/cut): 1100 ± 50 px → **≈ 0.23 ± 0.02 m visible** (foreshortened a few
  percent by panel tilt; lower bound — the panel continues out of frame).

### 7.5 One wing — command astronaut's panel, upper section (partial)
- Visible strip x 0–650 (cut off at frame left), y 0–1100 (`scratch/leftpanel.jpg`).
- Local calibration from UP/START and STBY/STOP toggles: bat ≈ 25 ± 3 px
  (angled, black finish — less reliable; family assumed MS35058-class).
  Scale ≈ 0.244 mm/px ± 15%.
- **Visible width ≥ 0.16 m; the full wing (FDI section) is behind the suit/out of
  frame and is NOT measurable in S65-18695.** Reported as a lower bound only.

## 8. Uncertainty budget (per linear extent, 1σ-ish)

| Source | Magnitude |
|---|---|
| Bat pixel edge blur (±2 px on 30 px) | ±6.7% |
| Spec tolerance on bat Ø (±0.005 in) | ±2.1% |
| Depth/perspective transfer between rows | ±5% |
| Panel edge selection (oblique, clutter) | ±20–60 px (≈ ±2–4%) |
| Family misidentification (residual) | unquantified — see §10 |

RSS of quantified terms: **≈ ±9–10%** on well-defined edges at/near the
calibration plane, i.e. **±2–3 cm on a 0.2–0.3 m panel**. Farther from the
calibration plane or on partial/obscured regions: **±4–6 cm**.

## 9. Comparison

### 9.1 Against the requested working extents
| Region | Requested | Measured | Verdict |
|---|---|---|---|
| Centre (0.36×0.46 m) | 0.36 w | Center panel **0.29 ± 0.03 m**; pedestal **0.21 ± 0.02 m** tapering to 0.17 | **Sim width is 24–70% larger** than photo. Requested 0.46 height vs 0.23 m visible pedestal — but the photo cuts the stack, so height is inconclusive. |
| Wings (0.36×0.40 m) | 0.36 × 0.40 | ≥0.16 m visible (partial) | **Inconclusive** — wing not fully visible. |
| Overhead (0.56×0.28 m) | — | not measured | Out of frame / too oblique in S65-18695. |
| Switch panels (0.18×0.34 m) | — | right side panel partial | **Inconclusive** — too oblique/partial. |

### 9.2 Against current `src/cabin/cabin_datum.gd` (observed 2026-09-24; not edited)
| Sim region | Code value | Photo measurement | Note |
|---|---|---|---|
| Centre instrument panel | 0.36 × 1.10 m | 0.29 m wide (upper) | Code width ~24% over photo; 1.10 m height is the full floor-to-overhead stack — not verifiable in this photo. |
| Pedestal | 0.30 × 0.34 m | 0.21 × 0.23 m visible | **Code ~40–45% larger** than the visible pedestal panel. |
| Left/right instrument panels | 0.60 × 0.60 m | ≥0.16 m (partial) | Cannot confirm/deny. |
| Overhead | 0.36 × 0.34 m | — | Not measured. |
| Side switch panels | 0.48 × 0.16 m | — | Not measured. |

## 10. Honest precision assessment

- **Achieved:** ±2–3 cm on the center stack near the calibration plane; ±4–6 cm
  elsewhere in this photo. That is the floor for this method on this image.
- **Sub-centimeter is not achievable here**, for three structural reasons:
  1. The calibration hardware itself carries ±2% manufacturing tolerance and
     ±7% image edge blur — already ±1.5 cm on a 0.2 m panel before any geometry.
  2. Single-photo perspective/depth is uncorrectable without a second viewpoint
     or a known in-plane reference; the ±5% depth term is an estimate, not a measurement.
  3. The Gemini panels use **at least three toggle-switch families** (large
     MS35058-class, smaller red-bezel, subminiature SEP ELEC); only one is
     sourced, and family misidentification would bias absolute scale by up to ~30%.
- **What would tighten it:** (a) a near-orthographic photo of each panel with a
  positively identified MS35058-class switch *in the same plane* as the measured
  edges; (b) the NASM Gemini IV panorama (tiles at
  `https://airandspace.si.edu/sites/default/files/images/panoramas/files/360/interior/A19670209000_1/A19670209000_1_out.xml`)
  for a second viewpoint; (c) a McDonnell dimensioned panel drawing (none found
  in SEDR 300 Vol 1 — it gives functions and layout, not dimensions).
- **Recommendation for the sim:** treat the photo-derived extents as
  **±3 cm (center stack) / unverified (wings, overhead, switch panels)**. Do not
  shrink sim panels to the photo values without a second source — the sim's
  larger values may intentionally include bezels, flanges, or mounting structure
  that the photo measurement excludes.

## 11. Files & provenance (all under `reference/incoming/sc4/cabin/panels-deep/`)

- `S65-18695_orig.jpg` — measurement image (SHA-256 in §2).
- `s65-13919_orig.jpg` — simulator view (checked, no usable panel view).
- `nasa-gemini-main-control-panel-seDR300-1964-12-31.png` — region ID diagram.
- `SEDR300_FamiliarizationManual_Vol1_1965-09-30_ibiblio_GeminiManualVol1.pdf` —
  manual (source URL unverified; see below). `manual.txt` — extracted text.
- `NTRS-19720063746_Gemini-Design-Features_1964-05-01_archive-org.pdf` — (pre-existing).
- `Safran_MIL-sealed-switches_catalog.pdf` — archived (§3.1, SHA-256 in §3.1).
- `CK_MIL-S-83731_toggle_mouser-cn.pdf` — C&K MIL-S-83731 datasheet (bat Ø source
  family; SHA-256 in §3.1). NOTE: supersedes the "download in progress" line —
  this file is archived and verified.
- `MS24658_lever-lock_datasheets-com.pdf` — MS24658G DoD spec (SHA-256 in §3.1).
- `scratch/` — ruler-annotated measurement crops (evidence for §7).
- `cs_*.jpg`, `faces/`, `tiles-l0/` — pre-existing reference material, untouched.

**Repository note (2026-09-24, added when this report was brought into the
repo):** `scratch/`, `manual.txt`, `faces/`, `tiles-l0/` and the SEDR 300
Vol 1 PDF copy named above were never committed, on `scout/cabin-research`
or here. The ruler-annotated crops that §7 cites are therefore not
auditable from the repository. SEDR 300 Vol I is in the repo as
`reference/FAM/SEDR300-VOL1.pdf` (same SHA-256 `4206e468…`), with sheets 3
and 4 rasterized under `reference/incoming/sc4/cabin/panels/`. Treat §7's
pixel values as the analyst's record; any geometry change that relies on
them must re-derive the measurement with a committed, reproducible method.

## 12. Open items / caveats

1. **MS35058K PDF not archived** (Verical 403; Mouser MS-100746 timed out).
   Dimensions used here come from the search-engine text extraction of the Verical
   MS35058K document plus the MS-100746 text extraction (`ø6.10 (.240)`), and are
   corroborated by the archived C&K MIL-S-83731 datasheet (same switch family).
   Before citing in `docs/`, confirm the 0.240 in bat callout against the archived
   C&K PDF's dimension drawing.
2. **Switch family ID is visual+dimensional, not documentary.** No McDonnell parts
   list was found tying Gemini panel switches to MS35058. The bat/nut
   proportion match (0.46 vs 0.427 spec) is good but not proof.
3. **SEDR 300 PDF source URL unverified** (observed in dir, no recorded source).
   Candidate: `https://smallcircles.net/nasa/NASA_Gemini_Manual_Vol_1.pdf` —
   verify bytes before citing.
4. **Wing/overhead/switch-panel extents remain unmeasured** from a sourced
   dimension. The NASM Gemini IV images/panorama (URLs in `reference/NASM/SOURCE.txt`)
   are the next best source — download into this directory, do not replace the LFS stubs.
5. Manual text extraction (`manual.txt`) is poor OCR; part-number grep found nothing.
