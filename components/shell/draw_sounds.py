#!/usr/bin/env python3
"""Makes the sounds of WisOs from plain waves, so they are our own. Needs ffmpeg.

Usage: draw_sounds.py FOLDER"""
import math
import struct
import subprocess
import sys
from pathlib import Path

RATE = 48000


def drop(at, pitch, length, loud, rise=0.0):
    """One soft note; with "rise" it slides up like a drop that falls into water."""
    return at, pitch, length, loud, rise


SOUNDS = {
    # Three drops, each higher, and a small beat below them.
    "charging-waterline": [drop(0, 110, 0.35, 0.5), drop(0.02, 523, 0.3, 0.45, 0.35), drop(0.16, 659, 0.3, 0.45, 0.35), drop(0.30, 988, 0.7, 0.5, 0.2)],
    # A chord that opens like the morning.
    "charging-horizon": [drop(0, 147, 1.0, 0.4), drop(0.08, 440, 0.9, 0.3), drop(0.18, 554, 0.9, 0.3), drop(0.28, 740, 1.0, 0.35)],
}


def wave(notes):
    count = int(RATE * max(at + length for at, _, length, _, _ in notes)) + RATE // 20
    out = [0.0] * count
    for at, pitch, length, loud, rise in notes:
        turn = 0.0
        for i in range(int(RATE * length)):
            t = i / RATE
            turn += 2 * math.pi * pitch * (1 + rise * min(1, t / 0.07)) / RATE
            # Begins within 5 ms and fades to nothing, so it never clicks.
            shape = min(1, t / 0.005) * math.exp(-4.5 * t / length) * (1 - i / (RATE * length))
            out[int(at * RATE) + i] += loud * shape * (math.sin(turn) + 0.22 * math.sin(2 * turn))
    top = max(map(abs, out))
    return b"".join(struct.pack("<h", int(one / top * 0.5 * 32767)) for one in out)


def main():
    folder = Path(sys.argv[1])
    folder.mkdir(parents=True, exist_ok=True)
    for name, notes in SOUNDS.items():
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-c:a", "libvorbis", "-q:a", "4", "-fflags", "+bitexact", "-flags:a", "+bitexact", folder / f"{name}.oga"], input=wave(notes), check=True)


if __name__ == "__main__":
    main()
