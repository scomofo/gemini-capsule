# Owner decision 2026-09-23 — Carnarvon pass audio rights

The owner's rights review of the curated Gemini IV Carnarvon pass recordings
(`CRO-GT04`, published by honeysucklecreek.net), in their words:

> NASA / U.S. Government Audio: Official NASA communications, air-to-ground
> transmissions, and flight director loops recorded during Apollo missions are
> generally works of the U.S. Federal Government and sit in the public domain.

The owner applies the same basis to these Gemini IV air-to-ground passes. The
acquisition tool records it as each file's licence:

`Owner rights review 2026-09-23; NASA air-to-ground communications treated as a U.S. Government work in the public domain; Carnarvon recording as published by honeysucklecreek.net`

## Scope

- Covers the 23 curated passes in `reference/gemini4_audio_acquisition.csv`
  that had no runtime clip. They are promoted byte for byte with
  `tools/promote_capcom_audio.py`, with no transcoding and no time alignment
  beyond each file's published start GET.
- Files 17, 23 and 28 keep their NASA/JSC reel-derived clips. Those have a
  separate Public Domain Mark provenance.

## Recorded caveat

These recordings were made at the Carnarvon tracking station, which Australian
staff operated for NASA's network. Honeysuckle Creek publishes them without a
licence statement. The owner's determination covers the NASA air-to-ground
content. Any separate claim in the station recording itself has not been
researched. Revisit that question before any public distribution. The sources
are not listed in `RESTRICTED.md` because the owner classifies them as public
domain.
