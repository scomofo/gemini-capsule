# Visual asset checklist (M5A)

A working list for producing the 17 visual targets in
`assets/data/art/m5a_asset_manifest.json`. Audio targets are tracked in the
same manifest but are not listed here.

Source-guided interior layout follow-up: [panorama layout pass](PANORAMA_LAYOUT_PASS.md).

Runtime presentation follow-up: [cockpit quality pass, 2026-09-15](VISUAL_QUALITY_PASS_2026-09-15.md).
This records attachment, material-binding and instrument-readability fixes;
the manifest remains authoritative for asset status.

The per-target notes below describe the original authoring backlog. Several
targets have since reached `runtime_ready`; use the live manifest and its
validator for current states and dependencies.

Run `python3 tools/validate_asset_pipeline.py` after every manifest edit. It
is the gate, not this file.

## How a target advances

`blocked_source` → `ready_for_authoring` → `authoring` → `runtime_ready` → `release_ready`

The promotion rules the validator actually enforces:

- **To `ready_for_authoring`**: every `source_id` on the target must have a
  materialized `reference/<ID>/SOURCE.txt`. That is the whole gate.
- **To `runtime_ready` (PBR set)**: `MEASUREMENT.json` exists, its `asset_id`
  matches, it declares a `method` and a non-empty `samples` list, all three
  maps (`base_color`, `roughness`, `normal`) exist in both `master_maps` and
  `runtime_maps`, and every delivered map shares one pixel size.
- **To `runtime_ready` (soft goods)**: the owning geometry *and* every
  material dependency must already be `runtime_ready`.
- **Blender export**: `tools/blender/export_m5a_glb.py` rejects a scene whose
  unit scale is not 1.0 (1 unit = 1 metre), any object with unapplied scale or
  a negative transform determinant, and any `DATUM_*` marker that is not an
  Empty. Objects prefixed `QA_` or `REF_` are excluded from export.

A measurement is not a guess with a number on it. `method` should say how the
value was obtained, and `samples` should carry the readings it came from.

`tools/measure_material.py` writes that record for you. Open the source image
in an editor, eyedropper a few regions, and hand it the readings:

```
python3 tools/measure_material.py \
  --asset-id PBR_BERYLLIUM_SHINGLE \
  --source-id NASM --source-file reference/NASM/NASM2022-02293.jpg \
  --sample 'name=shingle_lit;srgb=178,180,172;px=1204x388;n=2500' \
  --sample 'name=shingle_shadow;srgb=96,98,95;px=880x612;n=1600' \
  --roughness 0.42 --roughness-method 'specular lobe width, visual match'
```

It converts sRGB to linear properly, averages, reports the spread across your
samples, records the SHA-256 of the exact file you sampled, and writes the
PROVENANCE.json beside it. It refuses to run on a Git LFS pointer, so a
checkout without `git lfs pull` cannot produce a measurement of pointer text.
It does not open the image itself: you are already looking at it, and several
sources are restricted.

Then `tools/make_material_maps.py` turns that measurement into the three maps
the validator gates on:

```
python3 tools/make_material_maps.py \
  --asset-id PBR_BERYLLIUM_SHINGLE --size 1024 \
  --grain 0.06 --spread 0.08 --relief 0.004
```

The measurement decides the values; the tool decides only the variation around
them. It refuses to run without a measurement, and refuses a measurement with
no stated roughness, because a roughness map cannot be authored from a value
nobody stated. It writes all six paths — master and runtime — at one shared
pixel size, plus the `PROVENANCE.json` that carries the measurement method,
the source SHA-256, and the restricted-source flag. Output is deterministic:
same measurement and seed, byte-identical PNGs, so a re-run is a no-op in the
diff and a changed map means a changed input.

PNG encoding is done with `zlib` alone. The maps are flat-plus-noise and the
repository has no imaging dependency; adding one to write a few hundred
kilobytes would be a poor trade. The encoder is tested against the validator's
own PNG size reader, so the two agree by construction.

So the authoring chain is now complete end to end **except for the readings
themselves**, which need a human with the image open. That is the real
remaining gate on all five unblocked PBR sets — not tooling.

