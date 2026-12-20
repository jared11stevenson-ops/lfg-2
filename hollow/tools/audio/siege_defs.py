"""v0.5 Night Siege audio (nightart): the refuge bell, The Knocker's knocks, the wave horn, the dawn peal,
the night siege loop, The Knocker's theme and the refuge's night ambience. All synthesised here."""
import numpy as np

from common import sound
from dsp import *  # noqa: F401,F403
from music_defs import Mix, irs, CH, ROOT, taiko, tom, strings, solo, choir, brass, organ, bowed_metal, glass, gurdy, drone_bed
from amb_defs import _gust, _cricket, _owl, _creak
from sfx_defs import ir, verb, burst, drop


# ================================================================ instruments
def wood_knock(rng, f=92.0, vel=1.0, dur=0.6):
    """A knuckle on heavy timber: a short hollow body ring, a hard click and a dull thud under it."""
    n = ns(dur)
    f = f * rng.uniform(0.97, 1.03)
    body = partials(f, n, [1, 2.31, 3.86, 5.3], [1.0, 0.5, 0.28, 0.14], [0.11, 0.05, 0.03, 0.018], rng)
    click = burst(n, rng, 500, 4500, 0.004) * 0.9
    thud = drop(f * 1.7, f * 0.75, n, 0.018) * env_exp(n, 0.07) * 0.9
    grit = fft_filter(white(n, rng), band(150, 900)) * env_exp(n, 0.03, 0.0005) * 0.5
    return softclip((body + click + thud + grit) * vel * 1.4, 1.6)


def howl(rng, f0=330.0, dur=3.0):
    """A far-off animal howl: a rising then sagging glide through a vowel, heard through trees."""
    n = ns(dur)
    t = tvec(n)
    f = f0 * env_points(n, [(0, 0.8), (0.25, 1.05), (0.7, 1.0), (1, 0.7)]) * (1 + 0.006 * np.sin(2 * np.pi * 5.5 * t))
    src = saw(f) * 0.5 + sine(f) * 0.5
    v = formant_morph(src, "u", "o", np.linspace(0, 1, n) ** 0.7, 1.0)
    return fft_filter(v, lp(1800)) * env_swell(n, 0.35, 1.5)


# ================================================================ sfx
@sound("siege_bell", 1, loud=-12)
def siege_bell(rng, v):
    """The refuge bell called three times: night is coming."""
    n = ns(10.0)
    y = np.zeros(n)
    for k, t in enumerate((0.0, 2.3, 4.6)):
        place(y, bell(float(mtof(43)) * (1.0 + 0.002 * k), 5.4, rng, 0.85, 0.75) * (1.0 - 0.08 * k), ns(t))
    # the rope and yoke creak before each stroke
    for t in (0.0, 2.3, 4.6):
        place(y, fft_filter(white(ns(0.25), rng), band(300, 1500)) * env_swell(ns(0.25), 0.7) * 0.08, max(0, ns(t - 0.22)))
    return reverb(y, ir("big"), 0.42)


@sound("knock", 3, loud=-11)
def knock(rng, v):
    """The Knocker: three slow knocks on the palisade (variant 3: two, then one late)."""
    n = ns(2.6)
    y = np.zeros(n)
    times = {1: (0.0, 0.44, 0.88), 2: (0.0, 0.5, 1.0), 3: (0.0, 0.42, 1.35)}[v]
    for k, t in enumerate(times):
        vel = (1.0, 0.85, 1.1)[k]
        place(y, wood_knock(rng, 88.0 - 4 * k, vel), ns(t))
        place(y, drop(52, 38, ns(0.5), 0.05) * env_exp(ns(0.5), 0.12) * 0.5 * vel, ns(t))   # felt more than heard
    return verb(y, "hall", 0.22)


@sound("wave_horn", 2, loud=-11)
def wave_horn(rng, v):
    """An old horn blown from the watch: the next wave is coming out of the trees."""
    n = ns(4.2)
    f0 = float(mtof(45 if v == 1 else 43))
    f = f0 * env_points(n, [(0, 0.9), (0.08, 1.0), (0.62, 1.0), (0.7, 0.985), (1, 0.95)]) * (1 + 0.004 * np.sin(2 * np.pi * 4.6 * tvec(n)))
    s = saw(f) + saw(f * 1.004) * 0.7 + sine(f * 0.5) * 0.4
    e = env_points(n, [(0, 0), (0.07, 0.85), (0.3, 1.0), (0.6, 0.9), (0.72, 0.0), (1, 0)])
    T = n / SR
    tt = np.linspace(0, T, n)

    def g(tf, fr):
        ev = np.interp(tf, tt, e)[:, None]
        fc = f0 * (1.5 + 7.0 * ev ** 2)
        return 1.0 / np.sqrt(1.0 + (fr[None, :] / fc) ** 4)
    y = tv_filter(s, g, 2048, 512)
    y = formant(y, "o", 0.9) * 0.6 + y * 0.5
    y = softclip(y * e * 1.6, 1.8)
    y += fft_filter(white(n, rng), band(600, 3000)) * e * 0.03     # breath
    hit = np.zeros(n)
    place(hit, taiko(rng, 48.0, 1.0, 2.0) * 0.5, 0)
    return reverb(y + hit, ir("big"), 0.45)


