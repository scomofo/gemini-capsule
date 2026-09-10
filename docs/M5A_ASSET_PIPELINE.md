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
`runtime_ready` requires source/provenance records, authored masters, runtime
exports and ready dependencies. `release_ready` additionally requires the
ART_PIPELINE overlay, VR/readability and performance gates.

## 1. Measured PBR sets

The manifest reserves final sets for cabin painted metal, panel faces, bare
aluminium, window glass, seat covering and restraint webbing. Do **not** put
guessed colour/roughness values into the manifest. A PBR row cannot become
`runtime_ready` until its `MEASUREMENT.json` exists and records an explicit
measurement/capture method plus non-empty sample locators. The validator then
requires matching base-colour, roughness and normal maps for the authoring
master and runtime delivery and checks that the maps share one pixel size.

Period photographs may constrain appearance, but they do not become numeric
material measurements by implication.

## 2. Soft goods

Soft goods are sub-assets of major Blender assemblies rather than independent
free-floating scenes. The first explicit targets are seat cushions/covering and
restraint/harness webbing. Their rows point to `GEO_SEATS` and the measured
material sets they depend on, so they cannot be promoted independently.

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

## 4. CAPCOM archive ingestion

Raw historical audio first enters the citable reference library through the
parent tooling slice:

```bash
python3 tools/ingest_reference.py ~/Downloads/28_GT4_097-00-09.mp3 \
  --source-id CRO-GT04 \
  --asset-id GT4_CRO_28_SOURCE \
  --url "<retrieval URL>" \
  --licence "<rights/public-domain note>" \
  --stored-name 28_GT4_097-00-09.mp3
```

After the exact bytes and checksum are recorded in
`reference/CRO-GT04/SOURCE.txt`, promote the pass into the runtime cue index:

```bash
python3 tools/promote_capcom_audio.py \
  GT4_CRO_28 reference/CRO-GT04/28_GT4_097-00-09.mp3
```

Promotion verifies the cue/source ID, verifies the source bytes against
`SOURCE.txt`, copies the exact audio into `assets/audio/comms/gemini_4/`, fills
that cue's `source_file` and `asset_path`, and refuses overwrite or silent byte
replacement. There is deliberately no hidden download or transcode step.

`HistoricalComms` publishes the runtime asset path and GET-derived offset.
`AudioDirector` starts an ingested archive recording at that offset when the
powered UHF makes the cue audible. Without a promoted file, the existing
placeholder path remains.

## 5. Blender geometry

The eight major `.blend` assemblies remain the ART_PIPELINE contract:

```text
reentry_module.blend
adapter.blend
cabin_structure.blend
panels.blend
seats.blend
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

This export gate does not promote geometry confidence. Drawing overlay,
seat-view, reach/readability, headset and performance evidence still control
ART_PIPELINE maturity.

## Production order

1. Acquire and ingest the source package needed by the target asset.
2. Capture material measurements and foley masters while provenance is fresh.
3. Build datum-aligned cabin/panel/seat assemblies in Blender.
4. Export GLBs with the versioned Blender gate.
5. Promote sampled audio and historical CAPCOM files.
6. Run `validate_asset_pipeline.py`.
7. Perform drawing/seat-view QA, then headset readability/audio QA.
8. Promote only reviewed rows to `release_ready`.

The boundary is unchanged: no final-looking material, soft good, recording or
mesh silently upgrades historical confidence.
