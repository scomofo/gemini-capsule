# Gemini Archival Audio Retrieval and Synchronization

This document defines how historical Gemini mission audio is discovered, verified, time-aligned, ingested, and used by the simulator. The goal is to make CAPCOM/comms playback reproducible and source-traceable rather than a set of manually trimmed clips.

It complements `REFERENCE_POLICY.md`, `MISSION_PROCEDURE_TESTING.md`, and the mission-event architecture.

## 1. Evidence hierarchy for mission audio

Use audio sources by role rather than treating every recording as interchangeable.

### A. NASA/JSC vault transfers — continuous source audio

Primary public Gemini IV source:

- Internet Archive item `Gemini4`: https://archive.org/details/Gemini4

The item is attributed to NASA and states that files are named for the original historical audio reel numbers in the NASA historical audio vault. It contains long-form PAO/air-to-ground reel transfers and identifies mission-time windows for many reels. It also includes a Gemini IV air-to-ground file (`704-AAB.wav`) with an explicit GMT window and WWV on the second track.

Use these files when:

- continuous ambient context matters;
- a pass extends beyond a curated tracking-station clip;
- we need source-quality/lossless audio;
- we need to reconstruct PAO plus air-to-ground chronology.

Prefer FLAC/WAV over lossy derivatives for archival ingestion and processing.

### B. Carnarvon/Honeysuckle Creek — pass-indexed Gemini IV air-to-ground

Primary page:

- https://honeysucklecreek.net/other_stations/carnarvon/GT4_audio.html

The Carnarvon archive identifies individual Gemini IV passes by starting Ground Elapsed Time (GET), duration, and physical-page reference in the official air-to-ground transcript. For example, File 1 begins at `000:43:41` GET and references transcript page 6.

Use these files when:

- a precise mission pass is needed quickly;
- a clip must be aligned to transcript text without first decoding a long reel;
- tracking-station acquisition/loss-of-signal behavior matters;
- validating the simulator's station-coverage/voice-event model.

These files have been edited to remove/reduce silence between passes, so they must not be assumed to preserve absolute reel timing outside the stated pass start GET.

### C. NASA technical transcripts — canonical textual timing spine

NASA transcript collection:

- https://www.nasa.gov/history/mission-transcripts-mercury-gemini-and-apollo/

For Gemini IV:

- `GT04_TEC.PDF` — Composite Air-to-Ground and Onboard Voice Tape Transcription, 398 pages;
- `GT04_PAO.PDF` — PAO Mission Commentary Transcript, 447 pages.

The `_TEC` transcript is the canonical source for dialogue/event indexing because it combines recorded air-to-ground and onboard voice material and is mission-time ordered.

Use `_PAO` when the historical public-commentary layer itself is being simulated or when a vault reel contains PAO commentary intermixed with air-to-ground traffic.

Do not substitute PAO timing for technical air-to-ground timing when both exist.

### D. Fearless Steps / CRSS — multi-channel synchronization reference

CRSS/UT Dallas publications document a 30-track SoundScriber digitization system used to recover NASA mission-control audio, including Gemini VIII. The digitization uses a custom 30-track read head, 44.1-kHz lossless audio and IRIG timecode on channel 1 to keep mission-control loops synchronized.

This corpus is most useful to this project as:

- a future Gemini VIII source;
- a reference architecture for multi-loop synchronization;
- evidence that console-loop playback should carry explicit channel/time metadata rather than be flattened into one file.

Do not assume Gemini IV has equivalent publicly available 30-channel data merely because Gemini VIII does.

### E. NARA Record Group 255 — archival master / fallback retrieval

NARA confirms Record Group 255 contains NASA moving-image and sound records. Its `255-PAO` / mission-activity sound series includes manned-spaceflight air-to-ground material. NARA also lists `Source Files on Project Gemini, 1961–1974` among Gemini-related holdings.

Use NARA when:

- a JSC/public digital file is missing, damaged or ambiguously cataloged;
- original master provenance must be established;
- associated flight logs/finding aids are needed;
- a formal reformatting request is justified.

Public catalog availability varies; absence of a digital file is not evidence that the source does not exist.

## 2. Time systems

Every ingested audio segment must identify its time basis explicitly.

Supported time bases:

