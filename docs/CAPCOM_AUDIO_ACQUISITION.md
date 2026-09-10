# Gemini IV CAPCOM audio acquisition

This is the acquisition front end for the M5A historical-audio pipeline.
Runtime scheduling remains in `audio_cues.csv`; source URLs and archival-master
alternatives live in `reference/gemini4_audio_acquisition.csv`.

## Why there are two source roles

The Carnarvon/Honeysuckle Creek files are the best quick alignment sources:
the archive publishes a start GET, duration and transcript page for each pass.
The page says the per-pass audio is otherwise unaltered, while silence between
passes was removed or reduced. The page does **not** state a redistribution
licence, so acquisition treats these as `review_required` and will not invent
one.

The Internet Archive `Gemini4` item is attributed to NASA and marked Public
Domain Mark 1.0. Its NASA/JSC vault reels are therefore the preferred archival
master when an explicit reel/MET window is mapped. They are much larger and
still require transcript/listening alignment before a runtime derivative is
made.

The cue schema deliberately separates those roles:

- `source_ref` / `source_file`: published timing/alignment locator;
- `audio_source_ref` / `audio_source_file`: provenance of the bytes played;
- `derivation_manifest`: exact transform when the two sources differ;
- `asset_path`: runtime resource, empty until promotion succeeds.

## Inspect a plan without network traffic

```bash
python3 tools/acquire_capcom_audio.py \
  --cue GT4_CRO_28 --source curated --dry-run

python3 tools/acquire_capcom_audio.py \
  --cue GT4_CRO_28 --source nasa-master --dry-run
```

For File 28 the map resolves the curated pass to
`28_GT4_097-00-09.mp3` and the public-domain NASA/JSC master to `1330.flac`,
whose published MET window is `096:56-100:14`.

That window is a **locator, not a clip offset**. Do not subtract its rounded
start from 097:00:09 and silently promote the resulting estimate. The exact
source offset requires listening/transcript alignment.

## Curated-pass workflow

Download to the non-authoritative staging area for listening/rights review:

```bash
python3 tools/acquire_capcom_audio.py \
  --cue GT4_CRO_28 --source curated
```

This stops at `reference/incoming/audio/...`. It is not citable and cannot make
the runtime cue asset-ready.

Only after the redistribution/use status has actually been reviewed may the
same source be ingested with an explicit statement:

```bash
python3 tools/acquire_capcom_audio.py \
  --cue GT4_CRO_28 --source curated \
  --ingest --licence "<reviewed rights statement>"
```

A reviewed curated pass can then use the exact-copy promoter:

```bash
python3 tools/promote_capcom_audio.py \
  GT4_CRO_28 reference/CRO-GT04/28_GT4_097-00-09.mp3
```

The promoter requires its bytes to be the cue's timing-source file, verifies
the `SOURCE.txt` hash, copies without transcoding, and records the audio-byte
provenance separately without rewriting the timing locator.

## NASA/JSC master workflow

Where a cue has a mapped master:

```bash
python3 tools/acquire_capcom_audio.py \
  --cue GT4_CRO_28 --source nasa-master --ingest
```

The acquisition tool records the Internet Archive/NASA public-domain status
through the normal `ingest_reference.py` checksum manifest. Do **not** point a
runtime cue at a whole reel and do not use `promote_capcom_audio.py` on a JSC
master whose cue timing came from Carnarvon.

First listen and verify a transcript anchor. Then derive the runtime clip with
the reviewed offset explicitly supplied:

```bash
python3 tools/derive_capcom_clip.py \
  GT4_CRO_28 reference/JSC-AUDIO-GT04/1330.flac \
  --start-offset-s <verified-seconds> \
  --alignment pass_aligned \
  --anchor-note "<what was matched, including transcript locator>"
```

`derive_capcom_clip.py` refuses an empty anchor, a negative offset, a master not
explicitly mapped to that cue, or source bytes that disagree with `SOURCE.txt`.
It derives an OGG without time stretching and writes
`art/audio/provenance/<cue>.json` containing:

- the unchanged Carnarvon timing locator;
- the NASA/JSC source file, URL and SHA-256;
- the published reel MET window;
- explicit source offset and cue duration;
- alignment level and human-reviewed anchor note;
- exact ffmpeg transform with `time_stretch=false`;
- runtime path and output SHA-256.

The M5A validator reconciles that sidecar against both source and runtime bytes.
A changed master, output, duration, path, or provenance field fails validation.

## Promotion boundary

Source discovery is progress, but it is not runtime fidelity. A row with no
`asset_path` may not carry audio-source or derivation provenance. A promoted row
must be one of two auditable forms:

1. **direct** — audio bytes are the timing-source bytes and runtime SHA-256 is
   identical to the ingested source;
2. **derived** — a separate archival master is allowed only with a complete
   derivation manifest whose hashes and transform validate.

This preserves the useful Carnarvon pass timing even when a NASA/JSC vault reel
is chosen as the distributable archival source.
