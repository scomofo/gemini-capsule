# Priority 5 — cockpit assets and sound

Review date: 2026-09-22. Scope recovered from the original priority list:
finish seats/cushions/restraints, source remaining cabin/control geometry, and
expand historical comms and sampled cockpit audio. Cabin metric calibration is
related but remains a separate source-dependent acceptance gate.

Current follow-up: [estimated cockpit data delivery](ESTIMATED_COCKPIT_DATA.md)
completes working seat/soft-goods assets and procedural sound data using the
owner-authorized estimates. Seven material targets, four geometry targets and
both soft-goods targets are runtime-ready; confidence remains provisional where
documented. Sampled recordings and additional aligned archival passes remain
source-dependent. The review below records the earlier baseline.

## Earlier baseline before estimated delivery

The old M5A paragraph claiming no runtime-ready assets is stale. The current
manifest has 19 targets. These are manifest declarations, not new visual,
physical-material or headset acceptance results:

| Area | Current state | Remaining work |
| --- | --- | --- |
| Materials | Five targets declared runtime-ready; seat covering and webbing ready for authoring | Source/measurement records and authored seat/webbing material sets; declared readiness does not establish historical accuracy |
| Seats and soft goods | Runtime procedural shaped guards, crowned cushions, four continuous straps and adjusters already exist in `CabinSeatStructure` | Final seat asset and material-dependent cushion/restraint promotions; source-backed installation dimensions remain missing |
| Geometry | Re-entry, adapter and panel targets declared runtime-ready; seats ready for authoring | Cabin structure, control/instrument libraries and props remain source-blocked; panel and seat presentation remain provisional in metric accuracy |
| Historical comms | 26 scheduled passes, all 26 with runtime recordings: `GT4_CRO_17`, `GT4_CRO_23`, `GT4_CRO_28` derived from NASA/JSC reels; the other 23 exact copies of the Carnarvon passes (owner rights decision 2026-09-23) | Line-level alignment; revisit the Carnarvon recording rights caveat before public distribution |
| Sampled cockpit sounds | Foley/ambience rows remain source-blocked; runtime synthesis is available | Appropriate recordings, provenance and audition before replacing fallback sounds |

No new geometry, material or historical-audio row is promoted by the transport
fix. Existing photo-fit seats should not be rebuilt merely because a stale
roadmap calls them absent. Their contours and current material choices are not
measured cabin geometry or physically measured PBR values.

## Archival playback correction

The audio director previously ignored GET changes while the same cue was playing.
A checkpoint restored inside that pass could therefore leave dialogue at the old
position; pausing the simulation did not pause the recording.

- Pausing suspends the archival player. Resuming rejoins the current GET offset.
- A forward/backward seek within the same pass corrects playback when drift exceeds
  0.25 seconds. That tolerance is a presentation choice, not a historical
  alignment-accuracy claim. Ordinary 20 ms clock updates do not restart speech.
- At 10x/100x/1000x, archived speech is muted. Returning to 1x rejoins the pass at
  the current offset, with original pitch. No time stretching is introduced.
- Radio-off/unavailable cues, invalid offsets, missing replacements and offsets
  beyond the recording end stop the old speech.
- Metadata notifications coalesce into a deferred update, and the render update
  checks ongoing alignment. No simulation truth or checkpoint schema is changed.

The tests use a generated silent WAV fixture through a real AudioStreamPlayer
on the headless audio driver. They establish playback state, seeking, stopping
and pause/rate behavior; they do not constitute an audible or headset test.
The checkout contains an LFS pointer for the approved historical OGG, so the
fixture deliberately avoids treating pointer presence as decoded audio evidence.
The unrelated overload-test snapshot local now has an explicit Variant type;
this fixes a warnings-as-errors compilation failure exposed by the audio-focused
suite's script loading order.

## Reel-derived cues (2026-09-23)

NASA/JSC reels 1318 and 1322 (Internet Archive `Gemini4`, Public Domain Mark
1.0) were acquired and ingested with checksums in
`reference/JSC-AUDIO-GT04/SOURCE.txt`. Candidate offsets came from a
speech-band (300-3000 Hz) log-energy envelope cross-correlation of the
Carnarvon pass against the whole reel; the method recovers File 28's
human-accepted 296.35 s at 296.33 s. Each candidate was then checked in a
stereo A/B excerpt (Carnarvon left, reel right) and judged in sync by the owner
before derivation:

| Cue | Reel | Offset | Evidence |
|---|---|---|---|
| `GT4_CRO_17` | 1318 | 10166.3 s | five consecutive 60 s chunks agree within 10166.1-10166.6 s |
| `GT4_CRO_23` | 1322 | 7309.0 s | six of seven chunks agree within 7307.2-7309.2 s; ~2 s tape-speed drift across the pass, no time stretch |

Both are `pass_aligned` only. Provenance sidecars are in `art/audio/provenance/`.

Two mapped cues did **not** align. `GT4_CRO_22` has no consistent match in reel
1322 despite its published window covering the pass. `GT4_CRO_08`'s expected
position (~13,740 s) lies past the end of reel 1305 (11,630 s), so that reel was
not ingested. Both mappings are marked unverified in
`reference/gemini4_audio_acquisition.csv`.

The item's per-reel MET labels are unreliable (several reels are shorter than
their labelled window, and 1321/1322 share a start time), so both passes were
then searched against **every** Gemini4 PAO/air-to-ground reel, 1295-1330. The
search resampled the pass envelope over tape-speed factors 0.97-1.03 and
correlated it against each whole reel. On the known matches this scores z 20-33
(score 0.47-0.72); File 17 against the wrong reel scores z 6.5. For the two
unaligned passes every reel was at that noise level, and no two reels agreed:

| Cue | Best result in any reel |
|---|---|
| `GT4_CRO_08` | z 8.6 (reel 1311), score <= 0.18 |
| `GT4_CRO_22` | z 11.0 (reel 1323), score <= 0.13 |

These passes are most likely not on the NASA/JSC reels at all (one plausible
reason: not all Carnarvon traffic was patched to Houston live). The curated Carnarvon files
remain the only known source, and they wait on the rights review.

## Carnarvon exact copies (2026-09-23)

The owner's rights review
([`reference/OWNER_DECISION-20260923-carnarvon-audio-rights.md`](../reference/OWNER_DECISION-20260923-carnarvon-audio-rights.md))
treats the NASA air-to-ground content as a U.S. Government work in the public
domain. The 23 passes without a reel-derived clip were then ingested
(`reference/CRO-GT04/`, `reference/CRO-GT04-NET/`) and promoted byte for byte
with `tools/promote_capcom_audio.py` as runtime MP3s. That includes Files 08
and 22, which no NASA/JSC reel contains. Their timing is the published start GET
(`pass_aligned`); no line-level alignment is claimed. The decision records one
open caveat: any separate claim in the Carnarvon station recording itself was
not researched, and should be settled before public distribution.

A containing reel time window does not establish a clip offset. Do not promote
a cue from filename timing alone, or record a listening review that did not
happen. Physical cabin dimensions still require the installation
sources described in `CABIN_CALIBRATION_20260922.md`. Headset testing remains
deferred to the user.