- `GET` / `MET` — mission elapsed time from liftoff;
- `UTC` / historical `GMT` — absolute civil/network time;
- `IRIG` — decoded recorder timecode;
- `reel_offset` — seconds from start of a physical/digital reel;
- `pass_offset` — seconds from a curated tracking-station pass file.

Never store a bare timestamp such as `04:23:01` without its basis.

### Gemini IV liftoff epoch

Use the project's source-backed Gemini IV liftoff epoch as the conversion anchor. Where a historical catalog gives rounded GMT while the mission profile gives a more precise liftoff time, preserve both and record which one was used for alignment.

General conversion:

```text
GET_seconds = UTC_audio_seconds - UTC_liftoff_seconds
UTC_audio = UTC_liftoff + GET
```

For recordings crossing midnight, date is part of the timestamp. Do not subtract time-of-day alone.

## 3. Audio cue data contract

Historical mission audio should be indexed in structured data instead of being hard-coded into scripts.

Recommended file:

`assets/data/missions/gemini_4/audio_cues.csv`

Recommended columns:

```text
id,
mission,
source_id,
source_locator,
source_file,
source_channel,
time_basis,
start_time,
end_time,
start_get_s,
end_get_s,
transcript_id,
transcript_page,
transcript_locator,
speaker,
station,
loop,
event_tag,
priority,
playback_policy,
confidence,
notes
```

### Field rules

- `source_id`: reference/provenance ID, not a URL-only free string.
- `source_locator`: reel number / pass file / item ID.
- `source_file`: local ingested asset path or external archival filename.
- `source_channel`: `air_ground`, `PAO`, `CAPCOM`, `FD`, `GNC`, `EECOM`, etc.; blank only when genuinely unknown.
- `time_basis`: one of `GET`, `UTC`, `IRIG`, `reel_offset`, `pass_offset`.
- `start_get_s` / `end_get_s`: normalized mission-time values used at runtime.
- `transcript_locator`: exact GET line/range if available; page alone is not sufficient for final validation.
- `station`: e.g. `CRO`, `HAW`, `TEX`, `HOUSTON`; use `UNKNOWN` if unresolved.
- `loop`: operational circuit identity where known.
- `priority`: controls overlap handling, not historical importance.
- `playback_policy`: `historical`, `ambient`, `optional`, `tutorial`, or `never_runtime`.
- `confidence`: evidence confidence for the timing/alignment, not audio quality.

## 4. Synchronization workflow

### Case A — Carnarvon pass file

1. take start GET from the archive page/filename;
2. verify the first intelligible exchange against `GT04_TEC`;
3. record transcript page and exact GET line;
4. inspect the end of the file for silence edits or truncated loss-of-signal;
5. normalize to `start_get_s` / `end_get_s`;
6. keep the original MP3 unchanged as source material; derive a runtime asset separately.

### Case B — JSC vault reel with mission-time window

1. identify reel number and catalog description;
2. read any MET/GMT window given by the archive metadata;
3. if GMT/UTC, convert using the mission liftoff epoch;
4. find at least two transcript anchors near opposite ends of the segment;
5. estimate/measure reel drift if anchors disagree;
6. store a time-warp model only when drift is measurable and repeatable;
7. extract runtime clips from the lossless master, never from an MP3 derivative when lossless is available.

### Case C — timecode channel (IRIG)

1. decode IRIG into absolute time;
2. preserve raw decoded time plus confidence/error information;
3. convert to mission GET;
4. use the timecode as the primary alignment source and transcript as content verification;
5. never destructively resample channels independently after synchronization unless shared sample-clock alignment is preserved.

## 5. Alignment quality levels

| Level | Requirement | Allowed use |
|---|---|---|
| A | decoded absolute time/IRIG or multiple transcript anchors with measured drift | historical event playback, automated timing tests |
| B | explicit pass/file GET plus transcript confirmation | historical mission playback |
| C | reel/MET window plus one transcript anchor | ambient or broad-phase playback |
| D | approximate event identification only | research/reference; not runtime historical cue |

A clip's words may be authentic while its timing remains confidence C/D. Treat content authenticity and temporal alignment as separate properties.

## 6. Gemini IV high-value cue seed set

The Carnarvon archive provides immediate timing anchors suitable for an initial manifest:

