# Gemini IV Geometry Source Manifest

This manifest identifies the drawing/manual/photo sources needed to retire M1C/M3C geometry placeholders. It distinguishes **datum authority** from **configuration authority**: an early dimensioned McDonnell drawing can establish station geometry, while SC-4 field changes and flight-hardware photos decide what Gemini IV actually flew.

Machine-readable research status: `reference/gemini_cabin_geometry_sources.json`.

## 1. Drawing 52-00005 — located, ingested, first-pass transcription recorded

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

The blocker is therefore no longer **locating** 52-00005. All six zones were ingested 2026-09-10 and transcribed (hashes and row-level locators in `reference/incoming/sc4/`): the legible numeric content is station/datum marks (X0.00, Y0.00, Z239.00, OUTER M.L. @ Z 104.50, Z66.74) plus printed labels. No numeric seat, design-eye, hatch, window or panel dimensions are legible in any zone at the available reproduction, so crew-station extraction must come from Report 8635 / SEDR 300 figures or a fuller reproduction of the sheet. Proving which structural relationships survived into SC-4 remains open.

### Configuration warning

The indexed 52-00005 sheet is an **early 1962 design**, so it must not be treated as a complete Gemini IV as-flown drawing. Paraglider/landing-gear provisions and early docking hardware demonstrate configuration drift.

Use it to establish source-backed structural relationships only when the dimension is not superseded by later drawings/field-change notices.

## 2. Later dimensioned general-arrangement cross-check: 52-00103 Rev B

The same NARA index identifies **52-00103, General Arrangement, Rev B, dated 1964-04-01** as a scanned single-sheet side view with basic dimensions. The index specifically records that the heatshield base is dimensioned **1.7 in wider** than the adjoining adapter section.

**Status (2026-09-10): ingested and transcribed.** The scan was inspected and every printed dimension transcribed into `reference/datum_sheet.md` ("52-00103 Rev B transcription"). The 1.7 in step is verified on the drawing itself (90.00 DIA at Z103.44 vs 88.30 DIA adapter forward). Two length conflicts with the GSFC-NEWS datum rows are recorded unresolved there.

This source is closer to the Gemini IV build era and is useful for external-envelope, module-boundary and station/datum reconciliation. It does **not** by itself supply panel planes, seat reference points or the command-pilot design eye point — confirmed by inspection: the sheet is an external arrangement with no interior dimensions.

## 3. Crew-station specification acquisition target: McDonnell Report 8635

**McDonnell Report 8635 — `Gemini Spacecraft-Crew Station System Specification`** defines displays, controls, crew integration and crew responsibility.

Known source history:

- original issue: 1962-02-20;
- early documented revision: 1962-07-13 (NASA Gemini chronology);
- a NASA Contractor Report bibliography independently cites **F. E. Jones, Report No. 8635, Revised April 1964**, prepared by McDonnell under NAS 9-170.

The April 1964 revision is now a high-priority acquisition target because it is temporally much closer to SC-4 than the early 52-00005 baseline and is specifically a crew-station specification. Do not assume it contains dimensioned geometry until a readable copy is obtained; use it as specification/ergonomic authority first and dimensional authority only where the document actually supplies dimensions.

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

## 6. Primary manual: SEDR 300 Volume I

**Project Gemini Familiarization Manual, SEDR 300, Volume I — Long Range and Modified Configurations** is the correct starting manual for the GT-3 / GT-4 / GT-7 family and is preferable to later rendezvous-configuration material when layouts differ.

High-value extraction targets:

- crew-station control/display figures;
- S/C 3/4 electrical figures;
- OAMS/RCS installation figures;
- hatch/window descriptions;
- ejection-seat/crew-station relationships;
- panel names and SC applicability notes.

For geometry, manual illustrations are usually **configuration evidence**, not automatically dimensional authority. A figure without dimensions cannot graduate a placement to confidence A.

## 7. Gemini IV mission-report configuration evidence

**Gemini Program Mission Report: Gemini IV**, MSC-G-R-65-3, remains the principal as-flown configuration cross-check.

Useful observations include:

- spacecraft 4 instrument panels were modified relative to spacecraft 3;
- electrical power used the SC-4 six-battery adapter module;
- figure 3-14 identifies the major control/display regions;
- figure 3-12 shows the RCS arrangement;
- figure 3-13 shows the OAMS arrangement.

The mission report confirms what **SC-4 actually contained**, but its small system illustrations should not replace dimensioned installation drawings when those exist.

## 7a. NASA History Office Gemini diagrams (layout aid, not dimensional)

`reference/NASA-HIST-DIAG/` holds the eight figures from NASA's "Project Gemini
Diagrams" page, ingested 2026-09-23. Seven are reproductions from the
Familiarization Manual (revision 31 December 1964) and one is from the 1966 Press
Reference Book. For recreating the cabin, the useful ones are:

- `GEMINI-CABIN-EQUIPMENT-1`: a labelled view looking forward. It shows the
  hatches, observation windows, overhead, center and pedestal panels, both
  switch/circuit-breaker panels, the abort and egress handles, the attitude
  control handle and the bio-med recorder.
- `GEMINI-CABIN-EQUIPMENT-2` and `GEMINI-INTERIOR-ARRANGEMENT`: the cabin
  section and cutaway, for relative placement.
- `GEMINI-INSTRUMENT-PANELS`: the generic panel and control layout. It is the
  rendezvous-era configuration (keypad, radar), so check it against the SEDR 300
  SC-4 figures before using it for SC-4.

None of them is dimensioned. They can guide topology, labelling and relative
placement at `[estimated]` confidence, but they cannot close M1C or M3C.
Sections 3 and 10 still need Report 8635 or dimensioned SC-4 installation
drawings.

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

**Current partial graduations:**

- the 12° outboard / 8° forward seat installation orientation is source-backed and may be promoted independently;
- the **gross structural envelope and longitudinal station datum** graduated 2026-09-10 from the ingested 52-00103 Rev B scan (52-00005 stations as baseline cross-checks), with two envelope-length conflicts recorded unresolved in `reference/datum_sheet.md`.

M3C as a whole remains blocked until the **design eye point, primary panel planes, seat structural relationship, hatch/window envelope and pressure-vessel envelope** are source-backed enough to make the project's <1 cm overlay claim meaningful. Both newly ingested drawings were inspected and carry none of these; Report 8635 and the SEDR 300 panel figures are the next leads.
