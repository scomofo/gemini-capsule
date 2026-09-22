# M5A asset pipeline

M5A is now bounded as a production-asset problem. Simulation truth and the
placeholder presentation code remain usable while the real assets are acquired,
measured, authored and reviewed.

The machine-readable contract is `assets/data/art/m5a_asset_manifest.json`.
Run:

```bash
python3 tools/validate_asset_pipeline.py
python3 tools/validate_asset_pipeline.py --json
```

A green validator means **the pipeline is internally consistent**. It does not
mean M5A is visually or acoustically complete. Rows in `blocked_source`,
`ready_for_authoring`, or `authoring` are still open work.

## Promotion states

`blocked_source` -> `ready_for_authoring` -> `authoring` -> `runtime_ready` ->
`release_ready`

If a source datum changes, regress the affected asset and re-run its QA.
`runtime_ready` requires provenance records, reproducible authoring inputs, runtime
exports and ready dependencies. User-authorized estimated working delivery is
allowed when its assumptions and confidence remain explicit; it does not graduate
historical accuracy. `release_ready` additionally requires the
ART_PIPELINE overlay, VR/readability and performance gates.

## 1. PBR sets and working estimates

The manifest reserves sets for cabin painted metal, panel faces, beryllium,
Rene 41, window glass, seat covering and restraint webbing. Record estimated
colour/roughness values with their method, assumptions and confidence; do not
label them physical measurements. A PBR row cannot become
`runtime_ready` until its `MEASUREMENT.json` exists and records an explicit
measurement/capture method plus non-empty sample locators. The validator then
requires matching base-colour, roughness and normal maps for the authoring
master and runtime delivery and checks that the maps share one pixel size.

Period photographs may constrain appearance, but they do not become numeric
material measurements by implication.

## 2. Soft goods

Soft goods are sub-assets of major Blender or native Godot assemblies. The first explicit targets are seat cushions/covering and
restraint/harness webbing. Their rows point to `GEO_SEATS` and the measured
material sets they depend on, so they cannot be promoted independently. The seat
assembly and both soft-goods rows now have estimated runtime delivery at blockout
maturity; see `ESTIMATED_COCKPIT_DATA.md`.

Do not bake padding thickness, seam placement, webbing width or deformation
into master datums unless the applicable source supports it. Photographic shape
work stays documented as photo-fit/provisional.

## 3. Sampled foley and ambience

`assets/data/presentation/audio_assets.json` is the runtime audio registry.
`AudioDirector` keeps synthesis as a fallback; a row replaces the fallback only
after its state is `runtime_ready` or `release_ready` and the runtime resource
exists.

Reserved runtime keys are the mechanical one-shots (`click`, `breaker`,
`rotary`, `button`), structural/mission sounds (`thump`, `retro`, `shock`,
`splash`), radio `squelch`, and continuous `rumble`, `fan`, `breath`. `quindar`
is deliberately `synthetic_allowed`; the generated 2525 Hz tone can remain a
signal generator unless a cited recording is intentionally adopted.

Source masters are 48 kHz PCM WAV by pipeline convention. Runtime delivery may
be compressed under `assets/audio/` after listening/loop QA. The validator
checks WAV sample-rate/channel constraints once a row is promoted.

Each registry key also has a `fallback_recipe` consumed by `AudioDirector`.
These user-approved procedural estimates provide complete working sound data.
Recording acquisition status stays separate: synthesis does not satisfy a
sampled-recording row or a historical CAPCOM cue.

## 4. CAPCOM archive ingestion

Historical-audio acquisition is driven by
`reference/gemini4_audio_acquisition.csv` and
`tools/acquire_capcom_audio.py`. The acquisition map contains every scheduled
Gemini IV cue's exact published Carnarvon/Honeysuckle filename and URL, while
explicitly mapped NASA/JSC lossless reel masters are kept as a separate source
role.

The cue row separates **timing evidence** from **playback-byte provenance**:

```text
source_ref / source_file
    published timing/alignment locator

audio_source_ref / audio_source_file
    ingested source bytes used for runtime playback

derivation_manifest
    required when runtime bytes are transformed from another archival master

asset_path
    runtime resource; empty until promotion succeeds
```

### Curated direct-pass path

A curated pass is first downloaded only into the non-authoritative staging
area. Because the Honeysuckle page does not state a redistribution licence, the
tool will not invent one:

```bash
python3 tools/acquire_capcom_audio.py \
  --cue GT4_CRO_28 --source curated
```

Only after its rights status is actually reviewed may it be ingested with an
explicit licence statement. A reviewed pass can then be promoted byte-for-byte:

