"""Seamless stereo ambience loops. Everything is computed circularly (filters,
reverb, event placement wrap at the loop length) so the loop point is inaudible."""
import numpy as np

from common import sound
from dsp import *  # noqa: F401,F403
from sfx_defs import drop


def _gust(n, rng, rate):
    return smooth_rand(n, rate, rng, circular=True)


def _cricket(buf, rng, L, f, period, gain, p):
    n = buf.shape[0]
    t = 0.0
    act = _gust(n, rng, 0.05)
    while t < L:
        k = ns(0.012)
        s = sine(f, k) * np.hanning(k)
        pulses = np.zeros(ns(0.12))
        for j in range(rng.integers(2, 5)):
            place(pulses, s, ns(j * 0.025))
        i = ns(t)
        a = act[i % n]
        if a > 0.35:
            place(buf, pan(pulses * gain * (a - 0.35) * 1.5, p), i, True)
        t += period * rng.uniform(0.92, 1.08)


def _owl(rng):
    n = ns(2.2)
    y = np.zeros(n)
    for st, d in [(0.0, 0.35), (0.6, 0.18), (0.85, 0.18), (1.1, 0.6)]:
        k = ns(d)
        f = rng.uniform(360, 390) * env_points(k, [(0, 1.0), (0.3, 1.03), (1, 0.93)])
        s = (sine(f) + 0.2 * sine(f * 2)) * env_points(k, [(0, 0), (0.2, 1), (0.7, 0.8), (1, 0)])
        s += fft_filter(white(k, rng), bp(380, 0.3)) * 0.15 * env_swell(k, 0.3)
        place(y, s, ns(st))
    return fft_filter(y, lp(1800))


def _crow(rng):
    n = ns(1.6)
    y = np.zeros(n)
    t = 0.0
    for i in range(rng.integers(2, 4)):
        k = ns(rng.uniform(0.22, 0.3))
        f = rng.uniform(520, 650) * env_points(k, [(0, 0.9), (0.2, 1.05), (1, 0.8)])
        src = glottal(f, k, rng, 0.1, 0.4, 0.6) * (1 + 0.8 * np.sin(2 * np.pi * 70 * tvec(k)))
        s = formant(src, "a", 1.5) * env_points(k, [(0, 0), (0.08, 1), (0.7, 0.7), (1, 0)])
        place(y, s, ns(t))
        t += rng.uniform(0.35, 0.5)
    return fft_filter(y, lp(3500))


def _creak(rng, dur=1.6, lo=40, hi=110):
    k = ns(dur)
    rate = lo + (hi - lo) * smooth_rand(k, 1.5, rng)
    ph = np.cumsum(rate / SR)
    imp = np.diff(np.floor(ph), prepend=0) * rng.uniform(0.5, 1.0, k)
    c = fft_filter(imp, peaks([300, 650, 1200], [0.12, 0.12, 0.1], [1, 0.7, 0.4]))
    return c * env_swell(k, 0.5, 0.8)


@sound("amb_forest", kind="amb", loop=True, rms=-27)
def amb_forest(rng, v):
    L = 64.0
    n = ns(L)
    g = _gust(n, rng, 0.12)
    g2 = np.roll(g, ns(0.7)) * 0.7 + _gust(n, rng, 0.2) * 0.3
    out = np.zeros((n, 2))
    for c, gg in enumerate((g, g2)):
        nz = pink(n, rng)
        low = fft_filter(nz, band(70, 380), True) * (0.35 + 0.65 * gg)
        mid = fft_filter(nz, band(300, 1500), True) * (gg ** 1.6) * 0.8
        hi_ = fft_filter(nz, band(1500, 7000), True) * (gg ** 2.6) * 0.35
        whis = fft_filter(white(n, rng), peaks([880 + c * 40, 1310], [0.025, 0.02], [1, 0.6]), True) * (gg ** 3.5) * 0.4
        out[:, c] = low + mid + hi_ + whis
    bugs = np.zeros((n, 2))
    for i, f in enumerate([4300, 4700, 5100, 4500]):
        _cricket(bugs, rng, L, f, rng.uniform(0.5, 0.8), 0.22, rng.uniform(-0.8, 0.8))
    ev = np.zeros((n, 2))
    place(ev, pan(_owl(rng) * 0.22, -0.6), ns(9.0), True)
    place(ev, pan(_owl(rng) * 0.16, 0.5), ns(41.0), True)
    place(ev, pan(_crow(rng) * 0.12, 0.7), ns(26.0), True)
    place(ev, pan(_creak(rng) * 0.2, -0.3), ns(17.5), True)
    place(ev, pan(_creak(rng, 2.2) * 0.15, 0.4), ns(53.0), True)
    ir = make_ir(1.4, 0.02, 0.4, rng, er=6, er_spread=0.08)
    ev = reverb(ev, ir, wet=0.7, dry=0.5, circular=True)
    bugs = reverb(bugs, ir, wet=0.35, dry=1.0, circular=True)
    return out + bugs + ev


