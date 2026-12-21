"""Music: seamless loops (title, refuge, six woods beds, combat, boss) and two stings.

All instruments are synthesised here: supersaw string pads, additive organ,
formant-filtered glottal choir, envelope-filtered brass, additive taiko membranes,
music-box tines, hurdy-gurdy drone, church bells, FM bowed metal and glass,
breathy flutes. Loops are rendered circularly so their seams are sample-continuous.
"""
import numpy as np

from common import sound, STEM_Q
from dsp import *  # noqa: F401,F403


# ================================================================ mixer
class Mix:
    """Stereo mixer with reverb sends and named stems (stems sum to the full mix)."""
    def __init__(self, L, loop=True):
        self.L = L
        self.n = ns(L)
        self.loop = loop
        self.dry = {}
        self.sends = {}
        self.stem = "main"

    def _buf(self, d, key):
        if key not in d:
            d[key] = np.zeros((self.n, 2))
        return d[key]

    def add(self, sig, t, gain=1.0, p=0.0, send=None, amt=0.3, dry=1.0):
        s = sig if sig.ndim == 2 else pan(sig, p)
        place(self._buf(self.dry, self.stem), s, ns(t), self.loop, gain * dry)
        if send:
            place(self._buf(self.sends, (self.stem, send)), s, ns(t), self.loop, gain * amt)

    def render_stems(self, irs):
        out = {k: v.copy() for k, v in self.dry.items()}
        for (stem, k), buf in self.sends.items():
            w = convolve(buf, irs[k], circular=self.loop)
            if stem not in out:
                out[stem] = np.zeros((self.n, 2))
            out[stem] += w[:self.n]
        return out

    def render(self, irs):
        st = self.render_stems(irs)
        return sum(st.values())


_STEMS = {}


def stems(key, fn, rms_db, peak=0.8):
    """Render a multi-stem piece once; scale all stems by one gain (full mix at rms_db, peak-safe)."""
    if key not in _STEMS:
        import zlib
        st = fn(np.random.default_rng(zlib.crc32(key.encode())))
        tot = sum(st.values())
        tot = tot - tot.mean(0)
        g = db(rms_db) / (np.sqrt(np.mean(tot ** 2)) + 1e-12)
        pk = np.abs(tot).max() * g
        if pk > peak:
            g *= peak / pk
        _STEMS[key] = {k: v * g for k, v in st.items()}
    return _STEMS[key]


def irs(rng, **kw):
    table = {
        "hall": lambda: make_ir(3.0, 0.025, 0.45, rng, er=10, er_spread=0.07),
        "big": lambda: make_ir(5.0, 0.04, 0.4, rng, er=12, er_spread=0.12),
        "room": lambda: make_ir(1.4, 0.012, 0.45, rng, er=8, er_spread=0.04),
        "cath": lambda: make_ir(7.0, 0.06, 0.35, rng, er=14, er_spread=0.15),
    }
    return {k: table[k]() for k in kw.get("use", table.keys())}


# ================================================================ instruments
def strings(m, dur, rng, bright=1.0, att=1.2, rel=1.6, voices=5, cents=9.0):
    n = ns(dur + rel)
    f0 = float(mtof(m))
    f = vibrato(n, f0, rng.uniform(4.5, 5.5), 6, 0.6, rng)
    s = supersaw(f, n, voices, cents, rng, 0.8)
    s = fft_filter(s, lp(min(6000.0, f0 * 6) * bright, 2))
    e = env_adsr(n, att, 0.5, 0.85, rel)
    return s * e[:, None]


def solo(m, dur, rng, att=0.15, rel=0.8, bright=1.0, vib=14):
    """Bowed solo string: saw pair, wooden body resonances, bow hiss locked to the note's swell."""
    n = ns(dur + rel)
    f0 = float(mtof(m))
    f = vibrato(n, f0, 5.2, vib, 0.25, rng, jitter=3)
    s = saw(f) * 0.7 + saw(f * 1.003) * 0.3
    body = peaks([290, 520, 1100, 2400, 3300], [0.35, 0.3, 0.3, 0.25, 0.2], [0.7, 0.5, 0.6, 0.45, 0.25])
    s = fft_filter(s, mul(lp(min(6000.0, f0 * 6) * bright, 2), lambda fr: 0.35 + body(fr)))
    e = env_adsr(n, att, 0.3, 0.8, rel)
    # gentle swell inside long notes, like bow pressure
    e = e * (0.85 + 0.15 * env_swell(n, 0.45, 1.0))
    hiss = fft_filter(white(n, rng), band(1500, 7000)) * 0.04 * (0.5 + 0.5 * np.sin(2 * np.pi * phase(f)))
    return (s + hiss) * e


def organ(m, dur, rng, att=0.12, rel=0.7, warble=0.0, drawbars=(1, .6, .35, .25, 0, .12, 0, .08), loop=None):
    """Additive organ. loop=L renders a continuous, seamless L-second drone (no envelope)."""
    n = ns(dur + rel) if loop is None else ns(loop)
    t = tvec(n)
    f0 = float(mtof(m))
    out = np.zeros((n, 2))
    for c, det in enumerate((-2.5, 2.5)):
        if loop is not None:
            fw = loopf(f0 * 2 ** (det / 1200), loop) * (1 + warble * np.sin(2 * np.pi * loopf(0.23 + 0.07 * c, loop) * t))
        else:
            fw = f0 * 2 ** (det / 1200) * (1 + warble * smooth_rand(n, 0.7, rng, lo=-1, hi=1))
        ph = 2 * np.pi * phase(fw)
        s = np.zeros(n)
        for h, a in enumerate(drawbars, 1):
            if a and f0 * h < 9000:
                s += a * np.sin(h * ph)
        trem = 1 + 0.06 * np.sin(2 * np.pi * (0.9 if loop is None else loopf(0.9, loop)) * t + c * 1.7)
        out[:, c] = s * trem
    if loop is not None:
        return out * 0.35
    return out * env_adsr(n, att, 0.2, 0.9, rel)[:, None] * 0.35