## Where the eyedropper method stops

`srgb_eyedropper_v1` assumes a **diffuse** surface. On matte paint it works:
what the photograph records is mostly the surface's own reflectance under a
known-ish light. On a specular metal it does not, and the failure is not
subtle.

Measured over `NASM2022-02298`, which shows the whole exterior against a black
studio backdrop:

| Region | Patches with a clipped channel | Median per-channel std | Mean red, p10 to p90 |
|---|---|---|---|
| Conical section (Rene 41) | **90%** | 35 | 3 to 170 |
| Cylindrical section (beryllium) | **76%** | 34 | 0 to 140 |

Those numbers are the metal reflecting the softboxes and the black background.
A reading of 40 there means "currently reflecting the backdrop", not "dark
metal", and averaging such readings produces a number that is confidently
wrong rather than merely uncertain. Glass is the same problem in a different
form: a window has no diffuse albedo to sample, only a reflection and whatever
is behind it.

So three targets are blocked **on method, not on source**, and their manifest
rows say so:

- `PBR_BERYLLIUM_SHINGLE` and `PBR_RENE41_CONICAL` need F0 reflectance from
  published optical data for beryllium and a nickel-steel alloy.
- `PBR_WINDOW_GLASS` needs index of refraction, transmission and roughness
  from specification, with base colour near black.

That second method now exists: `tools/declare_material.py` records base colour
and surface parameters from material identity, in the same shape the validator
gates on, with the `samples` entries saying where each number came from
instead of which pixels it was read from. All three targets are declared.

A declaration must say how it is sourced. Give `--citation`, or
`--pending-citation` to record the debt explicitly; refusing to say is an
error, because silence is how an unsourced value stops looking unsourced.
`--list-pending` counts what is outstanding, so the debt is countable rather
than dissolved into the files:

```
$ python3 tools/declare_material.py --list-pending
PBR_BERYLLIUM_SHINGLE
PBR_RENE41_CONICAL
PBR_WINDOW_GLASS
3 declaration(s) awaiting a citation
```

### Colour space is the trap here

The values were supplied as both a hex and a decimal, and the two are not the
same colour. `#B6B6B6` is **0.468** linear; the 0.71 quoted beside it is
182/255, the 8-bit value treated as if already linear. Godot interprets a hex
albedo as sRGB and converts it, so the hex is authoritative, and following the
decimal would give a visibly brighter metal. The physics agrees: beryllium
reflects roughly half of visible light, so 0.468 fits and 0.71 does not. Same
correction for Rene 41: `#CBCBCB` is 0.597, not 0.80.

| Target | sRGB | Linear | Roughness | Metallic |
|---|---|---|---|---|
| `PBR_BERYLLIUM_SHINGLE` | `#B6B6B6` | 0.468 | 0.30 | 1.0 |
| `PBR_RENE41_CONICAL` | `#CBCBCB` | 0.597 | 0.45 | 1.0 |
| `PBR_WINDOW_GLASS` | `#050505` | 0.0015 | 0.01 | 0.0, IOR 1.52 |

Superseded for the two exterior metals by owner decision (2026-09-28): the
model now shows the flown article's dark, oxidised finish, measured off the
owner's photographs. See "Exterior photo check", "Exterior finish". The
declared bright-metal values above are kept here as the record of what
material identity alone gives.

## Corrugated shingles

The Gemini exterior shingles are corrugated for stiffness against thermal
load, and that corrugation is **regular**: parallel ridges at a fixed pitch,
with lap joints between courses. Noise cannot produce it. Cellular or value
noise gives randomly placed cells, and Godot's `FastNoiseLite` has no axis
scale with which to stretch them into ridges, so the usual "stretch some
noise" recipe does not apply.

`tools/corrugation.py` builds the height field directly and
`make_material_maps.py` turns it into the normal map with the same
central-difference code it uses for grain, so the two cannot disagree about
conventions. Albedo and roughness keep the fine grain; only the normal takes
the corrugation, because ridges are a shape of the panel rather than a
variation in its surface.

