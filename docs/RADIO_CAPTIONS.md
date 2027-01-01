# Gemini IV radio captions

Enable **Subtitles** in the [Audio guide](EARTH_AND_MISSION_AUDIO.md) to
read selected exchanges in all 26 scheduled recordings and all nine action
clips. The archive includes long stretches without captions. The calls
describe the historical mission. Use the live checklist for your flight.

## Where to listen

The times below are minutes and seconds from the start of each **full
recording**, rounded down to the second. The page numbers refer to the
printed pages of NASA’s [*Composite Air-to-Ground and Onboard Voice Tape
Transcription of the GT-4 Mission*](https://www.nasa.gov/wp-content/uploads/2026/01/gt04-tec.pdf)
(August 31, 1965). A page can differ from the pass locator in
`audio_cues.csv`. For example, the post-EVA call in pass 04 appears on
pages 61–62.

| Recording | Listen from | Exchange | Pages |
| --- | --- | --- | --- |
| GT4_CRO_01 | 00:09 | Battery readouts and radiator check | 6 |
| GT4_CRO_02 | 00:26 | Umbilical hookup and the delayed EVA preparations | 20 |
| GT4_CRO_03 | 01:09 | Carnarvon clears the crew for EVA | 33–34 |
| GT4_NET_03A | 04:55 | Hawaii relays Houston’s GO to leave the spacecraft | 40–42 |
| GT4_NET_03A | 10:15 | The crew describes the handheld maneuvering unit during EVA | 45–47 |
| GT4_NET_03A | 21:45 | Photography and Houston’s call to return inside | 52–53 |
| GT4_CRO_04 | 00:49 | The crew reports cabin pressure after EVA | 61–62 |
| GT4_CRO_05 | 00:26 | Quantity Read switch | 114 |
| GT4_CRO_06 | 00:19 | The pilot’s temperature check | 116 |
| GT4_CRO_07 | 00:31 | UHF warmup and camera settings | 123–124 |
| GT4_CRO_08 | 00:12 | Crew rest and attitude over Ascension | 154 |
| GT4_CRO_09 | 00:31 | Pulse control and cloud cover over North Africa | 198 |
| GT4_CRO_10 | 00:46 | Oxygen quantity reading | 201 |
| GT4_CRO_11 | 00:52 | OAMS helium and propellant readings | 206 |
| GT4_CRO_13 | 00:04 | The command pilot’s temperature check | 231 |
| GT4_CRO_14 | 00:23 | Preparing to copy flight updates | 236 |
| GT4_CRO_16 | 00:42 | Chest lead contact | 247 |
| GT4_CRO_17 | 01:18 | Platform alignment and experiments MSC-1 and MSC-10 | 274 |
| GT4_CRO_18 | 00:30 | Horizon scanner and Melbourne lights | 281 |
| GT4_CRO_19 | 00:49 | Computer and guidance system shutdown | 287 |
| GT4_CRO_20 | 00:52 | The pilot’s sleep schedule | 291–292 |
| GT4_CRO_21 | 00:11 | Crew banter and rain at Carnarvon | 298 |
| GT4_CRO_22 | 00:27 | Preparing to take notes | 301 |
| GT4_CRO_23 | 00:45 | Computer power settings and malfunction report | 308–309 |
| GT4_CRO_24 | 00:49 | Australia in daylight | 341 |
| GT4_CRO_25 | 01:40 | Carnarvon introduces the flight surgeon | 343 |
| GT4_CRO_26 | 00:18 | Reentry tracking and the Revolution 62 map update | 346 |
| GT4_CRO_28 | 00:00 | Pre-retro report, blackout times, timer and thruster checks | 366–368 |

## Editing cues

Each row in [radio_captions.json](../assets/data/missions/gemini_4/radio_captions.json)
contains start seconds, end seconds, speaker and text. Use the recording
ID from [audio_cues.csv](../assets/data/missions/gemini_4/audio_cues.csv).
The action clips share their parent pass’s cues and apply their own start
offsets.

Use the transcript to identify the exchange and check the words and
timing against the bundled audio. The transcript combines onboard and
ground recordings, so adjacent lines can be missing from a particular
channel. A fixed offset from mission elapsed time can drift over a pass.
The captions follow the audible dialogue with light edits for reading
speed. The speaker **Gemini 4** covers both astronauts.

Keep cues in playback order with no overlaps. Leave gaps between selected
passages so that a previous line clears during silence or an uncaptioned
exchange.