def choir(m, dur, rng, vowel="a", voices=4, att=0.9, rel=1.4, shift=1.0, breath=0.25, morph_to=None):
    n = ns(dur + rel)
    f0 = float(mtof(m))
    out = np.zeros((n, 2))
    for i in range(voices):
        d = rng.uniform(-11, 11)
        f = vibrato(n, f0 * 2 ** (d / 1200), rng.uniform(4.8, 6.0), rng.uniform(10, 18), 0.4, rng, jitter=4)
        src = glottal(f, n, rng, 0.004, 0.08, breath)
        if morph_to:
            v = formant_morph(src, vowel, morph_to, np.linspace(0, 1, n) ** 1.5, shift)
        else:
            v = formant(src, vowel, shift)
        out += pan(v, (i / max(1, voices - 1) - 0.5) * 1.4)
    return out / voices * env_adsr(n, att, 0.4, 0.9, rel)[:, None]


def brass(m, dur, rng, swell=True, att=None, rel=0.5, drive=1.5, bright=1.0):
    n = ns(dur + rel)
    f0 = float(mtof(m))
    f = vibrato(n, f0, 5.0, 5, 0.5, rng)
    s = (saw(f) + saw(f * 1.004) * 0.8 + saw(f * 0.996) * 0.8 + pulse(f, None, 0.35) * 0.4) / 2.6
    if swell:
        e = env_points(n, [(0, 0), (0.62 * dur / (dur + rel), 1.0), (dur / (dur + rel), 0.75), (1, 0)]) ** 1.4
    else:
        e = env_adsr(n, att or 0.03, 0.25, 0.55, rel)
    T = n / SR
    tt = np.linspace(0, T, n)

    def g(tf, fr):
        ev = np.interp(tf, tt, e)[:, None]
        fc = f0 * (1.2 + 9.0 * ev ** 2 * bright)
        return 1.0 / np.sqrt(1.0 + (fr[None, :] / fc) ** 4)
    y = tv_filter(s, g, 2048, 512)
    y = softclip(y * drive, drive) * e
    return np.stack([y, np.roll(y, ns(0.006))], 1)


def taiko(rng, f0=62.0, vel=1.0, dur=1.6, stick=0.9, hi=3500.0):
    n = ns(dur)
    t = tvec(n)
    out = np.zeros(n)
    bend = 1 + 0.45 * np.exp(-t / 0.035)
    for r, a, d in zip([1, 1.59, 2.14, 2.30, 2.65, 2.92], [1, .32, .2, .14, .1, .06], [0.55, 0.22, 0.14, 0.1, 0.08, 0.06]):
        out += a * np.sin(2 * np.pi * phase(f0 * r * bend)) * np.exp(-t / (d * (0.6 + 0.4 * vel)))
    stick = fft_filter(white(n, rng), band(250, hi, 3)) * env_exp(n, 0.012, 0.0005) * stick
    body = fft_filter(white(n, rng), band(60, 400)) * env_exp(n, 0.08, 0.002) * 0.6
    return softclip((out + stick + body) * vel * 1.2, 1.4)


def tom(rng, f0=130.0, vel=1.0, stick=0.9, hi=3500.0):
    return taiko(rng, f0, vel, 0.8, stick, hi) * 0.8


def rim(rng, vel=1.0):
    n = ns(0.25)
    return (partials(rng.uniform(780, 840), n, [1, 2.3, 3.7], [0.5, 0.3, 0.15], [0.04, 0.025, 0.015], rng)
            + fft_filter(white(n, rng), band(1500, 7000)) * env_exp(n, 0.006)) * vel


def anvil(rng, vel=1.0):
    n = ns(1.4)
    return (partials(rng.uniform(900, 1000), n, [1, 2.76, 5.4, 8.93], [0.5, 0.35, 0.2, 0.1], [0.5, 0.3, 0.15, 0.08], rng)
            + fft_filter(white(n, rng), band(2000, 9000)) * env_exp(n, 0.01)) * vel


def music_box(m, rng, dur=2.8):
    n = ns(dur)
    f0 = float(mtof(m))
    y = partials(f0, n, [1, 2.0, 3.98, 6.3], [1, 0.12, 0.3, 0.08], [1.6, 0.6, 0.35, 0.15], rng, 0.001, 0.0015)
    y += partials(f0 * 1.0025, n, [1], [0.3], [1.4], rng)
    y[:ns(0.003)] += white(ns(0.003), rng) * 0.2
    return y * 0.5


def flute(m, dur, rng, breath=0.35):
    n = ns(dur + 0.6)
    f0 = float(mtof(m))
    f = vibrato(n, f0, 4.8, 10, 0.4, rng, jitter=5)
    s = sine(f) + 0.18 * sine(f * 2) + 0.06 * sine(f * 3)
    br = fft_filter(white(n, rng), bp(f0 * 1.0, 0.12)) * breath * 0.5 + fft_filter(white(n, rng), band(1500, 4000)) * breath * 0.03
    return (s + br) * env_adsr(n, 0.25, 0.3, 0.8, 0.6) * 0.5


