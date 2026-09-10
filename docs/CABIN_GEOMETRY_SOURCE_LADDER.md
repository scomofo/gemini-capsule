# Gemini IV cabin geometry source ladder

The cabin geometry debt is no longer one undifferentiated `52-00005` blocker.

## Gross envelope and datum

A later McDonnell source is now indexed in the same NARA acquisition set:

- **52-00103 — General Arrangement, Rev B, 1 Apr 1964**.
- The archive describes it as a single-sheet side view with basic dimensions.
- The archive specifically notes the heat-shield base as **1.7 in wider than the adjoining adapter section**.

**Status (2026-09-10): ingested and transcribed.** The scan (`reference/incoming/sc4/cabin/52-00103_rev_b.pdf`) has been inspected and every printed dimension transcribed with row-level locators into `reference/datum_sheet.md` ("52-00103 Rev B transcription") via the intake template. The 1.7 in heat-shield/adapter step is now verified on the drawing itself (90.00 DIA at Z103.44 vs 88.30 DIA adapter forward). The sheet is an external arrangement, so it graduates gross-envelope and station-datum rows only; it carries no interior/crew-station dimensions. Two length conflicts with the GSFC-NEWS rows (132/228 in vs station arithmetic 135.53/225.53 in) are recorded unresolved in the datum sheet.

## Interior baseline

**52-00005 — Interior Arrangement “Gemini” Spacecraft (Inboard Profile), 29 Jan 1962** is publicly indexed in six photographed zones. **Status (2026-09-10): all six zones ingested and transcribed.** The legible numeric content is station/datum marks (X0.00, Y0.00, Z239.00, OUTER M.L. @ Z 104.50, Z66.74) and printed labels; these support structural station cross-checks against 52-00103 Rev B and are recorded in `reference/datum_sheet.md`. No numeric seat, design-eye, hatch, window or panel dimensions are legible in any zone at the available reproduction, so the sheet cannot graduate crew-station rows.

It is not Gemini IV as-flown configuration authority. The indexed sheet still contains paraglider, landing-gear and unused docking provisions, which make the configuration drift explicit.

## SC-4 effectivity remains separate

SC-4-specific field changes exist in the archive close to flight, including 52-00001 changes dated May 1965. Such overlays outrank an unchanged early baseline for the affected feature.

Therefore:

- **M1C gross structural envelope** is graduated (2026-09-10): dimensions transcribed from the ingested 52-00103 Rev B scan with 52-00005 station cross-checks; two envelope-length conflicts recorded unresolved.
- **M1C design eye, seat-to-panel reach and primary panel planes** remain blocked on SC-4-applicable geometry; both drawings were inspected and carry no crew-station dimensions — next leads are Report 8635 and the SEDR 300 crew-station figures.
- **M3C historical panel geometry** remains blocked on SC-4-effective dimensioned panel/interior sources plus effectivity reconciliation; 52-00005 is ruled out as panel-coordinate authority after inspection.

The project should not promote panel coordinates merely because a dimensioned general-arrangement drawing is available. Datum authority and configuration authority are independent gates.