@sound("dawn_bell", 1, loud=-12)
def dawn_bell(rng, v):
    """Dawn: the small bells peal down, the big bell answers once, warm and open."""
    n = ns(8.0)
    y = np.zeros(n)
    peal = [69, 66, 64, 62, 69, 66, 64, 62]
    for k, m in enumerate(peal):
        place(y, bell(float(mtof(m)), 3.5, rng, 0.45, 0.9) * (0.5 if k < 4 else 0.42), ns(0.32 * k))
    place(y, bell(float(mtof(50)), 6.0, rng, 0.8, 0.8) * 0.8, ns(2.7))
    return reverb(y, ir("big"), 0.38)


# ================================================================ music
@sound("mus_siege", kind="music", loop=True, rms=-18)
def mus_siege(rng, v):
    """Night siege: a hurdy-gurdy drone the refuge keeps against the dark, taiko like a pulse at the gate,
    a low string ostinato, the bell at every phrase, knocks in the off-beats, choir and a fiddle lament later."""
    bpm = 88.0
    beat = 60.0 / bpm
    bar = beat * 4
    bars = 24
    L = bar * bars
    six = beat / 4
    mx = Mix(L)
    phrase = ["Gm", "Gm", "Eb", "D", "Gm", "Gm", "Bb", "A"]
    mx.add(gurdy(43, L, rng, 0.16), 0, 1.0, send="hall", amt=0.2)
    mx.add(drone_bed(31, L, rng, 0.2, 0.25, 220.0), 0, 0.5)
    lament = [74, 72, 70, 69, 70, 67, 69, None]
    for b in range(bars):
        c = phrase[b % 8]
        ph = b // 8
        t0 = b * bar
        # pulse: the heart of the refuge (heavier each phrase)
        for s, a in ((0, 1.0), (6, 0.7)) + (((10, 0.6),) if ph >= 1 else ()):
            mx.add(taiko(rng, 52.0 * rng.uniform(0.995, 1.005), a), t0 + s * six, 0.5, send="room", amt=0.25)
        if ph >= 1:
            for s in (12, 14):
                mx.add(tom(rng, 110.0 * rng.uniform(0.99, 1.01), 0.55), t0 + s * six, 0.3, p=rng.uniform(-0.4, 0.4), send="room", amt=0.25)
        # knocks answering from outside the wall on beat 4 of every other bar
        if b % 2 == 1:
            for k, s in enumerate((12, 13, 14)):
                mx.add(stereo(wood_knock(rng, 96.0 - 6 * k, 0.6)), t0 + s * six, 0.32, p=0.5, send="hall", amt=0.35)
        # low string ostinato in eighths: root, root, fifth, root
        r = ROOT[c] + 12
        for k in range(8):
            o = [0, 0, 7, 0, 0, 0, 10, 7][k]
            mx.add(strings(r + o, beat * 0.42, rng, 0.7, 0.02, 0.18, 4, 7.0), t0 + k * beat / 2, 0.22 * (1.0 if k % 4 == 0 else 0.75), send="room", amt=0.2)
        if b % 8 == 0:
            mx.add(bell(float(mtof(43)), 6.0, rng, 0.8, 0.75), t0, 0.2, p=-0.2, send="hall", amt=0.5)
        if ph >= 1 and b % 2 == 0:
            for m in CH[c][1:]:
                mx.add(choir(m + 12, bar * 2 * 0.95, rng, "o", 3, 0.9, 1.2), t0, 0.2, send="hall", amt=0.6)
        if ph == 0 and b % 2 == 0:
            for m in CH[c][1:]:
                mx.add(strings(m + 12, bar * 2 * 0.95, rng, 0.5, 1.6, 1.4), t0, 0.07, send="hall", amt=0.5)
        if ph == 2:
            m = lament[b % 8]
            if m is not None:
                mx.add(stereo(solo(m, bar * 0.9, rng, 0.2, 0.6, 0.9)), t0, 0.16, p=0.1, send="hall", amt=0.45)
            if b % 2 == 0:
                mx.add(brass(ROOT[c] + 12, bar * 2 * 0.9, rng, True, rel=0.6, drive=1.6), t0, 0.16, send="hall", amt=0.4)
    return mx.render(irs(rng, use=["room", "hall"]))