def bowed_metal(f0, dur, rng, idx=2.5, ratio=1.414):
    n = ns(dur)
    e = env_swell(n, rng.uniform(0.4, 0.65), 1.5)
    out = np.zeros((n, 2))
    for c, d in enumerate((-4, 4)):
        f = f0 * 2 ** (d / 1200) * (1 + 0.002 * np.sin(2 * np.pi * 0.3 * tvec(n)))
        out[:, c] = fm(f, ratio, idx * e, n)
    return out * e[:, None] * 0.3


def glass(f0, dur, rng):
    n = ns(dur)
    e = env_exp(n, dur * 0.35, 0.02)
    return fm(f0, 3.5, 0.9 * e, n) * e * 0.3


def gurdy(m, L, rng, gain=1.0):
    """Continuous circular hurdy-gurdy-ish drone (snapped to loop length L)."""
    n = ns(L)
    f0 = loopf(float(mtof(m)), L)
    f = f0 * (1 + 0.0015 * np.sin(2 * np.pi * loopf(4.7, L) * tvec(n)))
    s = saw(f, None) * 0.7 + pulse(f * 2, None, 0.3) * 0.15
    bow = fft_filter(white(n, rng), band(800, 4000), True) * (0.5 + 0.5 * np.sin(2 * np.pi * phase(f))) * 0.15
    y = fft_filter(s + bow, peaks([280, 720, 1500, 2800], [0.25, 0.2, 0.2, 0.2], [1, 0.6, 0.35, 0.15]), True)
    swell = 0.75 + 0.25 * smooth_rand(n, 0.05, rng, True)
    return y * swell * gain


def drone_bed(m, L, rng, detune=0.25, saw_amt=0.3, cutoff=300.0):
    n = ns(L)
    out = np.zeros((n, 2))
    f0 = float(mtof(m))
    for c in range(2):
        f1 = loopf(f0, L)
        f2 = loopf(f0 + detune * (1 if c else -1), L)
        f3 = loopf(f0 * 2 + detune * 0.7, L)
        s = sine(f1, n) + sine(f2, n) * 0.8 + sine(f3, n) * 0.3
        s += fft_filter(saw(f1, n) * saw_amt + saw(f2 * 1.5, n) * saw_amt * 0.5, lp(cutoff, 2), True)
        out[:, c] = s * (0.7 + 0.3 * smooth_rand(n, 0.04, rng, True))
    return out * 0.3


def heartbeat(rng, a=1.0):
    k = ns(0.6)
    t = tvec(k)
    lub = np.sin(2 * np.pi * phase(55 + 40 * np.exp(-t / 0.03))) * env_exp(k, 0.12, 0.004)
    dub = np.zeros(k)
    place(dub, np.sin(2 * np.pi * phase(60 + 35 * np.exp(-t / 0.03)))[:ns(0.3)] * env_exp(ns(0.3), 0.08, 0.004) * 0.7, ns(0.27))
    knock = fft_filter(white(k, rng), band(80, 500)) * env_exp(k, 0.04, 0.003) * 0.5
    return (lub + dub + knock) * a


def whisper_choir(n, rng, L):
    out = np.zeros((n, 2))
    t = 0.0
    while t < L:
        k = ns(rng.uniform(1.0, 3.0))
        nz = white(k, rng)
        syl = (0.5 + 0.5 * np.sin(2 * np.pi * rng.uniform(3, 5) * tvec(k))) ** 2
        v = formant_morph(nz, rng.choice(list("aoeiu")), rng.choice(list("aoeiu")), np.linspace(0, 1, k), rng.uniform(0.9, 1.3))
        v = fft_filter(v, hp(400)) * syl * env_swell(k, 0.5) * 0.5
        place(out, pan(v, rng.uniform(-0.9, 0.9)), ns(t), True)
        t += rng.exponential(1.6) + 0.3
    return out


# ================================================================ harmony helpers
CH = {
    "Dm": [50, 57, 62, 65], "Bb": [46, 53, 58, 62], "F": [48, 53, 57, 60], "C": [48, 52, 55, 60],
    "Gm": [50, 55, 58, 62], "A": [49, 52, 57, 61], "Asus": [50, 52, 57, 62], "Dm/C": [48, 53, 57, 62],
    "Eb": [51, 55, 58, 63], "D": [50, 54, 57, 62], "Fm": [48, 53, 56, 60], "Db": [49, 53, 56, 61],
    "Bbm": [49, 53, 58, 61], "Cmaj": [48, 52, 55, 60],
}
ROOT = {"Dm": 38, "Bb": 34, "F": 41, "C": 36, "Gm": 43, "A": 33, "Asus": 33, "Dm/C": 36, "Eb": 39, "D": 38,
        "Fm": 41, "Db": 37, "Bbm": 34, "Cmaj": 36}


