#!/usr/bin/env python3
"""Sound track for a silent store video (Prompts/03-VIDEO_HANDOFF.md).

The simulator records no audio. With STORE_SHOTS the game logs each sound:
  CUE <epoch ms> <file> <volume>
  ENGINE <epoch ms> <volume> <rate>
  LOOP <epoch ms> <file> <volume>      (weather loops: rain, wind)
This lays the assets/audio files at those times, from the recording start,
and writes a mono WAV as long as the video.

Usage: video-sound.py <test log> <recording start epoch ms> <seconds> <out.wav>
"""
import sys
import wave
from pathlib import Path

import numpy as np

RATE = 22050
AUDIO = Path(__file__).resolve().parent.parent / "assets" / "audio"
# Recording starts a little after the command returns.
LAG_MS = 300


def load(name: str) -> np.ndarray:
    with wave.open(str(AUDIO / name)) as w:
        assert w.getframerate() == RATE and w.getnchannels() == 1 and w.getsampwidth() == 2
        return np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float32) / 32768


def main() -> None:
    log, start, seconds, out = sys.argv[1], int(sys.argv[2]) + LAG_MS, float(sys.argv[3]), sys.argv[4]
    n = int(seconds * RATE)
    track = np.zeros(n, dtype=np.float32)
    cache: dict[str, np.ndarray] = {}
    engine = []  # (sample, volume, rate)
    loops: dict[str, list[tuple[int, float, float]]] = {}  # file -> (sample, volume, rate 1)
    for line in Path(log).read_text(errors="replace").splitlines():
        parts = line.split()
        if len(parts) < 4 or parts[0] not in ("CUE", "ENGINE", "LOOP"):
            continue
        at = int((int(parts[1]) - start) * RATE / 1000)
        if parts[0] == "CUE":
            if not 0 <= at < n:
                continue
            clip = cache.setdefault(parts[2], load(parts[2])) * float(parts[3])
            end = min(n, at + len(clip))
            track[at:end] += clip[: end - at]
        elif parts[0] == "LOOP":
            loops.setdefault(parts[2], []).append((max(0, at), float(parts[3]), 1.0))
        else:
            engine.append((max(0, at), float(parts[2]), float(parts[3])))

    # Loops: hold each logged volume and rate until the next entry.
    for name, entries in [("engine.wav", engine), *loops.items()]:
        loop = load(name)
        for i, (at, volume, rate) in enumerate(entries):
            end = entries[i + 1][0] if i + 1 < len(entries) else n
            end = min(end, n)
            if volume <= 0 or end <= at:
                continue
            idx = (np.arange(at, end) * rate) % len(loop)
            track[at:end] += np.interp(idx, np.arange(len(loop)), loop) * volume

    peak = float(np.abs(track).max()) or 1
    track = track / max(1, peak / 0.9)
    with wave.open(out, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((track * 32767).astype(np.int16).tobytes())


if __name__ == "__main__":
    main()
