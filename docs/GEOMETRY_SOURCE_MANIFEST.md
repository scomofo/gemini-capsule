# Gemini IV Geometry Source Manifest

This manifest identifies the drawing/manual/photo sources needed to retire M1C/M3C geometry placeholders. It distinguishes **datum authority** from **configuration authority**: an early dimensioned McDonnell drawing can establish station geometry, while SC-4 field changes and flight-hardware photos decide what Gemini IV actually flew.

## 1. Primary drawing target: 52-00005

**McDonnell drawing 52-00005 — `Interior Arrangement “Gemini” Spacecraft (Inboard Profile)`**

Public archival index lead:

- Space in Miniature, Gemini drawings from the National Archives:
  https://www.spaceinminiature.com/ref/gem/nara_files25.html

The index identifies an early version dated **1962-01-29** and the following captured zones/views:

| Archive image tag | Content described by index | Use in project |
|---|---|---|
| `IMG_4781` | lower zones 14–17, front view, landing gear and interior equipment | lower-cabin structure / station cross-check |
| `IMG_4782` | upper zones 14–17, front view showing crew in seats | seat spacing, shoulder envelope, panel/crew relationship |
| `IMG_4783` | upper zones 14–17, front view, lines and N2 for paraglider control | early configuration only; not SC-4 authority |
| `IMG_4785` | side view with landing gear and other equipment | longitudinal station relationships |
| `IMG_4788` | side view with abort/retrograde separation joint shaped charge | module boundary / longitudinal datum |
| `IMG_4791` | side view with nose gear and docking latches (never used) | early-design context only |

### Configuration warning

The indexed 52-00005 sheet is an **early 1962 design**, so it must not be treated as a complete Gemini IV as-flown drawing. Features such as paraglider/landing-gear provisions and early docking hardware are evidence of configuration drift.

Use it to establish source-backed structural relationships only when the dimension is not superseded by later drawings/field-change notices.

## 2. SC-4-specific field-change evidence

The same NARA index includes SC-4 effectivity changes close to flight. These are higher configuration authority than an unchanged 1962 baseline for the specific feature they modify.

Notable examples:

- `52-00001 4M5`, General Assembly field change notice, effectivity **SC 4**, dated **1965-05-19**; tape width changed to 0.44 in from 0.66 in.
- window silk-screen marking change (`IMG_4775` in the index), effectivity **SC 4**, dated **1965-05-21**. The index author notes that the markings are not evident in available flight-hardware photography; this is a good example of a source conflict that should remain explicitly unresolved until checked against the drawing itself and flight photos.

These FCNs should be ingested as configuration overlays rather than merged invisibly into a generic Gemini model.

## 3. Primary manual: SEDR 300 Volume I

**Project Gemini Familiarization Manual, SEDR 300, Volume I — Long Range and Modified Configurations**

Public scan:

- https://www.ibiblio.org/apollo/Documents/GeminiManualVol1.pdf

This is the correct starting manual for the GT-3 / GT-4 / GT-7 family and is preferable to later rendezvous-configuration material when layouts differ.

High-value extraction targets:

- crew-station control/display figures;
- S/C 3/4 electrical figures;
- OAMS/RCS installation figures;
- hatch/window descriptions;
- ejection-seat/crew-station relationships;
- panel names and SC applicability notes.

For geometry, manual illustrations are usually **configuration evidence**, not automatically dimensional authority. A figure without dimensions cannot graduate a placement to confidence A.

## 4. Gemini IV mission-report configuration evidence

**Gemini Program Mission Report: Gemini IV**, MSC-G-R-65-3.

- NASA NTRS: https://ntrs.nasa.gov/citations/19670095754

Useful configuration observations include:

- spacecraft 4 instrument panels were modified relative to spacecraft 3;
- electrical power used the SC-4 six-battery adapter module;
- figure 3-14 identifies the major control/display regions;
- figure 3-12 shows the RCS arrangement;
- figure 3-13 shows the OAMS arrangement.

The mission report is especially valuable for confirming what **SC-4 actually contained**, but its small system illustrations should not replace dimensioned installation drawings when those exist.

## 5. Geometry extraction package to create when 52-00005 imagery is acquired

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

Do not reduce the drawing to a screenshot-only reference. Extract the dimensions into `reference/datum_sheet.md` while preserving the original units and locator.

## 6. Source priority for a geometry conflict

For a Gemini IV as-flown feature, use this order:

1. SC-4-effective dimensioned drawing / field-change notice;
2. later dimensioned drawing proven unchanged for SC-4;
3. early dimensioned baseline drawing, with configuration warning;
4. SEDR 300 SC-4/GT-4 configuration figure;
5. actual Gemini IV prelaunch/in-flight photo from a useful camera position;
6. Gemini simulator photo, only after hardware-vs-simulator differences are considered;
7. museum object / restoration photo;
8. proportional estimate.

A lower-ranked source may expose a contradiction, but it does not silently override a higher-ranked source.

## 7. M1C/M3C graduation checklist

A geometry row may graduate from placeholder only when:

- its exact source locator is recorded;
- spacecraft applicability is known;
- the axis/station convention is understood;
- SI conversion is reproducible;
- any SC-4 field change is incorporated;
- the corresponding model datum can be measured automatically;
- seat-view/photo QA does not reveal an unresolved contradiction.

M3C as a whole remains blocked until the **design eye point, primary panel planes, seat relationship, hatch/window envelope and pressure-vessel envelope** are source-backed enough to make the project's <1 cm overlay claim meaningful.