# ================================================================ title
@sound("mus_title", kind="music", loop=True, rms=-20)
def mus_title(rng, v):
    L = 80.0
    mx = Mix(L)
    prog = ["Dm", "Dm/C", "Bb", "A", "Dm", "F", "Gm", "A", "Bb", "A"]
    for i, c in enumerate(prog):
        t = i * 8.0
        for m in CH[c]:
            mx.add(strings(m, 8.4, rng, 0.8, 1.8, 2.0), t, 0.16, send="big", amt=0.5)
        mx.add(organ(ROOT[c], 8.2, rng, 1.0, 1.5, drawbars=(1, 0.5, 0.2, 0.1)), t, 0.5, send="big", amt=0.3)
        mx.add(sine(float(mtof(ROOT[c] - 12)), ns(8.6)) * env_adsr(ns(8.6), 1.0, 0.5, 0.9, 1.5), t, 0.25)
        if i >= 4:
            for m in CH[c][1:]:
                mx.add(choir(m + 12, 8.2, rng, "u" if i < 7 else "a", 3, 1.6, 1.8, morph_to="a" if i == 6 else None),
                       t, 0.22, send="big", amt=0.6)
        if i % 2 == 0:
            mx.add(bell(float(mtof(50)), 7.0, rng, 0.8, 0.7), t + 0.05, 0.10, p=-0.3, send="big", amt=0.6)
        if i >= 4:
            mx.add(taiko(rng, 55, 0.6, stick=0.4, hi=2200), t, 0.35, send="big", amt=0.35)
            mx.add(taiko(rng, 55, 0.35, stick=0.4, hi=2200), t + 4.0, 0.25, send="big", amt=0.35)
    mel = [  # (time, midi, dur)
        (16, 74, 3), (19, 72, 1), (20, 70, 2), (22, 69, 2),
        (24, 69, 2), (26, 73, 2), (28, 76, 3), (31, 74, 1),
        (32, 77, 4), (36, 76, 2), (38, 74, 2),
        (40, 72, 3), (43, 69, 1), (44, 72, 2), (46, 77, 2),
        (48, 79, 3), (51, 77, 1), (52, 74, 2), (54, 70, 2),
        (56, 69, 2), (58, 73, 2), (60, 76, 2), (62, 79, 2),
        (64, 77, 4), (68, 74, 4),
        (72, 76, 3), (75, 73, 3), (78, 69, 2),
    ]
    for t, m, d in mel:
        mx.add(solo(m, d * 0.98, rng, 0.25, 1.0, 0.8), t, 0.20, p=0.1, send="big", amt=0.55)
        if t >= 40:
            mx.add(choir(m - 12, d * 0.98, rng, "o", 2, 0.4, 1.0), t, 0.10, p=-0.2, send="big", amt=0.6)
    return mx.render(irs(rng, use=["big"]))


# ================================================================ refuge
def refuge_stems(rng):
    """Stems: main = organ, low strings, hurdy-gurdy drone, distant bell; hope = high strings + music box
    (the game fades 'hope' in as survivors are rescued)."""
    L = 96.0
    mx = Mix(L)
    prog = ["Dm", "Bb", "F", "C", "Gm", "Dm", "Bb", "A", "Dm", "F", "Gm", "Asus"]
    for i, c in enumerate(prog):
        t = i * 8.0
        for m in CH[c]:
            mx.add(organ(m, 8.3, rng, 0.8, 1.6, warble=0.0008, drawbars=(1, 0.5, 0.3, 0.12, 0, 0.05)), t, 0.22,
                   send="hall", amt=0.45)
        mx.stem = "hope"
        for m in CH[c][1:]:
            mx.add(strings(m + 12, 8.2, rng, 0.55, 2.2, 2.4, 4, 7), t, 0.09, send="hall", amt=0.5)
        mx.stem = "main"
        mx.add(strings(ROOT[c], 8.2, rng, 0.5, 1.5, 2.0, 3, 5), t, 0.10, send="hall", amt=0.3)
        if c == "Asus":
            for m in CH["A"]:
                mx.add(organ(m, 3.5, rng, 0.6, 1.2, drawbars=(1, 0.5, 0.3, 0.12)), t + 4.5, 0.15, send="hall", amt=0.45)
    g = gurdy(38, L, rng) + gurdy(45, L, rng) * 0.6
    mx.add(stereo(g) * np.array([1.0, 0.85]), 0, 0.12, send="hall", amt=0.3)
    # music box lines over the first and last thirds
    scale = {"Dm": [74, 77, 81, 86, 76], "Bb": [74, 77, 82, 86, 81], "F": [72, 77, 81, 84, 79],
             "C": [72, 76, 79, 84, 74], "Gm": [74, 79, 82, 86, 81], "A": [73, 76, 81, 85, 79],
             "Asus": [74, 76, 81, 86, 79]}
    rhythm = [0.0, 1.0, 2.0, 2.5, 3.0, 5.0, 6.0]
    mx.stem = "hope"
    for i, c in enumerate(prog):
        if i in (0, 1, 2, 3, 8, 9, 10, 11):
            pool = scale[c]
            last = None
            for r in rhythm:
                if rng.uniform() < 0.25:
                    continue
                m = pool[rng.integers(0, len(pool))]
                if m == last:
                    m = pool[0]
                last = m
                mx.add(music_box(m, rng), i * 8.0 + r + rng.uniform(-0.03, 0.03), 0.12, p=rng.uniform(-0.4, 0.4),
                       send="hall", amt=0.6)
    # middle third: a plucked (Karplus-Strong) lute arpeggiates the chords where the music box rests
    for i, c in enumerate(prog):
        if i in (4, 5, 6, 7):
            notes = [CH[c][0], CH[c][1] + 12, CH[c][2] + 12, CH[c][3] + 12, CH[c][2] + 12, CH[c][1] + 12]
            for j in range(12):
                m = notes[j % len(notes)]
                pl = ks_pluck(float(mtof(m)), 2.2, rng, 0.9965, 0.35, 4500) * env_exp(ns(2.2), 0.9)
                mx.add(pl, i * 8.0 + j * 0.66 + rng.uniform(-0.015, 0.015), 0.10 if j % 6 else 0.13,
                       p=(-0.35 + 0.7 * (j % 6) / 5), send="hall", amt=0.45)
    mx.stem = "main"
    for k in range(6):
        mx.add(bell(float(mtof(62 if k % 2 == 0 else 57)), 6.0, rng, 0.6, 0.7), k * 16.0 + 4.0, 0.05, p=0.5,
               send="hall", amt=1.0, dry=0.3)
    return mx.render_stems(irs(rng, use=["hall"]))


