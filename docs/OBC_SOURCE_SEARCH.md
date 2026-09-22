# Search for Gemini IV program 6444909 C and its constants

Reviewed 2026-09-22. **The program identity is verified; the executable load
and matching constant/address set have not been located.** The newly recovered
constants below are reference candidates, not a verified Gemini IV memory load.
No runtime values or historical-availability flags change in this update.

## Exact identity to request

The [IBM software-history memo](https://www.ibiblio.org/apollo/Documents/GeminiSoftwareHistory.pdf)
of 10 February 1966, attached table, gives:

| Field | GT-4 entry |
|---|---|
| System math flow | MF-3 MOD II |
| Program number / revision | 6444909, C |
| Start date | August 1964 |
| Initial system math-flow release | September 1964 |
| IBM sell-off date | 15 February 1965 |
| MVS complete | June 1965 |

The table notes say these numbers identify **memory-loader tapes** through
MF-6. The math-flow release column dates the initial release, not the revision
that matches the flown program. Thus a document marked MF-3, or dated September
1964, is not by itself enough to authenticate 6444909 C.

## Recovered constants and related records

| Record | Material actually inspected | What it can support | Why it does not close the SC4 gate |
|---|---|---|---|
| [Geophysical constants](https://www.ibiblio.org/apollo/Documents/GeminiGeophysicalConstants.pdf), `GEMINI-GEOPHYSICS` | Both scanned pages, visually checked | Period mission-planning gravity and conversion constants | Undated; no spacecraft, loader revision, word addresses or binary scaling |
| [IBM 63-564-0159](https://www.ibiblio.org/apollo/Documents/GeminiPreliminaryAscentGuidanceSimulationReport.pdf), 31 January 1963, `IGS-ASCENT-SIM-1963` | Contents, abstract, section IV-E, Appendix F tables; F-3/F-4/F-5/6 visually checked | Full report containing the earlier Appendix E, simulation/environment descriptions, data constants and Stage 2 initialization values | Preliminary simulation predating the GT-4 software; it explicitly describes deviations and unfinished work |
| [Modified-Euler navigation memorandum](https://www.ibiblio.org/apollo/Documents/GeminiModifiedEulerNav.pdf), E. H. Mertz, 26 October 1962, `IGS-NAV-1962` | Two text pages and their date; equations need further visual review before implementation | Early fixed-point navigation research and proposed follow-up studies | Not a loader listing or evidence of the SC4 algorithm/revision |
| [Detailed drawing 6444540 B](https://www.ibiblio.org/apollo/Documents/GeminiMinnickMathFlow.pdf), existing `MF3-DETAIL` | Previously inspected drawing; archive descriptions compared | Earlier operational flow reference | The archive overview calls it MF-3 while the document index tentatively assigns MF-2. Preserve the drawing identity; the family label is uncertain. Neither description establishes 6444909 C. |
| [Leist memory-assignment sample](https://www.ibiblio.org/apollo/Documents/GeminiLeistSampleMemAssignments.pdf) | Sample's context in the preservation project; extracted text | Illustration of code/memory conventions | The archive identifies these as modern reconstructed examples, not contemporary flight listings |

The factual transcription is in
`reference/gemini_historical_constant_candidates.json`. Decimal values are
strings to retain the printed precision. Unknown memory addresses, binary
scales and encoded words remain null. This file is outside runtime assets and
has no runtime reader. The three new source packages publish acquisition
manifests; their PDFs were downloaded and retained locally, with no unbacked
Git LFS pointers added.

Selected values from the geophysical sheet (page 1):

| Source quantity | Printed value |
|---|---|
| Earth gravitational radius, a | 6,378,166 m |
| Geocentric gravitational parameter, mu | 3.986031 x 10^14 m^3/s^2 |
| Equatorial gravity, g_E | 9.78030 m/s^2 |
| Reciprocal flattening | 298.3 |
| Earth rotation, omega | 0.729211508 x 10^-4 rad/s |
| Canonical time, T | 806.8137 s |

These were read from the rendered scan. The searchable OCR misreads several
digits, notably mu, g_E and T. The sheet's J/H/D coefficients belong to its own
printed potential expression; **J is not labeled J2**, and the coefficients
must not be inserted into a differently normalized gravity model unchanged.

A numerical cross-check also leaves a source discrepancy unresolved: using
the printed SI values, `sqrt(a^3 / mu)` is approximately 806.81393617 s, whereas
the sheet prints 806.8137 s. The difference is about 0.00023617 s, exceeding
half a unit in the last printed time digit. The imperial values give about
806.81378378 s, so changing unit representations does not reproduce the
printed time either. The candidate file preserves every printed value; it
does not silently replace T or infer an OBC word from it. The alternate
radius, gravitational parameter and nautical-mile conversions agree within
their printed rounding precision. These checks assess internal consistency,
not flight applicability.

The 1963 report adds especially useful cautions:

- Table F-I (F-3/F-4; PDF pages 203/204) labels the 0.5 s computation cycle and
  0.05 s fast-loop cycle as estimates. Its longitude row is 83.55 degrees W,
  with a footnote correcting this to 80.55 degrees W. The equatorial-radius
  row also has suspect printed scaling. Those entries cannot be accepted
  mechanically as flight constants.
- Table F-2 (F-5/6; PDF page 205) has Stage 2 initialization values. This page
  disappears entirely in the local text extraction, so the candidate values
  were read from the page image. Units absent from the table remain unspecified.
- Section IV-E (4-4) discusses possible late loading of constants such as
  target radius and velocity. Verifying the program alone would not establish
  the complete launch-time or in-flight data state.

## Search coverage and limits

The preservation project's [Gemini page](https://www.ibiblio.org/apollo/Gemini.html)
and [document index](https://www.ibiblio.org/apollo/links2.html#OBC) were read,
including the linked software/history, constant, simulation and sample-code
records. Its published inventory still says it has no contemporary OBC source
or binary. That describes this collection, not every archive worldwide.

Direct NASA NTRS catalog queries returned these counts on the review date:

| Query (`q`, maximum 100 records) | Returned records |
|---|---:|
| `6444909` | 0 |
| `Gemini AND computer` | 28 |
| `Gemini AND constants` | 0 |
| `Gemini AND ("math flow" OR "operational program" OR "memory load")` | 0 |
| `"Gemini IV"` | 20 |

The request pattern was `https://ntrs.nasa.gov/api/citations/search?q=...&page.size=100`.
Results were examined by title/metadata; the relevant full-text downloads for
[NASA SP-121 guidance/control](https://ntrs.nasa.gov/citations/19660020339),
[the RTCC final report](https://ntrs.nasa.gov/citations/19680020624), and
[Computers in Spaceflight](https://ntrs.nasa.gov/citations/19880069935) were also
inspected. The RTCC report concerns ground computers, not the OBC load.
Catalog zeroes are not evidence that unindexed scans or physical records do
not exist. Broad web search produced mostly irrelevant results; CHM and
Smithsonian catalog pages could not be inspected through the available access.

## Concrete archival lead

The strongest identified records lead is **NARA Record Group 255, Johnson Space
Center records at Fort Worth**, not a confirmed holding of this particular tape.
The [official RG 255 guide, section 255.4.7](https://www.archives.gov/research/guide-fed-records/groups/255.html#255.4.7)
lists Gemini Program Office historical files (1965-1969), History Office source
files on Gemini (1958-1974), technical-publication files (1962-1970), and
procurement contract files (1959-1968).

An archival search request should ask for finding aids and file/box identifiers
for these specific items:

1. IBM Gemini OBC **MF-3 MOD II, memory-loader tape 6444909 revision C**, for
   **GT-4/SC-4**, sold off 15 February 1965.
2. Matching assembly listings or symbolic card decks; load/tape printouts or
   core dumps; symbol/address cross-references; constant tables and fixed-point
   scales; sector checksums and acceptance/MVS reports.
3. Change records and final prelaunch constant loads/MDIU/DCS updates applicable
   to the 3 June 1965 launch, including differences from GT-3's 6444566 C.
4. Related IBM Space Guidance Center records and the James Joachim, Dale F.
   Bachman, Lee Jackson and LeRoy S. Jimerson interviews recorded at Owego in
   April 1968. Tomayko's source notes, chapter 1 notes 32/36, identify these as
   Johnson Space Center History Office transcripts; they are leads to records,
   not substitutes for the missing load.

NARA's [Fort Worth contact page](https://www.archives.gov/fort-worth) currently
lists `ftworth.archives@nara.gov`. No inquiry has been sent. The guide and
historical citations establish a sensible place to ask; they do not establish
that the requested software or tape survives there.

## Verification required before runtime use

Acceptance needs a documented chain from the acquired artifact to 6444909 C
and GT-4, with the matching constants, their addresses and binary interpretation.
Acquisition hashes identify the bytes we received; they do not authenticate a
flight revision. A complete image or same-revision reconstruction also needs
independent reference results and the unresolved CPU/interface checks listed in
[OBC_EXECUTION.md](OBC_EXECUTION.md). Until then, `complete_program_available`
and `sc4_load_verified` remain false.
