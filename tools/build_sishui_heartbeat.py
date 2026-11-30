#!/usr/bin/env python3
"""Build a short, pitch-stable lub-dub from the retained generated chest thud."""
import array
import hashlib
import json
from pathlib import Path
import subprocess
import wave

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/audio/sishui/heartbeat-source.mp3"
DEST = ROOT / "godot/assets/sishui-audio/heartbeat.wav"
FILTER = (
    "atrim=0:0.15,asetpts=PTS-STARTPTS,highpass=f=35,lowpass=f=1100,"
    "afade=t=in:st=0:d=0.008,afade=t=out:st=0.09:d=0.06"
)
pcm = subprocess.check_output([
    "ffmpeg", "-hide_banner", "-loglevel", "error", "-nostdin", "-i", str(SOURCE),
    "-af", FILTER, "-ar", "44100", "-ac", "1",
    "-f", "s16le", "pipe:1",
], timeout=30)
thud = array.array("h", pcm)
samples = array.array("h", [0]) * round(0.42 * 44100)
for start, level in [(0, 1.0), (round(0.18 * 44100), 0.62)]:
    for index, value in enumerate(thud):
        samples[start + index] += round(value * level)
gain = 0.78 * 32767 / max(abs(value) for value in samples)
samples = array.array("h", (round(value * gain) for value in samples))
with wave.open(str(DEST), "wb") as output:
    output.setnchannels(1)
    output.setsampwidth(2)
    output.setframerate(44100)
    output.writeframes(samples.tobytes())
record = ROOT / "assets/audio/sishui/heartbeat.source.json"
metadata = json.loads(record.read_text())
metadata.update({
    "sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
    "runtime_sha256": hashlib.sha256(DEST.read_bytes()).hexdigest(),
    "filter": FILTER,
    "post_filter_gain": gain,
    "runtime_seconds": len(samples) / 44100,
})
record.write_text(json.dumps(metadata, ensure_ascii=False, indent=2) + "\n")
print(f"Built {DEST.relative_to(ROOT)}: 0.42s PCM, two thuds 0.18s apart, peak 0.78.")