```bash
python3 tools/promote_capcom_audio.py \
  GT4_CRO_28 reference/CRO-GT04/28_GT4_097-00-09.mp3
```

The direct promoter verifies `SOURCE.txt`, requires the audio source to be the
same published timing-source file, copies the exact bytes without transcoding,
and records `audio_source_ref` / `audio_source_file`. It does not rewrite the
timing locator. Runtime and source SHA-256 must remain identical.

### NASA/JSC archival-master path

The Internet Archive `Gemini4` item is attributed to NASA and marked Public
Domain Mark 1.0. Where the acquisition map gives an explicit containing reel,
the lossless master can be ingested directly into the reference library:

```bash
python3 tools/acquire_capcom_audio.py \
  --cue GT4_CRO_28 --source nasa-master --ingest
```

For File 28 this maps to `JSC-AUDIO-GT04/1330.flac`, whose published MET window
is `096:56-100:14`. That rounded window is **not** sufficient to derive the
runtime offset. The actual recording must be listened to and matched to a
transcript anchor first.

After that review, derive the runtime clip with the source offset supplied
explicitly:

```bash
python3 tools/derive_capcom_clip.py \
  GT4_CRO_28 reference/JSC-AUDIO-GT04/1330.flac \
  --start-offset-s <verified-seconds> \
  --alignment pass_aligned \
  --anchor-note "<listening/transcript anchor>"
```

The derivative tool rejects an unmapped master, a source hash mismatch, a
negative offset, or an empty anchor. It writes a no-time-stretch OGG and
`art/audio/provenance/<cue>.json` with source/output hashes, source URL and MET
window, explicit offset/duration, alignment/anchor, and the exact ffmpeg
transform.

`validate_asset_pipeline.py` then accepts a CAPCOM runtime cue only in one of
two forms:

1. **direct** — runtime SHA-256 equals the ingested timing-source SHA-256;
2. **derived** — the sidecar reconciles timing locator, archival byte source,
   explicit transform, duration, anchor, source hash, runtime path and output
   hash.

`HistoricalComms` publishes the runtime asset path and GET-derived playback
offset. `AudioDirector` starts a promoted recording at that GET offset when the
powered UHF makes the cue audible. Without a promoted file, the existing
synthesized squelch/no-recording fallback remains.

See `docs/CAPCOM_AUDIO_ACQUISITION.md` and
`docs/AUDIO_ARCHIVE_AND_SYNC.md` for the detailed acquisition/alignment rules.

## 5. Geometry authoring

Blender-authored assemblies retain the ART_PIPELINE contract:

```text
reentry_module.blend
adapter.blend
cabin_structure.blend
panels.blend
controls_library.blend
instruments_library.blend
props.blend
```

Their expected `.glb` outputs and provenance paths live in the manifest. From
Blender 4.x:

```bash
blender -b art/panels.blend \
  --python tools/blender/export_m5a_glb.py -- \
  --asset-id GEO_PANELS
```

The exporter rejects a non-1-metre scene scale, missing required `DATUM_*`
markers, unapplied/negative scales, and excludes authoring-only `QA_`/`REF_`
objects. It exports glTF 2.0 GLB to the manifest path while preserving custom
properties/datum empties.

`godot_geometry` is the equivalent native authoring path: `generator_path`
replaces `blend_path`, with the same scale, datum, provenance and runtime GLB
requirements. `GEO_SEATS` is generated from current `CabinDatum`,
`CabinSeatStructure` and `CabinMaterials`:

```bash
godot --headless --xr-mode off --path . -s tools/export_seat_assets.gd
```

The exporter verifies the two installed seats and their datums, mesh bounds,
triangle geometry/winding and embedded texture presence after GLB reimport.
Native runtime retains triplanar materials; GLB uses estimated dominant-axis UVs
at the same tile scale. Visual equivalence across those material paths is unreviewed.

This export gate does not promote geometry confidence. Drawing overlay,
seat-view, reach/readability, headset and performance evidence still control
ART_PIPELINE maturity.

## Production order

1. Acquire and ingest the source package needed by the target asset.
2. Capture material measurements and foley masters while provenance is fresh.
3. Build datum-aligned assemblies in Blender or the registered native generator.
4. Export GLBs with the corresponding versioned export gate.
5. Promote sampled audio and historical CAPCOM files only through their
   provenance gates.
6. Run `validate_asset_pipeline.py`.
7. Perform drawing/seat-view QA, then headset readability/audio QA.
8. Promote only reviewed rows to `release_ready`.

The boundary is unchanged: no final-looking material, soft good, recording or
mesh silently upgrades historical confidence.