```
python3 tools/make_material_maps.py --asset-id PBR_RENE41_CONICAL \
  --size 1024 --normal-profile corrugated \
  --ridges 16 --corrugation-profile trapezoid --seams 3 --relief 0.02
```

`trapezoid` gives flat crests joined by straight flanks, which is closer to
rolled sheet than a sine. Ridge and seam counts are integers so the tile
repeats exactly at any UV scale.

### Beryllium is flat

Only the Rene 41 shingles are beaded. The beryllium shingles on the RCS and
nose sections are flat cross-rolled sheet, unbeaded, and must never be given a
corrugated normal map. `corrugation.BERYLLIUM_IS_FLAT` records that so the
distinction survives contact with a future author in a hurry.

### Pitch is now derived, not chosen

A dimensioned bead profile was supplied on 2026-09-11 via secondary sources
(space1.com, astronautix.com), **not** a McDonnell drawing:

| | |
|---|---|
| Pitch, peak to peak | 38.10 mm (1.50 in) |
| Flat crest, and trough | 12.70 mm (0.50 in) each |
| Flank horizontal run | 6.35 mm (0.25 in) each |
| Depth | 6.35 mm (0.25 in) |
| Skin gauge | 0.41 mm (0.016 in) |
| Flank angle | 45deg, rise over run |

These close exactly: 12.70 + 12.70 + 2 x 6.35 = 38.10 mm. An earlier version
gave a 0.75 in bead and a 0.75 in trough in the same 1.50 in pitch, leaving
zero run for the flanks and describing vertical walls that cannot be pressed
into 0.016 in sheet. `flat_fraction_of` still refuses such a profile.

**Two magic numbers are now derived.** `--pitch-mm` with `--tile-m` gives the
ridge count (38.10 mm is 26.2467 ridges per metre) and `--depth-mm` with
`--tile-m` gives the relief, because relief is simply the bead depth expressed
in tile widths: the flank run cancels out of the slope. So:

```
python3 tools/make_material_maps.py --asset-id PBR_RENE41_CONICAL \
  --size 1024 --normal-profile corrugated \
  --corrugation-spec 'pitch_mm=38.10;flat_mm=12.70;depth_mm=6.35;tile_m=1.0;seams=3'
```

The individual flags still work; the packed spec exists because
`workflow_dispatch` allows only **ten** inputs and the corrugation options
alone would blow that. An unknown key in the spec is an error rather than a
shrug, so a typo cannot silently leave a default in place and render a
plausible-looking map at the wrong pitch.

The delivered map measures **44.68deg** against the specified 45deg. The
shortfall is the ridge count rounded from 26.2467 to 26 to keep the tile
seamless, and the provenance records both figures so it stays visible.

Measure that angle clear of a seam. A seam row is pressed down by
`seam_depth`, so its slope reads about half the flank angle; checking row 0 of
a three-seam map gives 21.84deg and means nothing.

This is a dimensioned lead, not drawing authority. It is good enough to derive
a pitch from and not good enough to call the geometry source-modelled.

## Source packages

| Source ID | State | Unblocks |
|---|---|---|
| NASA-IMG | ingested | appearance constraints across most sets |
| NASM | ingested, **restricted** | material identity, interior panorama |
| SEDR-DWG | ingested | drawings; exterior and window geometry |
| **SEAT** | **missing** | 2 PBR sets, both soft goods, the seat geometry |
| **FAM-PANEL** | **missing** | panels, controls library, instruments library |
| **FAM** | **missing** | cabin structure, props |

Acquiring those three documents is the single highest-leverage action on this
list: they gate 10 of the 17 visual targets.

**Rights note.** NASM material may be used fully inside this private project,
including authoring textures and geometry from the panorama. Anything authored
from it is recorded in the derived-asset table in `reference/RESTRICTED.md`.
A measurement with a recorded capture method is a fact and carries nothing.

## Start now

Three material sets are unblocked. Each needs a measurement record before it
can go `runtime_ready`; no numeric PBR value is declared anywhere yet.

