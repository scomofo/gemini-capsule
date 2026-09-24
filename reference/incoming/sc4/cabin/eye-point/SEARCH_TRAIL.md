# Search trail — Gemini command-pilot design eye point (gate M1C)

Target: a documented design eye point / eye reference position for the Gemini
crew station, in cabin coordinates, to validate or replace the sim's
`eye_point_cmd = Vector3(-0.42, +0.20, 0.0)` m (provenance `[owner]`).

Date of search: 2026-09-24. Negative results are documented, not assumed.

## 1. NASA NTRS (ntrs.nasa.gov) — full-text + citation search

Queries run (all returned no design-eye coordinate):
- "Gemini visibility crew station"
- "Gemini design eye point" / "Gemini eye reference position"
- "Gemini window visibility" / "Gemini cockpit visibility study"
- "Gemini visual envelope crew station"
- "Gemini Midprogram Conference"
- "Gemini rendezvous visibility docking"
- "Gemini crew station evaluation" / "Gemini human engineering"
- "Gemini crew station mockup" / "Gemini cockpit mockup evaluation"
- "McDonnell Gemini crew station"
- "Gemini anthropometric" / "Gemini ejection seat" / "Gemini seat installation"
- "Gemini mission simulator visual" / "Gemini dynamic crew procedures simulator"
- "Gemini program mission report" / "Gemini IV mission report"

Documents pulled and mined (all NEGATIVE for an eye coordinate):

a) NTRS 19660020336 — NASA SP-121, "Gemini Midprogram Conference Including
   Experiment Results". NTRS PDF (126,025,728 bytes, SHA-256
   21f379b3e6039b4f4cdf388bcb8889d3beafe53d87b9e79e40bf674b39c6a710) is
   structurally corrupt (Invalid XRef); mined the archive.org OCR copies
   (geminimidprogram00gemi / geminimidprogram0000vari /
   NASA_NTRS_Archive_19660020336). §7 "Crew Station and Extravehicular
   Equipment" describes the 80 ft^3 pressurized volume and ~20 ft^3 mobility
   volume per crewmember, side-by-side seating, forward visibility — no eye
   coordinates, no seat installation geometry. The single "eye position"
   occurrence is an ocular counter-rolling vision experiment; the "45-degree
   back angle" occurrence is post-reentry parachute suspension, not the seat.

b) NTRS 19660028852 — NASA TN D-3669, "The Effects of a Gemini Left-Hand
   Window on Experiments Requiring Accuracy in Sighting or Resolution".
   NTRS OCR (31,280 bytes) is degraded; no eye-reference coordinate found.
   Direct PDF endpoint returned a 45-byte error body — needs retry via an
   archive mirror before the final report.

c) NTRS 19680013849 — "Description of an Analytic Method for the
   Determination of Spacecraft Window-Induced Navigation Sighting Errors".
   Valid PDF (736,280 bytes) extracted; analyzes Gemini window refraction
   errors but gives no observer eye point or cabin-coordinate geometry.

d) NTRS 19670095754 — "Gemini Program Mission Report: Gemini IV",
   MSC-G-R-65-3. OCR (650,851 bytes) mined; §3.1.2.9.4 notes SC-4 seat
   assemblies were "essentially the same as GT-3" (parachute-riser
   retraction, ejection-handle safety pin, lower-profile egress kit only).
   Establishes SC-3 as a configuration proxy for seats, but gives no
   metric eye geometry.

## 2. Web / full-text search

- `"Gemini spacecraft" "design eye" point crew station`
- `Gemini capsule "design eye point" OR "design eye position"`
- `McDonnell Gemini crew station "eye" coordinates seat reference`
- Heroic Relics Gemini document collections; Gemini crew-station station
  diagrams; familiarization-manual scans.
No exact design-eye coordinate surfaced anywhere. Heroic Relics confirms
familiarization-manual and ejection-seat material exists but nothing metric
for the eye point.

## 3. DTIC / NARA

- DTIC public discovery endpoint exposes no usable search API (the apparent
  /api/search endpoint returns an image, not JSON).
- NARA's old API URL returns the JavaScript application shell, not JSON —
  no catalog search completable programmatically.
Both limitations are tooling/API-shape failures, not evidence of absence.

## 4. Previously established dead ends (prior work, not re-run)

- McDonnell Report 8635 ("Gemini Familiarization Manual" family): no public
  scan located.
- McDonnell drawing 52-87155 (seat installation): available only by Purdue
  Aeon archive order — highest-value remaining primary source.
- Gemini spacecraft drawings at NASM: no digitized technical/scale drawing
  with a design-eye or sightline mark located online.

## 5. Positive sources found (used in the derivation)

- NASA RP-1024 Vol. 1, "Anthropometric Source Book: Anthropometry for
  Designers" (Webb Associates, July 1978), NTRS 19790003563, mined via
  archive.org item nasa_techdoc_19790003563. Exact quotes, page numbers,
  and SHA-256 recorded in
  NASA-RP-1024-VOL1_eye-height_evidence.txt (same directory).
  - Sitting eye height definition (external canthus, erect), p. III-20.
  - 1967 USAF rated aircrewmen: M 80.95 cm, 5th 76.1 cm, 95th 86.1 cm
    (Ch. VII, pp. VII-56--57); M 31.87 in, SD 1.195 in (Ch. IX, p. IX-46).
- NASA RP-1024 Vol. 2 (NTRS 19790005540) full text is degraded OCR
  (one word per line); not minable for tables.
- WADC-TR-52-321 (1950 USAF flying-personnel survey, archive.org
  DTIC_AD0047953): PDF mirror truncated at 3,530,752 / 10,853,562 bytes,
  corrupt — era-exact data not extracted; disclosed, not guessed.

## Conclusion

No primary McDonnell/NASA document giving the Gemini design eye point in
cabin coordinates was found after the above exhaustion. The value is
therefore established by validation-bounded derivation (cited anthropometry
+ structural bracket + hatch-consistency closure), documented in the
M1C report, NOT by direct historical citation.
