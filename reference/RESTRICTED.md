# Restricted-reference register

Source directories under `reference/` whose material carries usage
conditions. See the rights tiers in [README.md](README.md).

**While this register is non-empty the repository must stay private.** Before
any public distribution, resolve every row and every derived asset below:
clear rights, replace the asset, or remove it.

Facts extracted from restricted material (a dimension, a material identity, a
layout observation) are not themselves restricted and stay in the datum sheet
with their locator. Only bytes and things authored from bytes are.

## Sources

| Source ID | Rights basis | Permitted use in this project | Status |
|---|---|---|---|
| NASM | Smithsonian National Air and Space Museum imagery and object record; the institution marks its imagery "usage conditions apply" | **Full project use**, including authoring textures and geometry from the interior panorama and stills. Owner decision, 2026-09-10, on the basis that this is a private application. Assets authored from it inherit the restriction and are listed below. | ingested in #66 |
| IGS-ASCENT-E | IBM engineering scan; no separate licence statement established | Source inspection and factual program description in this private project. Resolve rights before distributing the scan. The runtime is independently authored orbital mathematics. | PDF inspected locally; manifest published; binary LFS publication pending |
| MF3-DETAIL | IBM detailed math-flow scan; no separate licence statement established | Source inspection and factual version/structure comparison in this private project. Resolve rights before distributing the scan. No chart image or original program is incorporated into the runtime. | PDF inspected locally; manifest published; binary LFS publication pending |
| IBM-OBC-PROGRAMMING | IBM programming-manual scan; no separate licence statement established | Source inspection and independently authored instruction semantics/tests. Resolve rights before distributing the scan. | PDF inspected locally; manifest published; binary LFS publication pending |
| IBM-SOFTWARE-HISTORY | IBM memo scan; no separate licence statement established | Factual program identity and revision mapping. Resolve rights before distributing the scan. | PDF inspected locally; manifest published; binary LFS publication pending |
| FAM-OBC | McDonnell familiarization-manual scan; no separate licence statement established for this copy | Source inspection and factual architecture/applicability descriptions. Resolve rights before distributing the scan. | PDF inspected locally; manifest published; binary LFS publication pending |
| GEMINI-GEOPHYSICS | Undated archival scan; no separate licence statement established | Source inspection and factual constant transcription; no flight-load applicability inferred. Resolve rights before distributing the scan. | PDF inspected locally; manifest published; binary publication pending |
| IGS-ASCENT-SIM-1963 | IBM 1963 simulation-report scan; no separate licence statement established | Source inspection and factual scope/constant transcription. Resolve rights before distributing the scan. | PDF inspected locally; manifest published; binary publication pending |
| IGS-NAV-1962 | IBM 1962 memorandum scan; no separate licence statement established | Source inspection and factual research-history description. Resolve rights before distributing the scan. | PDF inspected locally; manifest published; binary publication pending |

A row may be registered before its directory exists, so that an in-flight
acquisition lands against an agreed obligation rather than after the fact.

## Derived assets

Files authored from restricted sources. Listing one here is bookkeeping, not
a brake: the work proceeds, and this is what a future public release checks.

| Asset | Derived from | Notes |
|---|---|---|
| `PBR_CABIN_PAINTED_METAL` | NASM `NASM-A19670209000-PANO.jpg` | Base colour and roughness measured off the interior panorama (`art/materials/cabin_painted_metal/MEASUREMENT.json`); delivered maps are authored from those values. The measurement is a fact and carries no restriction; the PNGs do. |
| `PBR_PANEL_FACE` | NASM `NASM-A19670209000-PANO.jpg` | Base colour and roughness measured off the interior panorama (`art/materials/panel_face/MEASUREMENT.json`); the six delivered maps are authored from those values. The measurement itself is a fact and carries no restriction; these PNGs do. |
| Native cabin layout geometry | NASM `NASM-A19670209000-PANO.jpg`, `NASM2022-02293.jpg`, `NASM2022-02298.jpg`, `NASM2022-02299.jpg` | `src/cabin/cabin_panel_structure.gd`, `cabin_seat_structure.gd`, `cabin_hatch_structure.gd`; provisional photo-fit profiles, seat shells/soft goods and hatch frames. SC-4 topology cross-checked against SEDR 300 Fig. 3-5 sheets 3/4. See `docs/PANORAMA_LAYOUT_PASS.md`. |
| Native SC-4 equipment detail | NASM `NASM-A19670209000-PANO.jpg`, cross-checked with SEDR 300 Fig. 3-5 sheet 3 | `src/cabin/cabin_centre_equipment.gd`, `cabin_right_equipment.gd`, vertical face in `scenes/instruments/gauge_round.gd`, `assets/textures/cockpit/centre_equipment.svg` and its generator; provisional equipment geometry, finish and authored linework. See `docs/SC4_EQUIPMENT_DETAIL_PASS.md`. |

| `PBR_RENE41_CONICAL`, `PBR_BERYLLIUM_SHINGLE` | NASM `NASM-GT4-OWNER-02.jpg`, `-04.jpg`, `-07.jpg` | Base colour of the dark, oxidised flown finish measured as the sRGB median over recorded pixel boxes (`art/materials/rene41_conical/MEASUREMENT.json`, `art/materials/beryllium_shingle/MEASUREMENT.json`, owner decision 2026-09-28); the delivered base colour and roughness maps are authored from those values. The measurement is a fact and carries no restriction; the PNGs do. |
| `PBR_SEAT_COVERING` | NASM `NASM2022-02293.jpg` | Recorded 20x20 colour sample regions; authored master/runtime texture sets in `art/materials/seat_covering/` and `assets/textures/materials/seat_covering/`. Photographic appearance, with estimated roughness/relief. Private project use. |
| `PBR_RESTRAINT_WEBBING` | NASM `NASM2022-02293.jpg` | Recorded 20x20 colour sample regions; authored master/runtime texture sets in `art/materials/restraint_webbing/` and `assets/textures/materials/restraint_webbing/`. Photographic appearance, with estimated roughness/relief. Private project use. |
| `GEO_SEATS`, `SOFT_SEAT_CUSHIONS`, `SOFT_RESTRAINTS` | Existing native NASM photo-fit seat geometry and the two material sets above | `assets/models/seats.glb`, generated by `tools/export_seat_assets.gd`; two installed seats with embedded covering/webbing textures. Inherits the existing private-project restriction. |

The panel-face material set (`PBR_PANEL_FACE`) is the first expected entry:
its appearance sources include the NASM panorama, so maps authored from it
belong here. A measurement record with an explicit capture method does not.