### PBR_CABIN_PAINTED_METAL
- [ ] Eyedropper several regions from the ingested photo set and the panorama
- [ ] `tools/measure_material.py --asset-id PBR_CABIN_PAINTED_METAL ...` writes MEASUREMENT.json and PROVENANCE.json
- [ ] Author `base_color`, `roughness`, `normal` masters at one shared pixel size
- [ ] Deliver the three runtime maps to `assets/textures/materials/cabin_painted_metal/`
- [ ] If authored from the panorama, add a row to the derived-asset table
- [ ] Promote to `runtime_ready`; validator green

### PBR_PANEL_FACE
- [ ] Same six steps under `art/materials/panel_face/`
- [ ] Keep the line art out of it: panel figures constrain identity and layout, not paint, gloss or wear
- [ ] Replace the near-black satin placeholder in `src/presentation/cabin_materials.gd` once delivered

### PBR_WINDOW_GLASS
- [ ] Same six steps under `art/materials/window_glass/`
- [ ] Sources are the drawings plus the photo set
- [ ] Keep it cheap: no refraction that destabilises VR frame time
- [ ] Replace the fresnel-rim placeholder once delivered

### GEO_REENTRY_MODULE and GEO_ADAPTER
Both cite only SEDR-DWG, which is ingested, so both satisfied the promotion
gate already and were sitting at `blocked_source` for no reason. Promoted
2026-09-10; the validator reports no error against either.

**The outer mould line is now authored, not sketched.**
`assets/data/art/gemini_oml_profile.json` carries the full revolved profile of
both assemblies, every station and diameter transcribed from 52-00103 Rev B, with
each point labelled `drawing` (printed on the sheet) or `derived` (station
arithmetic or a printed angle). Nothing in it is estimated.

That file is the single source of truth. `tools/blender/oml_profile.py` reads
it for the offline build and `src/presentation/gemini_exterior.gd` reads it for
the runtime mesh, so the exported GLB and the in-engine exterior cannot drift
apart. Both sides re-derive the drawing independently — 21 Python tests and 9
GUT tests — rather than asserting a shape someone liked: the 7° R&R taper, the 20° conical section closing on
the 90.00 in heat-shield base, the 2° shield cone, the 10° adapter cone, the
1.70 in step, and the 135.53 in envelope. A typo in a station fails there
rather than in Blender.

