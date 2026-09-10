# Gemini IV Geometry Source Manifest

This manifest identifies the drawing/manual/photo sources needed to retire M1C/M3C geometry placeholders. It distinguishes **datum authority** from **configuration authority**: an early dimensioned McDonnell drawing can establish station geometry, while SC-4 field changes and flight-hardware photos decide what Gemini IV actually flew.

Machine-readable research status: `reference/gemini_cabin_geometry_sources.json`.

## 1. Drawing 52-00005 — located, extraction still pending

**McDonnell drawing 52-00005 — `Interior Arrangement “Gemini” Spacecraft (Inboard Profile)`**

Public archival index lead:

- Space in Miniature, Gemini drawings from the National Archives: `https://www.spaceinminiature.com/ref/gem/nara_files25.html`

The December 2025 NARA Fort Worth research index confirms an early version dated **1962-01-29** and identifies six photographed zones/views:

| Archive image tag | Content described by index | Use in project |
|---|---|---|
| `IMG_4781` | lower zones 14–17, front view, landing gear and interior equipment | lower-cabin structure / station cross-check |
| `IMG_4782` | upper zones 14–17, front view showing crew in seats | seat spacing, shoulder envelope, panel/crew relationship |
| `IMG_4783` | upper zones 14–17, front view, lines and N2 for paraglider control | early configuration only; not SC-4 authority |
| `IMG_4785` | side view with landing gear and other equipment | longitudinal station relationships |
| `IMG_4788` | side view with abort/retrograde separation joint shaped charge | module boundary / longitudinal datum |
| `IMG_4791` | side view with nose gear and docking latches (never used) | early-design context only |

The blocker is therefore no longer **locating** 52-00005. It is acquiring/inspecting these photographs at readable resolution, extracting their dimensions/datum, and proving which structural relationships survived into SC-4.

### Configuration warning

The indexed 52-00005 sheet is an **early 1962 design**, so it must not be treated as a complete Gemini IV as-flown drawing. Paraglider/landing-gear provisions and early docking hardware demonstrate configuration drift.

Use it to establish source-backed structural relationships only when the dimension is not superseded by later drawings/field-change notices.

## 2. Later dimensioned general-arrangement cross-check: 52-00103 Rev B

The same NARA index identifies **52-00103, General Arrangement, Rev B, dated 1964-04-01** as a scanned single-sheet side view with basic dimensions. The index specifically records that the heatshield base is dimensioned **1.7 in wider** than the adjoining adapter section.

This source is closer to the Gemini IV build era and is useful for external-envelope, module-boundary and station/datum reconciliation. It does **not** by itself supply panel planes, seat reference points or the command-pilot design eye point.

## 3. Crew-station specification acquisition target: McDonnell Report 8635

**McDonnell Report 8635 — `Gemini Spacecraft-Crew Station System Specification`** defines displays, controls, crew integration and crew responsibility.

Known source history is now explicitly mapped in `reference/incoming/sc4/crew_station_panel_sources.json`:

- original issue: **1962-02-20**;
- documented revision: **1962-07-13** (NASA Gemini chronology);
- an independent MSC bibliography cites an edition/date of **1963-01-15**;
- a NASA Contractor Report bibliography cites **F. E. Jones, Report No. 8635, Revised April 1964**, prepared by McDonnell under **NAS 9-170**.

A public-search acquisition pass did **not** locate a readable full-text copy of Report 8635. Bibliographic evidence is therefore acquired, but the report itself is not. No crew-station dimension may be promoted from those citations alone.

The April 1964 revision remains the preferred full-text target because it is temporally much closer to SC-4 than the early 52-00005 baseline and is specifically a crew-station specification. Treat Report 8635 as specification/ergonomic authority first and dimensional authority only where an acquired copy actually prints a usable dimension or reference datum.

## 4. Seat orientation — source-backed independently of seat position

SEDR 300 Volume I, Section III `Cabin Interior Arrangement`, Crew Seating, p. 3-3 states that the two crew seats are canted:

- **12° outboard**;
- **8° forward**.

These installation angles may graduate from `[estimated]` status now. They do **not** establish the seat rail/reference-point coordinates, seat spacing, eye point, or the plane/position of any instrument panel.

## 5. SC-4-specific field-change evidence

The NARA index includes SC-4 effectivity changes close to flight. These are higher configuration authority than an unchanged 1962 baseline for the specific feature they modify.

Notable examples:

- `52-00001 4M5`, General Assembly field change notice, effectivity **SC 4**, dated **1965-05-19**; tape width changed to 0.44 in from 0.66 in.
- `52-00001 4M7`, window silk-screen marking change, effectivity **SC 4**, dated **1965-05-21**. The archive researcher notes the markings are not evident in available flight-hardware photography; preserve this as a source conflict until the drawing and flight photos are reconciled.

These FCNs should be ingested as configuration overlays rather than merged invisibly into a generic Gemini model.

## 6. Primary manual: SEDR 300 Volume I — SC-4 panel figures acquired to staging

**Project Gemini Familiarization Manual, SEDR 300, Volume I — Long Range and Modified Configurations** is the correct starting manual for the GT-3 / GT-4 / GT-7 family and is preferable to later rendezvous-configuration material when layouts differ.