@sound("mus_refuge", kind="music", loop=True, norm=False)
def mus_refuge(rng, v):
    return stems("refuge", refuge_stems, -21)["main"]


@sound("mus_refuge_hope", kind="music", loop=True, norm=False, q=STEM_Q)
def mus_refuge_hope(rng, v):
    return stems("refuge", refuge_stems, -21)["hope"]


# ================================================================ woods beds
def woods(rng, root, flavor, L=96.0):
    """Stems: main = the biome bed; dread = extra dissonance, whispers and a doubled pulse that the
    game fades in as the run's dread rises."""
    mx = Mix(L)
    n = mx.n
    mx.add(drone_bed(root, L, rng), 0, 1.0, send="big", amt=0.25)
    mx.add(drone_bed(root + 12, L, rng, 0.4, 0.15, 500), 0, 0.35, send="big", amt=0.4)
    # dissonant bowed swells: three in the bed, the rest in the dread stem
    ints = [1, 6, 13, 18, 11]
    for k in range(11):
        mx.stem = "main" if k % 4 == 0 else "dread"
        t = k * L / 11 + rng.uniform(0, 3)
        m = root + 24 + ints[rng.integers(0, len(ints))]
        mx.add(bowed_metal(float(mtof(m)), rng.uniform(7, 11), rng, rng.uniform(1.5, 3.0)), t, 0.35,
               send="big", amt=0.8, dry=0.4)
    mx.stem = "dread"
    pulse_f = {"pines": 55, "crypt": 49, "flesh": 41.2, "site": 61.7, "barrow": 51.9, "parish": 43.65}[flavor]
    for k in range(int(L / 1.5)):
        mx.add(taiko(rng, pulse_f, 0.35 if k % 2 else 0.5, stick=0.25, hi=1600), k * 1.5 + 0.75, 0.16, send="big", amt=0.35)
    if flavor != "crypt":
        mx.add(whisper_choir(n, rng, L), 0, 0.16, send="big", amt=0.7, dry=0.25)
    for st in (L * 0.3, L * 0.8):
        for d in (0, 1, 6):
            k = ns(12.0)
            trem = (0.55 + 0.45 * np.sin(2 * np.pi * 7.5 * tvec(k + ns(3.0))))[:, None]
            mx.add(strings(root + 48 + d, 12.0, rng, 0.6, 4.0, 3.0, 3, 20) * trem, st, 0.05, send="big", amt=0.7)
    mx.stem = "main"
    if flavor == "pines":
        for k in range(int(L / 3.0)):
            if k % 8 in (5, 7):
                continue
            mx.add(taiko(rng, 55, 0.4, stick=0.25, hi=1600), k * 3.0, 0.22, send="big", amt=0.4)
        phr = [(76, 2.0), (74, 1.5), (72, 2.5), (69, 4.0)]
        for st in (18.0, 60.0):
            t = st
            for m, d in phr:
                mx.add(flute(m, d, rng), t, 0.18, p=-0.5 if st < 40 else 0.5, send="big", amt=1.0, dry=0.25)
                t += d
        wind = np.stack([fft_filter(pink(n, rng), band(200, 1200), True) for _ in range(2)], 1)
        wind *= (smooth_rand(n, 0.08, rng, True) ** 2)[:, None]
        mx.add(wind, 0, 0.12)
    elif flavor == "crypt":
        for m in (root + 12, root + 13, root + 19):
            mx.add(organ(m, L, rng, warble=0.0015, drawbars=(1, 0.4, 0.2, 0, 0, 0.08), loop=L), 0, 0.22,
                   send="cath", amt=0.6)
        mx.add(whisper_choir(n, rng, L), 0, 0.25, send="cath", amt=0.7, dry=0.3)
        for k in range(4):
            mx.add(bell(float(mtof(root + 12)), 9.0, rng, 1.0, 0.6), k * 24.0 + 2.0, 0.12, p=0.3,
                   send="cath", amt=0.9, dry=0.4)
        for k in range(int(L / 4.0)):
            mx.add(taiko(rng, 49, 0.3, stick=0.25, hi=1600), k * 4.0 + 0.5, 0.2, send="cath", amt=0.4)
    elif flavor == "flesh":
        f = loopf(float(mtof(root + 12)), L)
        grow = (saw(f, n) + saw(loopf(f * 1.006, L), n) + saw(loopf(f * 1.5 * 0.997, L), n) * 0.5)
        sweep = smooth_rand(n, 0.07, rng, True)
        tt = tvec(n)
        grow = tv_filter(grow, lambda t, fr: (1 / np.sqrt(1 + (fr[None, :] / (180 + 900 * np.interp(t, tt, sweep)[:, None] ** 2)) ** 4)),
                         2048, 512, circular=True)
        mx.add(stereo(grow) * np.array([1, 0.9]), 0, 0.12, send="big", amt=0.3)
        per = L / 40
        for k in range(40):
            mx.add(heartbeat(rng, 0.9 if k % 4 else 1.0), k * per, 0.45, send="big", amt=0.2)
        for k in range(4):
            mx.add(strings(root + 24, 10, rng, 0.5, 3, 4, 4, 18), k * 24 + 6, 0.08, send="big", amt=0.6)
            mx.add(strings(root + 25, 10, rng, 0.5, 3, 4, 4, 18), k * 24 + 8, 0.07, send="big", amt=0.6)
        src = fft_filter(white(ns(2.0), rng), band(200, 1500))
        mx.add(granular(src, n, rng, 12, (0.05, 0.25), (0.5, 1.2), 0.9), 0, 0.15, send="big", amt=0.4)
    elif flavor == "site":
        for k in range(int(L / 6.0)):
            mx.add(sine(880, ns(0.25)) * env_exp(ns(0.25), 0.06, 0.003), k * 6.0 + 1.0, 0.12, p=0.2,
                   send="big", amt=1.2, dry=0.3)
        for k in range(18):
            m = root + 36 + [0, 6, 12, 18, 7][rng.integers(0, 5)]
            mx.add(glass(float(mtof(m)), rng.uniform(3, 6), rng), rng.uniform(0, L), 0.18,
                   p=rng.uniform(-0.8, 0.8), send="big", amt=0.9, dry=0.4)
        st = fft_filter(white(ns(1.0), rng) * (rng.uniform(size=ns(1.0)) < 0.05), band(1000, 8000))
        mx.add(granular(st, n, rng, 8, (0.1, 0.5), (0.7, 1.4), 0.9), 0, 0.2, send="big", amt=0.5)
        hum = sine(loopf(120.0, L), n) * 0.5 + sine(loopf(180.0, L), n) * 0.3 + sine(loopf(240.0, L), n) * 0.2
        mx.add(hum * (0.6 + 0.4 * smooth_rand(n, 0.1, rng, True)), 0, 0.05)
    elif flavor == "barrow":
        f = loopf(float(mtof(root + 12)), L)
        fv = f * (1 + 0.003 * np.sin(2 * np.pi * loopf(0.2, L) * tvec(n)))
        src = saw(fv) * 0.6 + pulse(fv, None, 0.3) * 0.4
        src = fft_filter(src, lp(3000, 1), True) + fft_filter(white(n, rng), band(300, 6000), True) * 0.08
        morph = smooth_rand(n, 0.06, rng, True)
        throat = formant_morph(src, "u", "i", morph, 0.9, circular=True)
        throat = throat - throat.mean()
        mx.add(stereo(throat) * np.array([0.9, 1.0]), 0, 0.12, send="big", amt=0.5)
        for k in range(int(L / 3.2)):
            mx.add(tom(rng, 103.8, 0.5 if k % 2 else 0.8, stick=0.3, hi=1800), k * 3.2, 0.3, send="big", amt=0.35)
            if k % 4 == 3:
                mx.add(tom(rng, 155.6, 0.35, stick=0.3, hi=1800), k * 3.2 + 1.6, 0.25, send="big", amt=0.35)
        wind = np.stack([fft_filter(pink(n, rng), band(150, 900), True) for _ in range(2)], 1)
        wind *= (smooth_rand(n, 0.07, rng, True) ** 2)[:, None]
        mx.add(wind, 0, 0.12)
    elif flavor == "parish":
        prog = ["Fm", "Db", "Bbm", "Cmaj"] * 2
        for i, c in enumerate(prog):
            for m in CH[c]:
                mx.add(organ(m - 3 + 3, L / 8 + 0.3, rng, 1.5, 2.0, warble=0.006, drawbars=(1, 0.6, 0.2, 0.1)),
                       i * L / 8, 0.16, send="cath", amt=0.6)
        for k in range(6):
            mx.add(bell(float(mtof(53)), 8.0, rng, 0.8, 0.6), k * 16.0 + 9.0, 0.08, p=-0.4, send="cath", amt=1.0, dry=0.3)
        for st in (30.0, 78.0):
            for j, m in enumerate([77, 80, 84, 82, 80, 77, 79]):
                mx.add(resample(music_box(m, rng), 1.0 - 0.01 * j), st + j * 0.9, 0.07, p=0.6, send="cath", amt=0.9, dry=0.3)
        for k in range(int(L / 4.8)):
            mx.add(taiko(rng, 43.65, 0.3, stick=0.25, hi=1600), k * 4.8, 0.18, send="cath", amt=0.5)
    use = ["big", "cath"]
    return mx.render_stems(irs(rng, use=use))