The re-entry module resolves as nose tip → 7° R&R cone → cylindrical RCS
section (which independently matches the museum object's 39½ × 25½ in) → 20°
conical section → heat shield. The adapter is one 10° cone, with the
retrograde/equipment boundary at Z68.44 carried as a marker on that cone
rather than as a change of slope.

- [x] Model to datum: profile is in body-frame metres, `DATUM_ROOT` at the origin
- [x] Section datums: `DATUM_HEATSHIELD_BASE`, `DATUM_ADAPTER_FWD`, `DATUM_ADAPTER_AFT`
- [x] Watertight, outward-wound surface, verified by edge parity and signed volume
- [x] Visible in-engine now: `GeminiExterior.build_node()` revolves the same
      profile into an `ArrayMesh` at runtime, so the envelope can be looked at
      before any Blender assembly exists
- [ ] Run `blender -b --factory-startup --python tools/blender/build_oml.py -- --asset-id GEO_REENTRY_MODULE` (needs Blender; not available in the agent sandbox)
- [ ] Export through `tools/blender/export_m5a_glb.py`
- [ ] ~100k tri budget for the exterior — at the default 96 segments the envelope
      is a few thousand triangles, leaving the budget for shingles, hatches,
      thruster ports and the RCS/retro detail this pass does not model
- [ ] Overlay-validate against the 52-00103 envelope transcription

What this pass deliberately does not include: hatches, windows, thruster
ports, shingle relief, the retro-rocket faces, or anything on the 52-00005
early baseline. It is the envelope, and it is source-backed to the inch.

### PBR_BERYLLIUM_SHINGLE and PBR_RENE41_CONICAL
Rescoped 2026-09-10 from `PBR_BARE_ALUMINUM`, which was named for a material
the spacecraft does not use. The museum record lists the cylindrical section
and skin as beryllium and nickel alloy, and the conical section as Rene 41, so
they are two exterior materials and are tracked separately. Both cite the
ingested photo and museum packages, so both are unblocked.

- [ ] `PBR_BERYLLIUM_SHINGLE` → the six steps, under `art/materials/beryllium_shingle/`
- [ ] `PBR_RENE41_CONICAL` → the six steps, under `art/materials/rene41_conical/`
- [ ] Expect them to read differently: shingled beryllium against a smoother
      nickel-steel cone, both weathered by re-entry in the recovered article

## Acquisition: two documents clear all ten blocked targets

Recorded 2026-09-10 in `reference/incoming/m5a_visual_source_acquisition.json`,
which carries the exact ingest commands and the file fingerprint.

- **NASA TN D-4031**, *Development and Qualification of Gemini Escape System*,
  June 1967 (NTRS 19670019706) materialises **SEAT**, and with it five targets.
  Public and downloadable; this is a straightforward fetch.
- **SEDR 300 Volume I** materialises **both FAM and FAM-PANEL**, because
  FAM-PANEL is a section of that manual (Fig 3-5 sheets 3 and 4, pp. 3-23 and
  3-24) rather than a separate document. That clears the other five.

So FAM/FAM-PANEL is not an acquisition problem at all. The file is already
identified, fingerprinted and staged; what is missing is the same rights call
already recorded for the museum material. **That is an owner decision, not
work.**

## Blocked on acquiring SEAT

Weber ejection-seat documentation. Unblocks four targets and one geometry.
Source located: NASA TN D-4031 (see above).

- [ ] Acquire and ingest via `tools/ingest_reference.py`
- [ ] `PBR_SEAT_COVERING` → author, measure, deliver
- [ ] `PBR_RESTRAINT_WEBBING` → author, measure, deliver
- [ ] `GEO_SEATS` → model to datum, export, overlay-validate
- [ ] `SOFT_SEAT_CUSHIONS` → needs `GEO_SEATS` **and** `PBR_SEAT_COVERING` runtime_ready first
- [ ] `SOFT_RESTRAINTS` → needs `GEO_SEATS` **and** `PBR_RESTRAINT_WEBBING` runtime_ready first

Soft goods are last in that chain by construction; the validator refuses them
before their owner and materials land. Their shape stays provisional and must
not be baked into master datums.

## Blocked on acquiring FAM-PANEL

SEDR 300 displays-and-controls figures. Currently staged under
`reference/incoming/` pending rights review, which is not a citable package.

- [ ] Resolve rights, then ingest properly so `reference/FAM-PANEL/SOURCE.txt` exists
- [ ] `GEO_PANELS` → model, ~400k tri budget shared with controls
- [ ] `GEO_CONTROLS_LIBRARY` → model repeated prefabs once, instance them
- [ ] `GEO_INSTRUMENTS_LIBRARY` → needles and mechanical parts as real geometry, not texture

Panel *placement* is a separate blocker: the figures give identity and
topology, not installation coordinates. Metric panel planes still wait on
Report 8635 or an equivalent dimensioned drawing, so model the panels to
their own geometry and expect to reposition them.

## Blocked on acquiring FAM

SEDR 300 familiarization manual.

- [ ] Acquire and ingest
- [ ] `GEO_CABIN_STRUCTURE` → ~150k tri budget
- [ ] `GEO_PROPS` → also cites the photo set

## Observed gap, not yet a target

The museum record names four exterior and structural materials: beryllium
alloy on the cylindrical section, Rene 41 on the cone, titanium structure, and
a **silicone-elastomer heat shield**. The first two are now tracked. The heat
shield is a large, visually distinctive surface with no material target at
all, and it is the one surface a player sees on the recovered article and
during re-entry.

- [ ] Decide whether the heat shield needs its own PBR set (its fallback colour now follows the flown disc; see "Exterior photo check"), or is carried by
      the re-entry visual effects already in `cabin_presentation.gd`

## Exterior photo check (2026-09-27)

Owner photos of the flown S/C 4 at NASM (reference/NASM/NASM-GT4-OWNER-01..08.jpg: full heat-shield disc, heat-shield
plugs close-up, three side views, the nose end, and the painted flag), checked
against the runtime exterior (`GeminiExterior.build_node()`) and its materials.
Scale where used: the 90.00 in heat-shield base (228.6 cm in the object
record). The side views are oblique, so only proportions near the image centre
and features' presence and orientation are read from them.

Fixed:

- [x] Corrugation direction. The flown cone's beads run fore and aft, along
      the cone's generatrix, in rows broken by circumferential lap joints (all
      three side views). The runtime section meshes had no UVs, normals or
      tangents, so the delivered Rene 41 normal map had no defined direction
      and rendered as a flat sample. `build_section_mesh()` now revolves each
      section with analytic outward normals, tangents and UVs: U runs around
      the body (angle x the section's mean radius, so constant U is a
      meridian), V along the profile's slant length. The map's ridges run along
      +V (`tools/corrugation.py`), so they now run fore and aft at the map's
      38.1 mm pitch at the section's mean radius; the lap joints run around
      the body. The closure-tested `build_mesh()` is unchanged.
      `test_gemini_exterior.gd` checks the U / V orientation and the normals.