The public Volume I mirror used for this acquisition pass is reproducibly fingerprinted as:

- source: `https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf`;
- **485 PDF pages**;
- **20,871,337 bytes**;
- SHA-256 **`4206e4684fd24d35ade8242e9dceebc6466c6648cd7dc9b040f2101313c16907`**.

The SC-4 crew-station figures have been visually verified and staged through Git LFS:

| SEDR locator | PDF page | Effectivity | Verified content | Status |
|---|---:|---|---|---|
| Figure 3-5, sheet 3 of 5, printed p. 3-23 | 65 | S/C 4 | command astronaut's panel, center panel, second astronaut's panel, pedestal panel, center console | staged, non-citable pending exact rights review |
| Figure 3-5, sheet 4 of 5, printed p. 3-24 | 66 | S/C 4 | left/right/overhead switch-circuit-breaker panels, water-management panel, secondary-O2 controls, abort control, plotting board | staged, non-citable pending exact rights review |

The staged raster pages and extraction manifest live under `reference/incoming/sc4/cabin/panels/`. They are page rasterizations only; no perspective correction, inferred scale, or geometry fitting has been applied. The exact Volume I mirror's rights basis still requires review before moving those pages from staging into a citable `reference/<ID>/` source directory.

These figures now resolve the **SC-4 panel identity, configuration and control topology** needed by the crew-station rows. They do **not** resolve the metric geometry of those rows. In particular, apparent perspective in the artwork must not be converted into design-eye distance, center-panel tilt, side-panel toe-in, or panel-plane coordinates.

Other high-value SEDR extraction targets remain:

- S/C 3/4 electrical figures;
- OAMS/RCS installation figures;
- hatch/window descriptions;
- ejection-seat/crew-station relationships;
- panel names and SC applicability notes.

For geometry, manual illustrations are usually **configuration evidence**, not automatically dimensional authority. A figure without dimensions cannot graduate a placement to confidence A.

## 7. Gemini IV mission-report configuration evidence

**Gemini Program Mission Report: Gemini IV**, MSC-G-R-65-3 / NASA-TM-X-60404, remains the principal as-flown configuration cross-check. The NTRS record is `19670095754` and identifies the report as public U.S.-Government work.

Useful observations include:

- spacecraft 4 controls/displays were based on spacecraft 3 with listed modifications;
- spacecraft 4 instrument panels were modified relative to spacecraft 3;
- ACME logic switches were relocated to the overhead switch/circuit-breaker panel;
- electrical power used the SC-4 six-battery adapter module;
- **figure 3-14, printed p. 3-37**, identifies the major control/display regions;
- figure 3-12 shows the RCS arrangement;
- figure 3-13 shows the OAMS arrangement.

The mission report confirms what **SC-4 actually contained**, but its small system illustrations should not replace dimensioned installation drawings when those exist.

## 8. Geometry extraction package

For every relevant drawing view, record:

- drawing number, revision/date and zone;
- spacecraft effectivity if shown;
- station-number convention and origin;
- one or more explicit dimensions used to establish scale;
- hatch hinge/sill/window stations;
- seat rail/pivot/reference locations;
- command-pilot and pilot seat spacing;
- pressure-vessel inner envelope where dimensioned;
- primary panel-plane anchors/angles;
- any feature marked deleted/superseded by later FCNs.

Do not reduce a drawing to a screenshot-only reference. Extract dimensions into `reference/datum_sheet.md` while preserving original units and exact locator.

## 9. Source priority for a geometry conflict

For a Gemini IV as-flown feature, use this order:

1. SC-4-effective dimensioned drawing / field-change notice;
2. later dimensioned drawing proven unchanged for SC-4;
3. early dimensioned baseline drawing, with configuration warning;
4. SEDR 300 SC-4/GT-4 configuration figure or source-backed explicit installation value (such as seat cant);
5. actual Gemini IV prelaunch/in-flight photo from a useful camera position;
6. Gemini simulator photo, only after hardware-vs-simulator differences are considered;
7. museum object / restoration photo;
8. proportional estimate.

A lower-ranked source may expose a contradiction, but it does not silently override a higher-ranked source.

## 10. M1C/M3C graduation checklist

A geometry row may graduate from placeholder only when:

- its exact source locator is recorded;
- spacecraft applicability is known;
- the axis/station convention is understood;
- SI conversion is reproducible;
- any SC-4 field change is incorporated;
- the corresponding model datum can be measured automatically;
- seat-view/photo QA does not reveal an unresolved contradiction.

**Current partial graduation:** the 12° outboard / 8° forward seat installation orientation is source-backed and may be promoted independently.

**Current panel-source graduation:** the S/C 4 Figure 3-5 sheets 3 and 4 locators are now verified for configuration/layout evidence only. They intentionally leave the design eye point, eye-to-panel distance, panel-plane positions/angles and hatch/window metric rows `[estimated]`.

M3C as a whole remains blocked until the **design eye point, primary panel planes, seat structural relationship, hatch/window envelope and pressure-vessel envelope** are source-backed enough to make the project's <1 cm overlay claim meaningful.