WOODS = {"pines": (33, -23), "crypt": (31, -23), "flesh": (28, -22), "site": (35, -23), "barrow": (32, -23),
         "parish": (29, -23)}


def _reg_woods(b, root, rms):
    fn = lambda r: woods(r, root, b)  # noqa: E731

    def main(rng, v):
        return stems("woods_" + b, fn, rms)["main"]

    def dread(rng, v):
        return stems("woods_" + b, fn, rms)["dread"]
    sound("mus_" + b, kind="music", loop=True, norm=False)(main)
    sound("mus_%s_dread" % b, kind="music", loop=True, norm=False, q=STEM_Q)(dread)


for _b, (_root, _rms) in WOODS.items():
    _reg_woods(_b, _root, _rms)


# ================================================================ combat
def _drums(mx, rng, bar, t0, sixteenth, pat_big, pat_small, vel=1.0, fill=False, send="room"):
    for s in pat_big:
        mx.add(taiko(rng, 55.0 * rng.uniform(0.995, 1.005), vel * (1.0 if s == 0 else 0.8)), t0 + s * sixteenth, 0.55, send=send, amt=0.25)
    for s in pat_small:
        mx.add(tom(rng, [110.0, 146.8][s % 2] * rng.uniform(0.995, 1.005), vel * rng.uniform(0.5, 0.8)), t0 + s * sixteenth, 0.35,
               p=rng.uniform(-0.4, 0.4), send=send, amt=0.25)
    if fill:
        for s in (12, 13, 14, 15):
            mx.add(tom(rng, [196.0, 164.8, 146.8, 110.0][s - 12], vel * (0.6 + 0.1 * (s - 12))), t0 + s * sixteenth, 0.4,
                   p=(s - 13.5) * 0.3, send=send, amt=0.25)


