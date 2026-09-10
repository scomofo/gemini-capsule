# Reference library

Binary references (drawings, manuals, photographs) live here under Git LFS,
one directory per source ID from `docs/REFERENCE_SOURCES.md`:

```text
reference/
  FAM/            SEDR 300 Familiarization Manual scans
    SOURCE.txt    URL, retrieval date, licence, checksums
  SEDR-DWG/
  NASA-IMG/
  ...
  incoming/       acquisition/transcription staging; not source evidence
  datum_sheet.md  Master dimensions (text, not LFS)
```

Rules:

- Only public-domain NASA/McDonnell material or original work.
- Every **materialized source directory** under `reference/` has a local
  `SOURCE.txt` recording the exact reviewed bytes. `reference/incoming/` is
  the sole staging exemption because its contents are not promoted source
  evidence yet.
- Never commit a reference you cannot cite.
- Do not silently replace an already-reviewed asset. If upstream bytes change,
  ingest them under a new asset ID so the old checksum remains auditable.

## Ingest a downloaded source

`tools/ingest_reference.py` takes an already-downloaded file. It does not fetch
from the network; the reviewer supplies the exact retrieval URL and licence.
The tool verifies the source ID is registered, copies the bytes, verifies the
copy, and writes SHA-256/SHA-512 plus retrieval metadata into `SOURCE.txt`.

Example for a NASA Gemini IV photograph:

```bash
python3 tools/ingest_reference.py ~/Downloads/S65-29642.jpg \
  --source-id NASA-IMG \
  --asset-id S65-29642 \
  --url 'https://images-assets.nasa.gov/<exact-original-url>' \
  --licence 'NASA public domain' \
  --notes 'Gemini IV cabin reference; retain original-resolution download.'
```

The result is `reference/NASA-IMG/S65-29642.jpg` plus an asset block in
`reference/NASA-IMG/SOURCE.txt`. Subsequent images from the same registered
source append new blocks without rewriting previous provenance.

CI runs `tests/python/test_reference_ingestion.py`, including a repository-wide
check that every materialized reference directory has its `SOURCE.txt`.