- [x] Heat-shield colour. The flown shield is pale grey with dark radial
      char streaks (full-disc photo and NASM2022-02298), not the dark 0.16
      charred guess. `heat_shield` now uses the disc's median, sRGB
      0.52 / 0.56 / 0.60 under museum lighting, still `estimated`.

Not modelled, so nothing to correct yet (open items for the exterior pass):

- [ ] "UNITED STATES" lettering: white block capitals painted on the cone
      below the hatch windows, near the heat-shield end, the two words in
      adjacent columns with the letters running along the body axis (side
      views). Size and exact roll angle are not measured: the side views are
      oblique and the cone foreshortens them.
- [ ] The flag: painted on the cone next to the lettering, toward the
      heat-shield end, with its stripes perpendicular to the body axis in the
      side views; roughly one bead course long, very approximately 0.2-0.3 m
      [estimated] against the 90 in base.
      **Orientation: owner decision (2026-09-28).** Use
      `NASM-GT4-OWNER-05` as the reference orientation: in that view the
      canton (stars) is at the upper right. Model the flag as it appears
      there. The two side views, 04 and 07, put the canton in opposite
      corners (one is probably mirrored or taken from a rolled cradle), so
      they cannot settle it. The owner said "just pick one" and chose 05
      because it is the close-up, where the canton, the stripes and the
      beads around them are unambiguous. This supersedes the earlier
      "stars upper left as painted" note. When transferring it to body axes,
      note that 05 is a portrait close-up: the beads, which run fore and aft,
      are vertical in it, and the stripes run parallel to them. Not modelled
      yet.
- [ ] Hatch outlines and windows, the red-orange sealant / trim at the hatch
      sills and around the cone's forward edge, the RCS thruster ports and
      the R&R / RCS section fittings (nose-end photo), and the heat-shield
      plug pattern: a vertical line of round plugs through the centre with
      an elongated plug at its upper end, a shorter crossing row, and a few
      scattered plugs (full-disc and plug photos).

Owner decisions (2026-09-28):