@sound("mus_knocker", kind="music", loop=True, rms=-18)
def mus_knocker(rng, v):
    """The Knocker: slow. Every bar it knocks three times and then waits. An organ cluster that will not resolve,
    a choir sinking from o to u, bowed iron and glass; the second half the drums stop waiting."""
    bpm = 66.0
    beat = 60.0 / bpm
    bar = beat * 4
    bars = 16
    L = bar * bars
    six = beat / 4
    mx = Mix(L)
    mx.add(organ(38, L, rng, warble=0.002, loop=L), 0, 0.5, send="hall", amt=0.3)
    mx.add(organ(39, L, rng, warble=0.003, loop=L), 0, 0.28, p=0.3, send="hall", amt=0.3)
    mx.add(drone_bed(26, L, rng, 0.15, 0.3, 160.0), 0, 0.7)
    for b in range(bars):
        t0 = b * bar
        late = b >= 8
        # knock, knock, knock ... (the wait is the music)
        for k, s in enumerate((0, 3, 6)):
            mx.add(stereo(wood_knock(rng, 80.0 - 5 * k, 1.0)), t0 + s * six, 0.5, send="hall", amt=0.4)
            mx.add(taiko(rng, 41.0, 0.9 if k < 2 else 1.1, 2.2), t0 + s * six, 0.45, send="hall", amt=0.3)
        if late:
            for s in (10, 12, 13, 14):
                mx.add(tom(rng, [98.0, 110.0, 123.0, 82.0][s % 4], 0.6), t0 + s * six, 0.3, p=rng.uniform(-0.5, 0.5), send="room", amt=0.3)
        if b % 2 == 0:
            for m in ([62, 63, 68] if b % 4 == 0 else [61, 62, 67]):
                mx.add(choir(m, bar * 2 * 0.95, rng, "o", 3, 1.2, 1.4, morph_to="u"), t0, 0.22, send="hall", amt=0.7)
        if b % 4 == 2:
            mx.add(bowed_metal(float(mtof(74)), bar * 2, rng, 2.8, 1.414), t0, 0.35, p=-0.4, send="hall", amt=0.6)
        if b % 4 == 3:
            mx.add(stereo(glass(float(mtof(87)), bar, rng)), t0 + beat * 2, 0.2, p=0.5, send="hall", amt=0.7)
        if late and b % 2 == 0:
            mx.add(brass(38, bar * 2 * 0.9, rng, True, rel=0.8, drive=2.2), t0, 0.22, send="hall", amt=0.4)
            mx.add(brass(44, bar * 2 * 0.9, rng, True, rel=0.8, drive=2.2), t0, 0.15, send="hall", amt=0.4)
        if b % 8 == 0:
            mx.add(bell(float(mtof(31)), 7.0, rng, 0.9, 0.6), t0, 0.22, send="hall", amt=0.5)
    return mx.render(irs(rng, use=["room", "hall"]))


# ================================================================ ambience
@sound("amb_night_refuge", kind="amb", loop=True, rms=-26)
def amb_night_refuge(rng, v):
    """Siege night in the refuge: wind in the stakes, the palisade creaking, an owl, wolves far off, a few
    crickets that have not given up, and now and then something quiet knocking out in the trees."""
    L = 48.0
    n = ns(L)
    out = np.zeros((n, 2))
    for c in range(2):
        w = fft_filter(pink(n, rng), band(80, 900), True) * (0.35 + 0.65 * smooth_rand(n, 0.12, rng, True)) * 0.5
        whistle = fft_filter(white(n, rng), bp(900 + 300 * c, 0.15), True) * smooth_rand(n, 0.2, rng, True) ** 3 * 0.12
        out[:, c] = w + whistle
    for k in range(7):
        place(out, pan(_creak(rng, rng.uniform(1.0, 2.0), 45, 120) * 0.5, rng.uniform(-0.8, 0.8)), ns(rng.uniform(0, L - 2)), True)
    for t in (9.0, 31.0):
        place(out, pan(_owl(rng) * 0.35, rng.uniform(-0.7, 0.7)), ns(t), True)
    hw = np.zeros((n, 2))
    for t, f in ((4.0, 340.0), (5.2, 300.0), (24.0, 380.0)):
        place(hw, pan(howl(rng, f, rng.uniform(2.5, 3.5)) * 0.3, rng.uniform(-0.9, 0.9)), ns(t), True)
    far = make_ir(3.0, 0.08, 0.6, rng, er=10, er_spread=0.15)
    out += reverb(fft_filter(hw, lp(1200), True), far, wet=0.6, dry=0.4, circular=True)
    for p_, f_, per in ((-0.6, 4300, 0.9), (0.5, 3900, 1.3)):
        _cricket(out, rng, L, f_, per, 0.03, p_)
    kn = np.zeros((n, 2))
    for t in (17.0, 40.5):
        for k, dt in enumerate((0.0, 0.5, 1.0)):
            place(kn, pan(wood_knock(rng, 84.0, 0.6) * 0.25, 0.6 if t < 20 else -0.6), ns(t + dt), True)
    out += reverb(fft_filter(kn, lp(900), True), far, wet=0.7, dry=0.3, circular=True)
    return out