| Cue | Start GET | Source role | Event |
|---|---:|---|---|
| CRO rev 1 | 000:43:41 | direct pass audio | early orbit / orbital parameters |
| CRO rev 2 | 002:24:22 | direct pass audio | EVA schedule/status |
| CRO rev 3 | 003:57:34 | direct pass audio | GO for EVA |
| EVA network segment | 004:23:01 | network/pass audio | EVA communications |
| CRO post-EVA | 005:31:50 | direct pass audio | post-EVA operations |
| CRO systems | 046:38:18 | direct pass audio | helium/temp/propellant data requests |
| CRO experiments | 067:10:25 | direct pass audio | experiment procedures |
| CRO computer/re-entry discussion | 076:34:10 | direct pass audio | computer issue / re-entry implications |
| CRO pre-reentry | 097:00:09 | direct pass audio | retro/re-entry updates |

These should be treated as **seed locators**. Exact cue boundaries/speakers still require transcript-level indexing before runtime historical playback.

## 7. Runtime comms model

Historical audio must not simply fire when GET enters a clip window.

A cue can require:

- mission phase;
- station coverage / acquisition-of-signal;
- correct spacecraft radio state;
- correct loop/channel selection;
- optional procedure-state prerequisite;
- no higher-priority overlapping cue.

Runtime path:

```text
Mission GET
 -> network/station coverage
 -> comms system powered/tuned state
 -> audio cue index query
 -> playback scheduler
 -> radio filtering / squelch / gain
 -> AudioStreamPlayer
```

The archival file is presentation content. Mission/network/comms state remains simulation truth.

## 8. Dropout and coverage handling

Do not manufacture continuous Houston contact for Gemini IV.

Where source and tracking geometry permit, reproduce:

- acquisition of signal (AOS);
- loss of signal (LOS);
- station-to-station handoff;
- weak/noisy pass edges;
- periods with no air-to-ground audio.

Curated Carnarvon files have silence removed/reduced between passes, so their absence of silence is not evidence of continuous communication.

## 9. Processing rules for runtime audio

Preserve an archival master and a derived runtime asset separately.

Allowed derived processing:

- mono/stereo routing as appropriate;
- normalization with documented gain;
- high/low-pass filtering to model spacecraft radio path;
- controlled noise/squelch treatment;
- trimming around a transcript-aligned cue;
- runtime-friendly lossless or high-quality compressed encoding.

Do not:

- overwrite the archival master;
- noise-reduce so aggressively that words/transients are altered;
- time-stretch without preserving the timing transform in metadata;
- splice exchanges from different passes and present them as a continuous historical exchange;
- synthesize missing dialogue without marking it as recreation.

## 10. Transcript-to-audio test strategy

Automated tests should validate metadata/timing rather than waveform semantics.

Examples:

- every `historical` cue has `start_get_s`, source locator and transcript locator;
- end > start;
- cue times fall inside the referenced source file/reel window;
- cues do not claim station contact outside computed coverage without an explicit network-relay explanation;
- every historical cue has a known speaker or `UNKNOWN`;
- no runtime historical cue is confidence D;
- duplicate cue IDs and impossible overlaps fail validation;
- mission checkpoints restore the same scheduled/played cue state deterministically.

Manual acceptance covers intelligibility, authenticity, radio feel and whether transitions sound natural.

## 11. Provenance manifest

Every ingested source file should record:

```text
archive/repository
item/series identifier
original filename/reel/pass
mission/date
time basis and catalog window
retrieval URL
date retrieved
format/sample rate/channels
checksum
licence/public-domain statement where known
transcript used for alignment
alignment method and confidence
processing applied to derived runtime asset
```

Internet Archive metadata currently labels the Gemini 4 item as NASA / Public Domain Mark 1.0; preserve the archive metadata snapshot with the asset rather than relying on memory.

## 12. Immediate Gemini IV implementation path

1. ingest `GT04_TEC.PDF` / `GT04_PAO.PDF` as reference documents;
2. create `audio_cues.csv` with the nine seed Carnarvon events above;
3. acquire the referenced Carnarvon MP3s and archive their checksums;
4. acquire the relevant lossless JSC vault reels for the same event windows;
5. align one event (recommended: pre-reentry at ~097 h) end-to-end against transcript and both audio sources;
6. implement comms scheduling against GET + station/radio state;
7. validate AOS/LOS rather than using continuous playback;
8. only then expand the historical cue library.

This keeps the audio system historically grounded while letting mission logic and network coverage remain independent, testable simulation components.