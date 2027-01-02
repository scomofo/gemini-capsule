"""Rebuild the in-game radio excerpts with ffmpeg and the two JSC FLAC masters.

Times in action_clips.json are measured in the delivered pass, not GET.
Never edit the full pass or change its scheduled playback.
"""
import csv
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
AUDIO = ROOT / "assets/audio/comms/gemini_4"
CLIPS = ROOT / "assets/data/missions/gemini_4/action_clips.json"


def build(clip, parent):
    start = clip["start_s"]
    length = clip["end_s"] - start
    output = AUDIO / "actions" / clip["file"]
    if parent == "GT4_CRO_26":
        # Keep the original Carnarvon MP3 frames, including their native level.
        source = AUDIO / (parent + ".mp3")
        encoding = ["-c:a", "copy"]
    else:
        provenance = ROOT / "art/audio/provenance" / (parent + ".json")
        info = json.loads(provenance.read_text())
        source = ROOT / "reference/JSC-AUDIO-GT04" / info["runtime_audio_source"]["source_file"]
        start += info["derivation"]["start_offset_s"]
        # Only one reel channel carries the conversation. Level drifting
        # voices and fade cut edges without altering tape speed.
        channel = {"GT4_CRO_23": 1, "GT4_CRO_28": 0}[parent]
        filters = (f"pan=mono|c0=c{channel},highpass=f=200,lowpass=f=3800,"
                   f"atrim=duration={length:.3f},dynaudnorm=f=150:g=9:m=80:p=0.8,volume=-5dB,"
                   f"afade=t=in:d=0.015,afade=t=out:st={length-0.025:.3f}:d=0.025")
        encoding = ["-af", filters, "-ar", "24000", "-c:a", "libvorbis", "-q:a", "5"]
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-ss", f"{start:.3f}",
                    "-i", source, "-t", f"{length:.3f}", "-map", "0:a:0",
                    "-map_metadata", "-1", "-fflags", "+bitexact", *encoding, output], check=True)


if __name__ == "__main__":
    (AUDIO / "actions").mkdir(exist_ok=True)
    with CLIPS.with_name("audio_lines.csv").open(newline="") as lines:
        exchanges = csv.DictReader(line for line in lines if not line.startswith("#"))
        parents = {row["id"]: row["parent_pass_id"] for row in exchanges}
    for clip in json.loads(CLIPS.read_text()):
        build(clip, parents[clip["id"]])
