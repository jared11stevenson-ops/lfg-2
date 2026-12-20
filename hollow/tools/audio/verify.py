#!/usr/bin/env python3
"""Technical checks on the generated audio (we can't listen, so we measure).

  python3 tools/audio/verify.py                 # table for every ogg
  python3 tools/audio/verify.py --png out.png 'sfx/hit_*'   # spectrogram sheet
Checks: peak dBFS (< -1), DC offset, RMS, NaN, loop seam continuity (for amb/ and
music/mus_* files: jump at the wrap point vs the typical sample-to-sample step).
"""
import fnmatch
import glob
import os
import subprocess
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
AUD = os.path.join(ROOT, "art", "audio")


def decode(path):
    out = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-acodec", "pcm_f32le", "-"],
                         capture_output=True, check=True).stdout
    info = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=channels,sample_rate", "-of",
                           "csv=p=0", path], capture_output=True, text=True).stdout.strip().split(",")
    sr, ch = int(info[0]), int(info[1])
    x = np.frombuffer(out, "<f4").astype(float)
    return x.reshape(-1, ch), sr


def seam(x):
    """Ratio of the step across the loop wrap to the 99.9th percentile of in-file steps."""
    d = np.abs(np.diff(x, axis=0)).max(1)
    typ = np.percentile(d, 99.9) + 1e-9
    wrap = np.abs(x[0] - x[-1]).max()
    # also compare short-window RMS either side (level jump)
    w = 2205
    r0 = np.sqrt(np.mean(x[:w] ** 2)) + 1e-9
    r1 = np.sqrt(np.mean(x[-w:] ** 2)) + 1e-9
    return wrap / typ, 20 * np.log10(r0 / r1)


def table(pats):
    files = sorted((glob.glob(os.path.join(AUD, "*", "*.ogg")) + glob.glob(os.path.join(AUD, "*", "*.wav"))))
    tot = 0
    bad = 0
    for f in files:
        rel = os.path.relpath(f, AUD)
        if pats and not any(fnmatch.fnmatch(rel, p) for p in pats):
            continue
        tot += os.path.getsize(f)
        x, sr = decode(f)
        pk = 20 * np.log10(np.abs(x).max() + 1e-12)
        rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)
        dc = np.abs(x.mean(0)).max()
        nan = not np.all(np.isfinite(x))
        loop = rel.startswith("amb/") or os.path.basename(rel).startswith("mus_")
        s = ""
        flag = pk > -1.0 or dc > 0.002 or nan
        if loop:
            ratio, lvl = seam(x)
            s = "seam %.2f lvl %+.1fdB" % (ratio, lvl)
            flag = flag or ratio > 1.5
        bad += flag
        print("%s %-34s %6.2fs ch%d pk %6.2f rms %6.1f dc %.4f %s" % ("!!" if flag else "  ", rel, len(x) / sr,
                                                                     x.shape[1], pk, rms, dc, s))
    print("total %.2f MB, %d flagged" % (tot / 1048576.0, bad))


def spectrogram(x, sr, w=600, h=160):
    m = x.mean(1)
    nfft = 1024
    hop = max(64, len(m) // w)
    frames = [m[i:i + nfft] * np.hanning(nfft) for i in range(0, max(1, len(m) - nfft), hop)][:w]
    if not frames:
        frames = [np.pad(m, (0, nfft - len(m))) * np.hanning(nfft)]
    S = np.abs(np.fft.rfft(np.array(frames), axis=1)).T  # bins x frames
    S = 20 * np.log10(S + 1e-6)
    S = np.clip((S - S.max() + 80) / 80, 0, 1)
    # log-frequency rows 30 Hz .. sr/2
    freqs = np.fft.rfftfreq(nfft, 1 / sr)
    rows = np.geomspace(30, sr / 2, h)[::-1]
    idx = np.clip(np.searchsorted(freqs, rows), 0, len(freqs) - 1)
    img = S[idx]
    if img.shape[1] < w:
        img = np.repeat(img, int(np.ceil(w / img.shape[1])), axis=1)[:, :w]
    return img


def waveform(x, w=600, h=60):
    m = x.mean(1)
    img = np.zeros((h, w))
    seg = np.array_split(m, w)
    for i, s in enumerate(seg):
        if len(s) == 0:
            continue
        a, b = s.min(), s.max()
        y0 = int((1 - (b + 1) / 2) * (h - 1))
        y1 = int((1 - (a + 1) / 2) * (h - 1))
        img[y0:y1 + 1, i] = 1.0
    return img


def sheet(out, pats):
    from PIL import Image, ImageDraw
    files = sorted(f for f in (glob.glob(os.path.join(AUD, "*", "*.ogg")) + glob.glob(os.path.join(AUD, "*", "*.wav")))
                   if any(fnmatch.fnmatch(os.path.relpath(f, AUD), p) for p in pats))
    W, SH, WH, LH = 600, 160, 50, 14
    blocks = []
    for f in files:
        x, sr = decode(f)
        sp = spectrogram(x, sr, W, SH)
        wf = waveform(x, W, WH)
        rgb = np.zeros((SH, W, 3))
        rgb[..., 0] = np.clip(sp * 1.6, 0, 1)
        rgb[..., 1] = np.clip(sp * 1.6 - 0.5, 0, 1)
        rgb[..., 2] = np.clip(0.4 + sp * 0.6, 0, 1) * (sp > 0.05)
        wrgb = np.stack([wf * 0.5, wf, wf * 0.6], -1)
        lab = np.zeros((LH, W, 3))
        blk = np.concatenate([lab, wrgb, rgb], 0)
        blocks.append((os.path.relpath(f, AUD) + "  %.2fs" % (len(x) / sr), blk))
    cols = 2
    rows = (len(blocks) + cols - 1) // cols
    bh = LH + WH + SH + 6
    img = np.zeros((rows * bh, cols * (W + 6), 3))
    for i, (_, b) in enumerate(blocks):
        r, c = divmod(i, cols)
        img[r * bh:r * bh + b.shape[0], c * (W + 6):c * (W + 6) + W] = b
    pil = Image.fromarray((img * 255).astype(np.uint8))
    d = ImageDraw.Draw(pil)
    for i, (name, _) in enumerate(blocks):
        r, c = divmod(i, cols)
        d.text((c * (W + 6) + 4, r * bh + 1), name, fill=(255, 255, 120))
    pil.save(out)
    print("wrote", out, pil.size)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a and a[0] == "--png":
        sheet(a[1], a[2:] or ["*"])
    else:
        table(a)
