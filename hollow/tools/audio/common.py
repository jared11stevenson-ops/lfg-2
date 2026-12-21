"""Registry + file writing for the ASHWICK sound pipeline."""
import os
import subprocess
import wave
import zlib

import numpy as np

from dsp import SR, master, fft_filter, hp, band, soft_limit, db

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "art", "audio")
TMP = "/tmp/ashaudio"

REGISTRY = {}  # name -> dict(fn, variants, kind, loop, q, peak, rms)

# v1.0.2 phone size pass (APK 93 MB -> under 70): Vorbis quality per kind. Music ~70 kbps stereo (this synth score
# averages well under the nominal rate), layered stems that only ever play mixed under their base track
# (biome dread layers, the refuge's hope layer) at q0 where the base masks them; ambience mono q2; sfx stay q4.
MUSIC_Q = 1.5
STEM_Q = 0


def sound(name, variants=1, kind="sfx", loop=False, q=None, peak=-2.0, rms=None, loud=-14.0, norm=True, fmt="ogg"):
    """Register a generator. fn(rng, v) -> np.ndarray (mono or stereo).

    kind: sfx | music | amb. Files: art/audio/<kind>/<name>[_<v>].ogg (v from 1).
    """
    def deco(fn):
        REGISTRY[name] = dict(fn=fn, variants=variants, kind=kind, loop=loop,
                              q=q if q is not None else {"sfx": 4, "music": MUSIC_Q, "amb": 2}[kind],
                              peak=peak, rms=rms, loud=loud, norm=norm, fmt=fmt)
        return fn
    return deco


def seed_for(name, v):
    return zlib.crc32(("%s#%d" % (name, v)).encode()) & 0xFFFFFFFF


def out_path(name, v, variants, kind, fmt="ogg"):
    base = name if variants == 1 else "%s_%d" % (name, v)
    return os.path.join(OUT, {"sfx": "sfx", "music": "music", "amb": "amb"}[kind], base + "." + fmt)


def write_wav(path, x):
    x = np.asarray(x, float)
    ch = 1 if x.ndim == 1 else x.shape[1]
    rng = np.random.default_rng(0)
    d = (rng.uniform(-0.5, 0.5, x.shape) + rng.uniform(-0.5, 0.5, x.shape))  # TPDF dither (LSB)
    pcm = np.clip(np.round(x * 32767.0 + d), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def short_loudness(x):
    """Max 50 ms RMS of a speaker-weighted (150 Hz - 6 kHz) copy, in dB."""
    m = x.mean(1) if x.ndim == 2 else x
    w = fft_filter(m, band(150, 6000, 1))
    k = int(0.05 * SR)
    if len(w) < k:
        w = np.pad(w, (0, k - len(w)))
    c = np.cumsum(np.concatenate([[0], w ** 2]))
    e = (c[k:] - c[:-k]) / k
    return 10 * np.log10(e.max() + 1e-12)


def sfx_level(x, loud_db, peak_db):
    """SFX: cut sub-bass phones can't play, level by short-term loudness, soft-limit peaks."""
    x = fft_filter(x, hp(45.0, 2))
    x = x * db(loud_db - short_loudness(x))
    ceil = db(peak_db)
    if np.abs(x).max() > ceil * 0.6:
        x = soft_limit(x, ceil * 0.97)
    return x


def _seam(x):
    """Step across the loop wrap / 99.9th-percentile in-file step (same measure as verify.py)."""
    x = np.asarray(x, float)
    if x.ndim == 1:
        x = x[:, None]
    d = np.abs(np.diff(x, axis=0)).max(1)
    return float(np.abs(x[0] - x[-1]).max() / (np.percentile(d, 99.9) + 1e-9))


def render(name, v, keep_wav=False):
    meta = REGISTRY[name]
    rng = np.random.default_rng(seed_for(name, v))
    x = meta["fn"](rng, v)
    x = np.asarray(x, float)
    if not np.all(np.isfinite(x)):
        raise ValueError("%s: non-finite samples" % name)
    if meta["kind"] == "amb" and x.ndim == 2:
        x = x.mean(1)  # v1.0.2: ambience ships mono (non-positional beds; half the size on the phone)
    if not meta["norm"]:
        x = x - x.mean(0)  # pre-scaled stem: keep its gain so stems still sum correctly
    elif meta["kind"] == "sfx":
        x = sfx_level(x, meta["loud"], meta["peak"])
    else:
        x = master(x, meta["peak"], meta["rms"], circular=meta["loop"])
    if not meta["loop"]:
        # tiny fades so one-shots never start/end on a step
        a, b = 32, min(441, x.shape[0] // 4)
        w1, w2 = np.linspace(0, 1, a), np.linspace(1, 0, b)
        if x.ndim == 2:
            w1, w2 = w1[:, None], w2[:, None]
        x[:a] *= w1
        x[-b:] *= w2
        # trim trailing silence (< -70 dB)
        thr = 10 ** (-70 / 20)
        amp = np.abs(x) if x.ndim == 1 else np.abs(x).max(1)
        nz = np.nonzero(amp > thr)[0]
        if len(nz):
            x = x[:min(len(x), nz[-1] + 2205)]
    os.makedirs(TMP, exist_ok=True)
    path = out_path(name, v, meta["variants"], meta["kind"], meta["fmt"])
    os.makedirs(os.path.dirname(path), exist_ok=True)
    other = path[:-3] + ("ogg" if meta["fmt"] == "wav" else "wav")
    for stale in (other, other + ".import"):
        if os.path.exists(stale):
            os.remove(stale)  # a sound lives in exactly one format
    if meta["fmt"] == "wav":
        # short, very frequent sounds ship as PCM: no decode cost, instant start on phones
        write_wav(path, x)
        return path, x
    wav = os.path.join(TMP, os.path.basename(path)[:-4] + ".wav")
    q = meta["q"]
    src_seam = _seam(x) if meta["loop"] else 0.0
    for attempt in range(6):
        write_wav(wav, x)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis",
                        "-q:a", str(q), path], check=True)
        dec = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-f", "f32le", "-"],
                             capture_output=True, check=True).stdout
        y = np.frombuffer(dec, "<f4")
        pk = 20 * np.log10(np.abs(y).max() + 1e-12)
        if pk > -1.1:
            x = x * 10 ** ((-1.4 - pk) / 20.0)  # lossy overshoot: pull down and re-encode
            continue
        # v1.0.2: a low-rate encode can leave a step at the loop wrap (a tick every lap): raise the quality until it's gone
        if meta["loop"] and q < 4 and _seam(y.reshape(-1, x.shape[1]) if x.ndim == 2 else y) > max(1.6, src_seam * 1.5):
            q += 0.5
            continue
        break
    if not keep_wav:
        os.remove(wav)
    return path, x