def _drip(rng):
    k = ns(0.12)
    f0 = rng.uniform(900, 2000)
    f = f0 * np.minimum(1.0 + tvec(k) / 0.012, 2.0)
    s = sine(f) * env_exp(k, rng.uniform(0.02, 0.05), 0.0005)
    s[:ns(0.002)] += white(ns(0.002), rng) * 0.3
    return s


@sound("amb_cave", kind="amb", loop=True, rms=-28)
def amb_cave(rng, v):
    L = 60.0
    n = ns(L)
    out = np.zeros((n, 2))
    for c in range(2):
        r = fft_filter(brown(n, rng), lp(140), True) * (0.6 + 0.4 * _gust(n, rng, 0.07))
        air = fft_filter(white(n, rng), peaks([178, 262, 540], [0.04, 0.04, 0.05], [1, 0.7, 0.3]), True)
        air *= _gust(n, rng, 0.05) ** 2 * 0.5
        out[:, c] = r + air
    dr = np.zeros((n, 2))
    t = 0.0
    while t < L:
        place(dr, pan(_drip(rng) * rng.uniform(0.08, 0.3), rng.uniform(-0.9, 0.9)), ns(t), True)
        t += rng.exponential(1.5) + 0.15
    for i in range(int(L / 3.75)):
        place(dr, pan(_drip(rng) * 0.25, 0.35), ns(i * 3.75 + 0.4), True)
    trickle = fft_filter(white(n, rng), band(1200, 4500), True)
    trickle *= (smooth_rand(n, 25, rng, True) ** 4) * 0.25
    clatter = np.zeros((n, 2))
    for st in (22.0, 47.0):
        y = np.zeros(ns(1.0))
        for i in range(8):
            k = ns(0.06)
            place(y, fft_filter(white(k, rng), band(500, 4000)) * env_exp(k, 0.01) * rng.uniform(0.1, 0.4), ns(rng.exponential(0.15)))
        place(clatter, pan(y, rng.uniform(-0.7, 0.7)), ns(st), True)
    ir = make_ir(3.2, 0.04, 0.35, rng, er=14, er_spread=0.1)
    wet = reverb(dr + clatter + pan(trickle, -0.7) * 0.5, ir, wet=0.9, dry=0.35, circular=True)
    return out + wet


def _squelch(rng, dur=None):
    k = ns(dur or rng.uniform(0.15, 0.4))
    c0, c1 = rng.uniform(600, 1500), rng.uniform(180, 400)
    T = k / SR
    s = tv_filter(white(k, rng), lambda t, f: bp((c0 * (c1 / c0) ** np.clip(t / T, 0, 1))[:, None], 0.3)(f), 512, 128)
    return s * env_swell(k, 0.3)


@sound("amb_flesh", kind="amb", loop=True, rms=-25)
def amb_flesh(rng, v):
    L = 48.0
    n = ns(L)
    beats = 45
    per = L / beats
    out = np.zeros((n, 2))
    hb = np.zeros(n)
    for i in range(beats):
        k = ns(0.35)
        lub = drop(75, 42, k, 0.03) * env_exp(k, 0.09, 0.004) + fft_filter(white(k, rng), band(90, 380)) * env_exp(k, 0.05, 0.004) * 0.6
        dub = drop(85, 48, k, 0.03) * env_exp(k, 0.07, 0.004) * 0.7 + fft_filter(white(k, rng), band(100, 420)) * env_exp(k, 0.04, 0.004) * 0.4
        a = 0.8 + 0.2 * np.sin(2 * np.pi * i / beats * 3)
        place(hb, lub * a, ns(i * per), True)
        place(hb, dub * a, ns(i * per + 0.29), True)
    out += stereo(hb) * 0.9
    wet = np.zeros((n, 2))
    t = 0.0
    while t < L:
        place(wet, pan(_squelch(rng) * rng.uniform(0.1, 0.35), rng.uniform(-0.8, 0.8)), ns(t), True)
        t += rng.exponential(0.9) + 0.1
    for i in range(40):
        k = ns(rng.uniform(0.03, 0.07))
        f = rng.uniform(120, 300) * np.geomspace(1, rng.uniform(1.6, 2.4), k)
        place(wet, pan(sine(f) * np.hanning(k) * 0.25, rng.uniform(-0.6, 0.6)), ns(rng.uniform(0, L)), True)
    drone = np.zeros((n, 2))
    for c in range(2):
        tt = tvec(n)
        f = loopf(41.2, L) * (1 + 0.01 * np.sin(2 * np.pi * loopf(0.13 + 0.05 * c, L) * tt))
        f2 = loopf(41.2 * 1.5 * 1.004, L) * (1 + 0.01 * np.sin(2 * np.pi * loopf(0.09, L) * tt))
        s = saw(f) + 0.6 * saw(f2)
        m = smooth_rand(n, 0.1, rng, True)
        drone[:, c] = formant_morph(s, "o", "a", m, 0.6, circular=True) * 0.15
    ir = make_ir(0.9, 0.008, 0.3, rng, er=10, er_spread=0.03)
    return reverb(out + wet + drone, ir, wet=0.35, dry=1.0, circular=True)


