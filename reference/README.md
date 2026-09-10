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

- Every **materialized source directory** under `reference/` has a local
  `SOURCE.txt` recording the exact reviewed bytes. `reference/incoming/` is
  the sole staging exemption because its contents are not promoted source
  evidence yet.
- Never commit a reference you cannot cite.
- Do not silently replace an already-reviewed asset. If upstream bytes change,
  ingest them under a new asset ID so the old checksum remains auditable.

## Rights tiers

Reference material falls into one of two tiers. The tier is decided by the
`Licence:` line the reviewer records for the asset, not by where the file
came from.

**Unrestricted.** Public-domain NASA or McDonnell-via-NASA material, CC0, or
original work. It may stay in the repository through public distribution and
may inform any deliverable.

**Restricted-reference.** Material whose rights holder imposes usage
conditions, such as museum or archive imagery marked "usage conditions
apply". Inside this private project it may be used **fully**: read a
dimension off it, identify a material, check a layout, and author textures
or geometry from it. What the tier controls is not what you may do with the
material, but what the project remembers about where a thing came from.

Conditions:

- the condition is recorded verbatim in the asset's `Licence:` line;
- the source ID is listed in [`RESTRICTED.md`](RESTRICTED.md) with its
  obligation and its permitted use;
- the repository stays private for as long as the bytes are present;
- **restriction is inherited.** An asset authored from restricted material —
  a base-colour map sampled from a photograph, geometry traced over one — is
  itself restricted, and is recorded in the register's derived-asset list.
  This is bookkeeping, not a brake: it exists so a future public release
  knows which files need rights resolved, rather than discovering it later.

A *measurement* is not a derivative. A number read off a photograph, with its
capture method recorded, is a fact and carries no restriction.

Before any public release the restricted sources and their derived assets are
resolved: rights cleared, replaced, or removed. `tests/python/test_reference_restrictions.py`
fails when a source directory carries a licence that is not plainly
unrestricted and is not registered, so a new ingest cannot quietly widen the
project's distribution obligations.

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