- [x] Exterior finish. The owner chose to switch the cone and the RCS
      section from bright metal to the dark, oxidised finish the flown
      article shows. The retro section belongs to the adapter, which the
      displayed article does not have, so it keeps its neutral unsourced
      placeholder. Values are `[estimated]`, measured off
      `NASM-GT4-OWNER-02`, `-04` and `-07`: the per-channel sRGB median over
      side-lit mid-body boxes, clear of the lettering, the flag, the hatch
      doors and the cradle, pooled over the three photos
      (each `MEASUREMENT.json` records the method,
      `srgb_median_owner_photos_v1`, with the boxes and per-photo medians).
      Under 0.2% of the sampled pixels have a clipped channel. This is
      unlike the bright studio view NASM2022-02298 that blocked the
      eyedropper method above.

      | Target | sRGB median | Linear | p10 to p90 (weathering) | Roughness | Metallic |
      |---|---|---|---|---|---|
      | `PBR_RENE41_CONICAL` (cone) | 81 / 72 / 65 | 0.082 / 0.065 / 0.053 | 46 / 40 / 33 to 131 / 119 / 110 | 0.70 | 0.30 |
      | `PBR_BERYLLIUM_SHINGLE` (RCS section) | 88 / 77 / 72 | 0.098 / 0.074 / 0.065 | 64 / 55 / 50 to 168 / 154 / 148 | 0.60 | 0.40 |

      Per-photo medians, cone: 73 / 67 / 61 (02), 95 / 83 / 75 (04),
      70 / 62 / 54 (07). RCS: 118 / 106 / 101, 75 / 64 / 59, 92 / 82 / 76.
      Roughness and metallic are estimated from the highlights. On the cone
      they are broad and soft, and the dark faces reflect nothing of the
      hangar: a rough oxide scale. The highlights stay neutral, which reads as
      a thin oxide over metal, hence partly metallic. The RCS sheet is flat
      and a little glossier. The maps were rebuilt with
      `tools/make_material_maps.py` (same seed and corrugation spec). The
      Rene 41 normal map, oriented in #191, is byte-identical, so only the
      base colour and roughness maps changed. The runtime fallbacks in
      `CabinMaterials` carry the same values; both roles are now tagged
      `estimated`. `citation_pending` stays true because no published
      reflectance is cited for the oxidised finish.
- [ ] The displayed article has no R&R section (jettisoned in flight); the
      model keeps it, as flown before drogue deployment. The RCS section's
      38.66 in drawing diameter against the object record's approximate
      39.5 in is unchanged.

## Budgets and validation

Planning budgets from ART_PIPELINE §8, not hard limits:

| Asset | LOD0 |
|---|---:|
| Cabin structure | ~150k tris |
| Panels and controls | ~400k tris |
| Seats and crew-adjacent hardware | ~120k tris |
| Exterior spacecraft | ~100k tris |

Every geometry target additionally needs, before `runtime_ready`:

- [ ] A `DATUM_ROOT` Empty at the documented origin
- [ ] Scene units metric at scale 1.0, all transforms applied
- [ ] Provenance recorded under `art/provenance/`
- [ ] Maturity advanced through `datum-aligned` → `source-modelled` → `overlay-validated`
- [ ] Seat-view render compared against the ingested photographs
- [ ] Frame time checked on the headset, not just in CI

The CI seat-view artifact makes the visual result reviewable on every pull
request, so land geometry in small pieces and look at the render.

## Presentation stand-ins (estimated, not M5A rows)

These live in `scenes/cabin/cabin_blockout.gd` so the seat-view is not empty
while FAM / FAM-PANEL / SEAT authoring is blocked. They do **not** promote
`GEO_PROPS`, `GEO_SEATS`, or any PBR row. Sizes are estimated presentation.

Seat-adjacent (done on PR #79):

- [x] Panel lips and 8 mm lettering
- [x] Gauge ticks / glass / numerals; FDAI case furniture
- [x] Seat cushions, webbing, buckle, stirrups
- [x] Headrest, armrests, arm-restraint loop
- [x] O2 hose + comm line + coupler
- [x] Attitude pistol grips
- [x] Centerline stowage bay + straps
- [x] Flood cans L/R + overhead
- [x] Hatch window frame + fastener ring
- [x] Maneuver T-handle
- [x] Outboard map cases
- [x] Periscope shroud
- [x] Pedestal flight-plan clip
- [x] Event-timer case / knobs
- [x] Overhead rear-view slab
- [x] Cabin props: food box, waste can, water gun, mic boom, helmet bag, camera can

Still not a stand-in and still blocked on the real pipeline:

- `GEO_CABIN_STRUCTURE`, `GEO_PANELS`, `GEO_CONTROLS_LIBRARY`, `GEO_INSTRUMENTS_LIBRARY`, `GEO_PROPS`
- `GEO_SEATS` / `SOFT_*` (need Blender + measured PBR)
- Heat-shield PBR decision
