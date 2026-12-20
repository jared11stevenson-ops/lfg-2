#!/usr/bin/env python3
"""Analyse the audio track of a Godot movie-maker capture (the real in-game mix).

  python3 tools/audio/mixcheck.py /tmp/tour.avi [out.png]
Prints a per-second loudness/peak timeline, clipping count, and writes a spectrogram strip.
"""
import subprocess
import sys

import numpy as np


def main(path, png=None):
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-vn", "-f", "f32le", "-ac", "2", "-ar", "44100", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, "<f4").reshape(-1, 2).astype(float)
    sr = 44100
    print("duration %.1fs  peak %.2f dBFS  clipped samples %d" % (len(x) / sr, 20 * np.log10(np.abs(x).max() + 1e-12),
                                                                    int(np.sum(np.abs(x) >= 0.999))))
    for i in range(int(len(x) / sr)):
        s = x[i * sr:(i + 1) * sr]
        r = 20 * np.log10(np.sqrt(np.mean(s ** 2)) + 1e-9)
        pk = 20 * np.log10(np.abs(s).max() + 1e-9)
        bar = "#" * max(0, int((r + 60) / 1.5))
        print("%3ds rms %6.1f pk %6.1f %s" % (i, r, pk, bar))
    if png:
        sys.path.insert(0, __file__.rsplit("/", 1)[0])
        from verify import spectrogram
        from PIL import Image
        sp = spectrogram(x, sr, 1200, 200)
        rgb = np.stack([np.clip(sp * 1.6, 0, 1), np.clip(sp * 1.6 - 0.5, 0, 1), np.clip(0.4 + sp * 0.6, 0, 1) * (sp > 0.05)], -1)
        Image.fromarray((rgb * 255).astype(np.uint8)).save(png)
        print("wrote", png)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else None)
