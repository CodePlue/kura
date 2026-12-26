#!/usr/bin/env python3
"""Offline streaming regression using the ALSA voice prompts, no microphone."""
import argparse
import json
import pathlib
import re
import subprocess
import tempfile
import time
import wave

parser = argparse.ArgumentParser()
parser.add_argument("--binary", default="./osk")
parser.add_argument("--samples", type=pathlib.Path, default=pathlib.Path("/usr/share/sounds/alsa"))
args = parser.parse_args()


def replay(path, audio, expected):
    with wave.open(str(path), "wb") as wav:
        wav.setparams((1, 2, 16000, 0, "NONE", ""))
        wav.writeframes(audio)
    start = time.monotonic()
    out = subprocess.check_output([args.binary, "--stream-file", str(path)], text=True)
    elapsed = time.monotonic() - start
    actual = re.findall("[a-z]+", out.rsplit("final:", 1)[1].lower())
    ticks = [int(ms) for ms in re.findall(r"tick=(\d+)ms", out)]
    print(json.dumps(dict(case=path.stem, ok=actual == expected, words=actual,
                          wall_ms=round(elapsed * 1000), max_tick_ms=max(ticks, default=0),
                          first_commit_audio_ms=int(re.search(r"first-commit @(\d+)", out)[1]))))
    return int(actual != expected)


with tempfile.TemporaryDirectory() as temp:
    root = pathlib.Path(temp)
    failures = replay(root / "silence.wav", bytes(64000), [])
    for level in [0, -24]:
        phrases, words = [], []
        for name in "Front_Left Front_Right Rear_Left Rear_Right Side_Left Side_Right Front_Center".split():
            raw = subprocess.check_output(["ffmpeg", "-loglevel", "error", "-i",
                                           str(args.samples / (name + ".wav")),
                                           "-af", f"volume={level}dB", "-ar", "16000",
                                           "-ac", "1", "-f", "s16le", "-"])
            phrase = name.lower().split("_")
            failures += replay(root / f"{name}_{level}.wav", raw, phrase)
            phrases.append(raw)
            words.extend(phrase)
        if level == 0:
            failures += replay(root / "continuous.wav", b"".join(phrases), words)
raise SystemExit(bool(failures))