def combat(rng, bpm, phrase, big, small, small_ph0, ost, accents, choir_from=1, ost_root=0):
    beat = 60.0 / bpm
    bar = beat * 4
    bars = 24
    L = bar * bars
    six = beat / 4
    mx = Mix(L)
    for b in range(bars):
        c = phrase[b % 8]
        ph = b // 8
        t0 = b * bar
        _drums(mx, rng, b, t0, six, big, small if ph else small_ph0, 1.0, fill=(b % 4 == 3))
        r = ROOT[c] + ost_root
        step = len(ost)
        for k, o in enumerate(ost):
            if o is None:
                continue
            vel = 1.0 if k in accents else 0.7
            note = brass(r + o, bar / step * 0.8, rng, False, 0.01, 0.08, 1.2, 0.6)
            mx.add(note, t0 + k * bar / step, 0.20 * vel, send="room", amt=0.2)
        if ph >= choir_from and b % 2 == 0:
            for m in CH[c][1:]:
                mx.add(choir(m + 12, bar * 2 * 0.95, rng, "a", 3, 0.8, 1.2), t0, 0.26, send="hall", amt=0.6)
        if ph >= 1 and b % 2 == 0:
            for m in (ROOT[c] + 12, ROOT[c] + 19):
                mx.add(brass(m, bar * 2 * 0.95, rng, True, rel=0.6, drive=1.8), t0, 0.22, send="hall", amt=0.4)
        if ph == 2:
            mx.add(brass(ROOT[c] + 24, beat * 0.6, rng, False, 0.01, 0.2, 2.0), t0, 0.18, send="hall", amt=0.3)
            if b % 2 == 1:
                mx.add(anvil(rng, 0.8), t0 + 3 * beat, 0.12, p=0.4, send="hall", amt=0.4)
        if ph == 0 and b % 2 == 0:
            for m in CH[c][1:]:
                mx.add(strings(m + 12, bar * 2 * 0.95, rng, 0.6, 1.5, 1.2), t0, 0.08, send="hall", amt=0.5)
    return mx.render(irs(rng, use=["room", "hall"]))


@sound("mus_combat", kind="music", loop=True, rms=-18)
def mus_combat(rng, v):
    return combat(rng, 96.0, ["Dm", "Dm", "Bb", "Bb", "C", "C", "A", "A"], [0, 6, 10], [3, 8, 12, 14], [8, 14],
                  [0, 0, 12, 0, 0, 12, 0, 7], (0, 3, 6))


@sound("mus_combat_2", kind="music", loop=True, rms=-18)
def mus_combat_2(rng, v):
    # descending lament (Dm-C-Bb-A), driving 16th ostinato with rests, choir from the start
    return combat(rng, 100.0, ["Dm", "Dm", "C", "C", "Bb", "Bb", "A", "A"], [0, 3, 8, 11], [6, 12, 14], [12],
                  [0, None, 0, 0, 12, None, 0, 0, 0, None, 0, 0, 7, None, 12, 7], (0, 4, 8, 12), choir_from=0)


@sound("mus_boss", kind="music", loop=True, rms=-17)
def mus_boss(rng, v):
    bpm = 120.0
    beat = 60.0 / bpm
    bar = beat * 4
    bars = 32
    L = bar * bars
    six = beat / 4
    mx = Mix(L)
    phrase = ["Dm", "Dm", "Eb", "Eb", "Dm", "Dm", "Bb", "Cmaj"]
    for b in range(bars):
        c = phrase[b % 8]
        ph = b // 8
        t0 = b * bar
        big = [0, 3, 6, 8, 11, 14] if ph % 2 else [0, 6, 8, 14]
        _drums(mx, rng, b, t0, six, big, [4, 10, 12, 15], 1.1, fill=(b % 8 == 7), send="room")
        r = ROOT[c] - 12 + 12
        for k in range(16):
            o = [0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 12, 0, 1, 0][k] if c in ("Dm",) else [0, 0, 12, 0][k % 4]
            vel = 1.0 if k % 4 == 0 else 0.65
            note = brass(r + o, six * 0.75, rng, False, 0.005, 0.05, 2.4, 0.7)
            mx.add(note, t0 + k * six, 0.18 * vel, send="room", amt=0.15)
        for s in (0, 6):
            mx.add(brass(ROOT[c] + 12, six * 3, rng, False, 0.01, 0.25, 2.6, 1.1), t0 + s * six, 0.20, send="hall", amt=0.3)
            mx.add(brass(ROOT[c] + 19, six * 3, rng, False, 0.01, 0.25, 2.6, 1.1), t0 + s * six, 0.14, send="hall", amt=0.3)
        if ph >= 1 and b % 2 == 0:
            notes = [62, 63, 69] if c in ("Dm", "Eb") else CH[c][1:]
            for m in notes:
                mx.add(choir(m + 12, bar * 2 * 0.95, rng, "a", 3, 0.5, 1.0), t0, 0.24, send="hall", amt=0.6)
        if ph in (1, 3) and b % 4 == 0:
            mx.add(brass(ROOT[c] + 12, bar * 4 * 0.95, rng, True, rel=0.8, drive=2.0), t0, 0.22, send="hall", amt=0.4)
        if b % 8 == 0:
            mx.add(bell(float(mtof(50)), 6.0, rng, 0.6, 0.8), t0, 0.16, p=-0.3, send="hall", amt=0.5)
            mx.add(anvil(rng, 1.0), t0, 0.10, p=0.4, send="hall", amt=0.4)
        if b % 8 == 7:
            for k in range(16):
                mx.add(tom(rng, 73.4, 0.3 + 0.04 * k), t0 + k * six, 0.25, send="room", amt=0.3)
    return mx.render(irs(rng, use=["room", "hall"]))