@sound("amb_campfire", kind="amb", loop=True, rms=-24)
def amb_campfire(rng, v):
    L = 40.0
    n = ns(L)
    out = np.zeros((n, 2))
    flick = smooth_rand(n, 1.5, rng, True)
    for c in range(2):
        roar = fft_filter(pink(n, rng), band(60, 450), True) * (0.5 + 0.5 * flick) * 0.9
        hiss = fft_filter(white(n, rng), band(2500, 9000), True) * (0.3 + 0.7 * smooth_rand(n, 3, rng, True)) * 0.08
        out[:, c] = roar + hiss
    pops = np.zeros((n, 2))
    t = 0.0
    while t < L:
        burst_n = rng.integers(1, 5)
        p = rng.uniform(-0.5, 0.5)
        for j in range(burst_n):
            k = ns(0.04)
            big = rng.uniform() < 0.12
            lo, hi = (500, 2500) if big else (1500, 7000)
            s = fft_filter(white(k, rng), band(lo, hi)) * env_exp(k, 0.006 if big else 0.0015, 0.0002)
            place(pops, pan(s * rng.uniform(0.2, 1.0) * (1.6 if big else 0.8), p + rng.uniform(-0.1, 0.1)),
                  ns(t + j * rng.uniform(0.01, 0.05)), True)
        t += rng.exponential(0.22)
    logs = np.zeros((n, 2))
    for st in (13.0, 31.0):
        k = ns(0.8)
        y = fft_filter(white(k, rng), band(150, 1500)) * env_exp(k, 0.12, 0.01) * 0.5
        y += drop(120, 60, k, 0.03) * env_exp(k, 0.08) * 0.3
        for i in range(10):
            place(y, fft_filter(white(ns(0.03), rng), band(1500, 6000)) * env_exp(ns(0.03), 0.003) * 0.6, ns(rng.uniform(0, 0.7)))
        place(logs, pan(y, rng.uniform(-0.3, 0.3)), ns(st), True)
    ir = make_ir(0.6, 0.005, 0.5, rng, er=6, er_spread=0.03)
    return reverb(out + pops + logs, ir, wet=0.2, dry=1.0, circular=True)


@sound("amb_site", kind="amb", loop=True, rms=-27)
def amb_site(rng, v):
    L = 48.0
    n = ns(L)
    f = loopf(60.0, L)
    buzz = pulse(f, n, 0.1) * 0.5 + saw(f * 2, n) * 0.3
    buzz = fft_filter(buzz, band(100, 3000), True) * 0.25 * (0.7 + 0.3 * smooth_rand(n, 0.3, rng, True))
    vent = np.stack([fft_filter(pink(n, rng), band(150, 2500), True) for _ in range(2)], 1) * 0.35
    flick = np.zeros((n, 2))
    t = 0.0
    while t < L:
        k = ns(rng.uniform(0.2, 1.2))
        s = fft_filter(white(k, rng), band(2000, 9000)) * (rng.uniform(size=k) < 0.03) * 3.0 * env_swell(k, 0.5)
        place(flick, pan(s * 0.4, rng.uniform(-0.8, 0.8)), ns(t), True)
        t += rng.exponential(5.0) + 1.0
    clank = np.zeros((n, 2))
    for st in (7.0, 23.5, 38.0):
        k = ns(2.0)
        s = partials(rng.uniform(150, 260), k, [1, 2.32, 3.86, 5.1], [0.5, 0.35, 0.2, 0.1], [0.8, 0.5, 0.3, 0.2], rng)
        place(clank, pan(s * 0.25, rng.uniform(-0.8, 0.8)), ns(st), True)
    ir = make_ir(2.2, 0.03, 0.4, rng, er=12, er_spread=0.08)
    return stereo(buzz) + vent + reverb(flick + clank, ir, wet=0.8, dry=0.4, circular=True)
