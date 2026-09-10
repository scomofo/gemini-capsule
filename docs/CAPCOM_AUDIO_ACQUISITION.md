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

The licence argument is intentionally mandatory for curated ingestion.

## NASA/JSC master workflow

Where a cue has a mapped master:

```bash
python3 tools/acquire_capcom_audio.py \
  --cue GT4_CRO_28 --source nasa-master --ingest
```

The tool records the Internet Archive/NASA public-domain status through the
normal `ingest_reference.py` checksum manifest. Do not immediately point a
runtime cue at a whole reel. First verify transcript anchors, determine the
precise source offset/drift, and derive the runtime clip according to
`AUDIO_ARCHIVE_AND_SYNC.md`.

Mapped master windows currently exist only where the Internet Archive item
publishes a containing MET range that can be tied to an accepted cue. Missing
master mappings are explicit acquisition debt, not permission to guess a reel.

## Promotion boundary

`source_file` in `audio_cues.csv` is historical locator metadata and may be
filled before download. `asset_path` is different: it stays empty until local
runtime bytes have passed provenance checks and `promote_capcom_audio.py` has
promoted that exact cue.

That distinction is the M5A honesty gate: source discovery is progress, but it
is not runtime fidelity.