# ================================================================ stings
@sound("sting_death", kind="music", rms=-19)
def sting_death(rng, v):
    mx = Mix(9.0, loop=False)
    mx.add(taiko(rng, 36.7, 1.2, 3.0), 0.0, 0.7, send="big", amt=0.5)
    for t, m, d in [(0.0, 50, 1.4), (1.3, 45, 1.4), (2.6, 38, 3.0)]:
        mx.add(brass(m, d, rng, True, rel=1.0, drive=1.6), t, 0.3, send="big", amt=0.5)
    for m in (62, 63, 65, 69):
        mx.add(choir(m, 4.5, rng, "o", 3, 0.6, 2.5, morph_to="u"), 0.3, 0.2, send="big", amt=0.7)
    mx.add(bell(float(mtof(38)), 7.0, rng, 0.9, 0.6), 2.6, 0.18, send="big", amt=0.6)
    return mx.render(irs(rng, use=["big"]))


@sound("sting_victory", kind="music", rms=-19)
def sting_victory(rng, v):
    mx = Mix(10.0, loop=False)
    for m in CH["Dm"]:
        mx.add(choir(m + 12, 2.0, rng, "a", 3, 0.4, 0.8), 0.0, 0.32, send="big", amt=0.6)
        mx.add(strings(m, 2.0, rng, 0.8, 0.4, 0.8), 0.0, 0.08, send="big", amt=0.5)
    for m in CH["Bb"]:
        mx.add(choir(m + 12, 1.6, rng, "a", 3, 0.3, 0.8), 2.0, 0.36, send="big", amt=0.6)
        mx.add(strings(m, 1.6, rng, 0.9, 0.3, 0.8), 2.0, 0.1, send="big", amt=0.5)
    mx.add(taiko(rng, 55, 0.5), 0.0, 0.35, send="big", amt=0.4)
    mx.add(taiko(rng, 55, 0.6), 2.0, 0.35, send="big", amt=0.4)
    for m in CH["D"] + [74]:
        mx.add(choir(m + 12, 3.8, rng, "a", 3, 0.4, 2.5), 3.5, 0.2, send="big", amt=0.7)
        mx.add(strings(m, 3.8, rng, 0.9, 0.5, 2.5), 3.5, 0.1, send="big", amt=0.5)
    for i, m in enumerate([74, 78, 81, 86, 90]):
        mx.add(bell(float(mtof(m)), 3.0, rng, 0.3, 0.85), 3.5 + i * 0.12, 0.12, p=(i - 2) * 0.3, send="big", amt=0.6)
    mx.add(taiko(rng, 55, 0.9), 3.5, 0.5, send="big", amt=0.4)
    n = ns(5.0)
    sh = fft_filter(white(n, rng), band(5000, 14000)) * env_points(n, [(0, 0), (0.1, 1), (1, 0)])
    mx.add(np.stack([sh, np.roll(sh, 300)], 1), 3.5, 0.03, send="big", amt=0.5)
    return mx.render(irs(rng, use=["big"]))


@sound("sting_rescue", kind="music", rms=-21)
def sting_rescue(rng, v):
    """A survivor is freed: warm D-major lift with music box and soft choir."""
    mx = Mix(9.0, loop=False)
    for m in CH["Bb"]:
        mx.add(strings(m + 12, 1.8, rng, 0.7, 0.6, 1.0), 0.0, 0.10, send="hall", amt=0.5)
    for m in CH["D"]:
        mx.add(strings(m + 12, 3.5, rng, 0.8, 0.8, 2.5), 1.8, 0.11, send="hall", amt=0.5)
        mx.add(choir(m + 12, 3.5, rng, "o", 2, 0.8, 2.0), 1.8, 0.14, send="hall", amt=0.6)
    for i, m in enumerate([74, 78, 81, 86, 85, 81]):
        mx.add(music_box(m, rng), 0.25 + i * 0.32, 0.18, p=(i - 2.5) * 0.15, send="hall", amt=0.6)
    mx.add(bell(float(mtof(74)), 4.0, rng, 0.4, 0.8), 1.8, 0.08, send="hall", amt=0.7)
    return mx.render(irs(rng, use=["hall"]))


@sound("sting_boss_defeat", kind="music", rms=-19)
def sting_boss_defeat(rng, v):
    """Boss falls: one great toll, a low brass fall and a rising choir that settles on D."""
    mx = Mix(11.0, loop=False)
    mx.add(taiko(rng, 36.7, 1.3, 3.0), 0.0, 0.8, send="big", amt=0.5)
    mx.add(bell(float(mtof(38)), 9.0, rng, 1.0, 0.7), 0.0, 0.35, send="big", amt=0.6)
    for t, m, d in [(0.0, 50, 1.2), (1.1, 46, 1.4)]:
        mx.add(brass(m, d, rng, True, rel=1.0, drive=1.6), t, 0.25, send="big", amt=0.5)
    for m in CH["D"]:
        mx.add(choir(m + 12, 6.0, rng, "a", 3, 2.0, 3.0), 2.2, 0.2, send="big", amt=0.7)
        mx.add(strings(m, 6.0, rng, 0.7, 2.0, 3.0), 2.2, 0.08, send="big", amt=0.5)
    return mx.render(irs(rng, use=["big"]))
