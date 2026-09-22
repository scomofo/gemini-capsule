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
| Historical comms | 26 scheduled passes, one promoted runtime recording (`GT4_CRO_28`) | More rights-cleared source bytes with reviewed alignment and per-clip provenance |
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

## Next archive candidate and limits

Carnarvon File 23 (`GT4_CRO_23`, published GET 076:34:10) remains the useful
computer/re-entry candidate already identified in the acquisition map. This pass's
curated reference clip was retrieved for inspection. The Internet Archive
[Gemini4 metadata](https://archive.org/metadata/Gemini4) identifies NASA as creator
and records Public Domain Mark 1.0. It lists reel 1322's FLAC master as
1,748,536,365 bytes, lasting 11,405.72 seconds. That master has not been acquired
or aligned in this pass. The curated site's redistribution review remains open.

A containing reel time window does not establish a clip offset. Do not promote
File 23 from filename timing alone, or record a listening review that did not
happen. The existing acquisition/derivation tools retain their provenance and
alignment requirements. Physical cabin dimensions still require the installation
sources described in `CABIN_CALIBRATION_20260922.md`. Headset testing remains
deferred to the user.
