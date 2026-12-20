"""One-shot sound effects (mono unless noted). All synthesised from scratch."""
import numpy as np

from common import sound
from dsp import *  # noqa: F401,F403

_IR = {}


def ir(kind):
    if kind not in _IR:
        r = np.random.default_rng(99 + len(_IR))
        _IR[kind] = {
            "room": lambda: make_ir(0.45, 0.004, 0.4, r, er=8, er_spread=0.025),
            "hall": lambda: make_ir(1.6, 0.012, 0.45, r),
            "cave": lambda: make_ir(2.6, 0.03, 0.35, r, er=14, er_spread=0.09),
            "big": lambda: make_ir(3.5, 0.03, 0.4, r, er=12, er_spread=0.1),
        }[kind]()
    return _IR[kind]


def verb(x, kind, wet):
    return mono(reverb(x, ir(kind), wet=wet))


def burst(n, rng, lo, hi, tau, att=0.0005):
    return fft_filter(white(n, rng), band(lo, hi)) * env_exp(n, tau, att)


def drop(f0, f1, n, tau):
    """Sine whose pitch glides exponentially f0 -> f1."""
    t = tvec(n)
    f = f1 + (f0 - f1) * np.exp(-t / tau)
    return sine(f)


def crackles(n, rng, rate, lo=1500, hi=7000, decay=0.003, amp_env=None):
    """Sparse filtered impulses (fire crackle, grit, ice)."""
    imp = np.zeros(n)
    k = int(rate * n / SR)
    pos = rng.integers(0, n, k)
    imp[pos] = rng.uniform(-1, 1, k) * rng.uniform(0.2, 1.0, k) ** 2
    y = fft_filter(imp, band(lo, hi))
    kern = np.exp(-tvec(ns(decay * 6)) / decay)
    y = np.convolve(y, kern)[:n]
    if amp_env is not None:
        y *= amp_env
    return y


def whoosh(n, rng, f0, f1, f2, sigma=0.45, peak=0.45):
    """Band-passed noise whose centre sweeps f0 -> f1 -> f2 under a swell envelope."""
    x = white(n, rng)
    T = n / SR

    def g(t, f):
        u = np.clip(t / T, 0, 1)[:, None]
        c = np.where(u < peak, f0 * (f1 / f0) ** (u / peak), f1 * (f2 / f1) ** ((u - peak) / (1 - peak)))
        return np.exp(-0.5 * (np.log2(np.maximum(f, 1) / c) / sigma) ** 2)
    y = tv_filter(x, g, 1024, 256)
    return y * env_swell(n, peak, 1.6)


# ============================================================== footsteps
@sound("step_dirt", 4, loud=-17, fmt="wav")
def step_dirt(rng, v):
    n = ns(0.22)
    heel = burst(n, rng, 100, 900, 0.025) * 1.0
    thud = drop(130, 75, n, 0.015) * env_exp(n, 0.03) * 0.35
    grit = crackles(n, rng, 900, 1500, 6000, 0.002, env_exp(n, 0.06)) * 0.9
    toe = np.zeros(n)
    place(toe, burst(ns(0.1), rng, 200, 2500, 0.02) * 0.45, ns(rng.uniform(0.035, 0.06)))
    leaves = burst(n, rng, 2000, 8000, 0.05) * 0.12
    return heel + thud + grit + toe + leaves


@sound("step_stone", 4, loud=-17, fmt="wav")
def step_stone(rng, v):
    n = ns(0.3)
    click = burst(n, rng, 1200, 5000, 0.006) * 0.9
    tap = drop(260 + rng.uniform(-30, 30), 160, n, 0.01) * env_exp(n, 0.025) * 0.5
    low = burst(n, rng, 80, 400, 0.02) * 0.6
    grit = crackles(n, rng, 500, 2500, 9000, 0.0015, env_exp(n, 0.04)) * 0.6
    toe = np.zeros(n)
    place(toe, burst(ns(0.05), rng, 1500, 6000, 0.006) * 0.4, ns(rng.uniform(0.04, 0.07)))
    return verb(click + tap + low + grit + toe, "room", 0.25)


@sound("step_flesh", 3, loud=-17, fmt="wav")
def step_flesh(rng, v):
    n = ns(0.32)
    x = white(n, rng)
    T = n / SR
    sq = tv_filter(x, lambda t, f: bp(1400 * (0.25 ** np.clip(t / 0.15, 0, 1))[:, None] + 250, 0.35)(f), 512, 128)
    sq *= env_exp(n, 0.06, 0.004)
    thud = drop(130, 70, n, 0.02) * env_exp(n, 0.04) * 0.4
    bub = np.zeros(n)
    for i in range(rng.integers(2, 5)):
        m = ns(rng.uniform(0.012, 0.03))
        f = np.linspace(rng.uniform(300, 600), rng.uniform(800, 1400), m)
        place(bub, sine(f) * np.hanning(m) * 0.35, ns(rng.uniform(0.03, 0.2)))
    return sq * 1.2 + thud + bub


# ============================================================== swings
@sound("swing_blade", 3, fmt="wav")
def swing_blade(rng, v):
    n = ns(0.26 + rng.uniform(-0.03, 0.03))
    w = whoosh(n, rng, 700, 2600 + rng.uniform(-300, 300), 900, 0.4, 0.42)
    shing = partials(rng.uniform(2800, 3400), n, [1, 1.47, 2.13], [0.08, 0.05, 0.03], [0.08, 0.06, 0.04], rng)
    shing *= env_swell(n, 0.4, 1)
    return w + shing


@sound("swing_blunt", 3, fmt="wav")
def swing_blunt(rng, v):
    n = ns(0.34 + rng.uniform(-0.03, 0.03))
    w = whoosh(n, rng, 180, 700 + rng.uniform(-80, 80), 260, 0.55, 0.5)
    rumble = burst(n, rng, 50, 220, 0.2) * env_swell(n, 0.5) * 0.5
    return w + rumble


# ============================================================== impacts
@sound("hit_flesh", 4, fmt="wav")
def hit_flesh(rng, v):
    n = ns(0.32)
    thump = drop(190, 85, n, 0.015) * env_exp(n, 0.045, 0.001) * 0.7
    smack = burst(n, rng, 250, 1200, 0.03) * 0.8
    splat = burst(n, rng, 600, 3200, 0.05) * 0.9 + smack
    wet = np.zeros(n)
    for i in range(rng.integers(3, 7)):
        m = ns(rng.uniform(0.01, 0.025))
        f = np.linspace(rng.uniform(400, 900), rng.uniform(1200, 2200), m)
        place(wet, sine(f) * np.hanning(m) * rng.uniform(0.1, 0.25), ns(rng.uniform(0.01, 0.12)))
    crack = burst(n, rng, 2500, 9000, 0.004) * 0.5
    y = thump + splat + wet + crack
    return softclip(y * 1.5, 1.5)


@sound("hit_blunt", 3, fmt="wav")
def hit_blunt(rng, v):
    n = ns(0.35)
    thump = drop(160, 70, n, 0.02) * env_exp(n, 0.05, 0.001) * 0.8
    body = burst(n, rng, 150, 1200, 0.05) * 1.2
    crunch = crackles(n, rng, 1500, 800, 4000, 0.002, env_exp(n, 0.04)) * 0.8
    return softclip((thump + body + crunch) * 1.4, 2.0)


@sound("hit_bone", 3, fmt="wav")
def hit_bone(rng, v):
    n = ns(0.3)
    y = np.zeros(n)
    for i in range(rng.integers(2, 5)):
        place(y, burst(ns(0.04), rng, 1500, 7000, 0.003) * rng.uniform(0.5, 1.0), ns(rng.uniform(0, 0.025)))
    f = rng.uniform(380, 650)
    knock = partials(f, n, [1, 2.7, 4.1], [0.6, 0.3, 0.15], [0.05, 0.03, 0.02], rng)
    thud = drop(120, 70, n, 0.02) * env_exp(n, 0.04) * 0.5
    return y + knock + thud


@sound("hit_armor", 3)
def hit_armor(rng, v):
    n = ns(0.9)
    f = rng.uniform(320, 520)
    clang = partials(f, n, [1, 2.32, 3.86, 5.1, 6.72, 8.9], [0.5, 0.45, 0.3, 0.22, 0.12, 0.08],
                     [0.35, 0.28, 0.2, 0.14, 0.1, 0.07], rng, detune=0.003)
    hit = burst(n, rng, 1000, 8000, 0.008) * 0.9
    thud = drop(150, 70, n, 0.02) * env_exp(n, 0.05) * 0.5
    return verb(clang + hit + thud, "room", 0.2)


@sound("crit", 3)
def crit(rng, v):
    n = ns(0.7)
    boom = drop(130, 50, n, 0.04) * env_exp(n, 0.13, 0.001) * 0.8
    a = hit_flesh(rng, v)
    y = np.zeros(n)
    y[:len(a)] += a * 0.8
    crack = burst(n, rng, 1800, 9000, 0.01) * 0.7
    ring = partials(rng.uniform(1800, 2300), n, [1, 1.51, 2.24], [0.12, 0.08, 0.05], [0.25, 0.18, 0.1], rng)
    y = softclip((y + boom + crack) * 1.6, 2.2) + ring
    return verb(y, "room", 0.2)


@sound("block", 3)
def block(rng, v):
    n = ns(0.6)
    knock = partials(rng.uniform(150, 200), n, [1, 1.9, 2.9], [0.6, 0.3, 0.15], [0.08, 0.05, 0.03], rng)
    clang = partials(rng.uniform(600, 800), n, [1, 2.4, 3.9, 5.3], [0.3, 0.22, 0.14, 0.08], [0.25, 0.18, 0.12, 0.08], rng)
    hit = burst(n, rng, 500, 6000, 0.01)
    return verb(knock + clang + hit, "room", 0.2)


# ============================================================== ranged
@sound("shot", 2)
def shot(rng, v):
    n = ns(1.6)
    crack = burst(n, rng, 300, 12000, 0.004, 0.0002) * 1.5
    boom = drop(180, 38, n, 0.03) * env_exp(n, 0.18, 0.001) * 1.2
    body = burst(n, rng, 80, 1200, 0.06) * 0.9
    hiss = fft_filter(white(n, rng), band(2500, 9000)) * env_exp(n, 0.35, 0.02) * 0.12
    y = softclip((crack + boom + body) * 1.5, 2.5) + hiss
    return verb(y, "hall", 0.35)


@sound("proj_release", 3)
def proj_release(rng, v):
    n = ns(0.45)
    tw = ks_pluck(rng.uniform(95, 130), 0.45, rng, 0.993, 0.7) * env_exp(n, 0.12) * 0.7
    w = np.zeros(n)
    place(w, whoosh(ns(0.22), rng, 1500, 3500, 2000, 0.4, 0.3) * 0.7, ns(0.01))
    thunk = burst(n, rng, 200, 1500, 0.01) * 0.5
    return tw + w + thunk


# ============================================================== elements: cast / hit
@sound("cast_fire", 2)
def cast_fire(rng, v):
    n = ns(0.75)
    x = pink(n, rng, False)
    rise = tv_filter(x, lambda t, f: lp((300 * 6 ** np.clip(t / 0.35, 0, 1))[:, None], 2)(f), 1024, 256)
    rise *= env_swell(n, 0.35, 1.2) * 1.4
    rumble = brown(n, rng, False) * env_swell(n, 0.4) * 0.8
    cr = crackles(n, rng, 300, 1500, 6000, 0.003, env_swell(n, 0.5)) * 0.6
    return softclip(rise + fft_filter(rumble, lp(200)) + cr, 1.5)


@sound("hit_fire", 2)
def hit_fire(rng, v):
    n = ns(1.0)
    x = pink(n, rng, False)
    boom = tv_filter(x, lambda t, f: lp((4000 * 0.08 ** np.clip(t / 0.6, 0, 1))[:, None] + 150, 2)(f), 1024, 256)
    boom *= env_exp(n, 0.25, 0.004) * 1.6
    thud = drop(100, 40, n, 0.05) * env_exp(n, 0.15) * 0.7
    cr = crackles(n, rng, 400, 1500, 7000, 0.003, env_exp(n, 0.4)) * 0.6
    return softclip(boom + thud + cr, 1.8)


@sound("cast_holy", 2)
def cast_holy(rng, v):
    n = ns(1.1)
    base = [62, 69, 74, 78] if v == 1 else [64, 71, 76, 79]
    y = np.zeros(n)
    for m in base:
        f = vibrato(n, mtof(m), 5.0, 8, 0.1, rng)
        y += formant(saw(f), "a", 1.4) * 0.25
    y *= env_swell(n, 0.35, 1.3)
    sp = np.zeros(n)
    for i in range(14):
        k = ns(0.4)
        place(sp, partials(mtof(rng.choice([86, 90, 93, 98])), k, [1, 2.76], [0.15, 0.05], [0.12, 0.05], rng),
              ns(rng.uniform(0.0, 0.7)))
    return verb(y + sp, "hall", 0.45)


@sound("hit_holy", 2)
def hit_holy(rng, v):
    n = ns(1.2)
    chime = bell(mtof(86 if v == 1 else 88), 1.2, rng, 0.12, 0.8) * 0.5
    thud = drop(200, 90, n, 0.02) * env_exp(n, 0.06) * 0.5
    sh = fft_filter(white(n, rng), band(4000, 12000)) * env_exp(n, 0.25, 0.002) * 0.3
    return verb(chime + thud + sh, "hall", 0.4)


@sound("cast_frost", 2)
def cast_frost(rng, v):
    n = ns(0.8)
    y = np.zeros(n)
    for i in range(5):
        fc = rng.uniform(1800, 4200)
        k = ns(rng.uniform(0.3, 0.6))
        tone = fm(fc, 3.53, 1.2 * env_exp(k, 0.1), k) * env_adsr(k, 0.04, 0.1, 0.4, 0.2) * 0.12
        place(y, tone, ns(rng.uniform(0, 0.25)))
    hiss = fft_filter(white(n, rng), band(5000, 14000)) * env_swell(n, 0.4) * 0.35
    ice = crackles(n, rng, 600, 4000, 12000, 0.001, env_swell(n, 0.5)) * 0.5
    return verb(y + hiss + ice, "hall", 0.3)


@sound("hit_frost", 2)
def hit_frost(rng, v):
    n = ns(0.9)
    y = np.zeros(n)
    for i in range(rng.integers(14, 22)):
        k = ns(0.2)
        f = rng.uniform(2500, 8000)
        place(y, partials(f, k, [1, 2.4], [0.2, 0.08], [rng.uniform(0.02, 0.08), 0.02], rng),
              ns(rng.exponential(0.06)))
    crunch = burst(n, rng, 1000, 8000, 0.03) * 0.8
    thud = drop(160, 70, n, 0.02) * env_exp(n, 0.04) * 0.4
    return verb(y + crunch + thud, "room", 0.3)


@sound("cast_void", 2)
def cast_void(rng, v):
    n = ns(0.9)
    t = tvec(n)
    f = 90 * 2 ** (-t * 1.2) + 6 * np.sin(2 * np.pi * 7 * t)
    low = fm(f, 1.5, 2.5 * env_swell(n, 0.5), n) * env_swell(n, 0.5, 1.2)
    rev = burst(n, rng, 200, 2000, 0.25)[::-1] * 0.6
    y = low + rev
    # comb/phaser-ish: add delayed copy with sweeping delay
    d = (ns(0.004) + ns(0.003) * np.sin(2 * np.pi * 1.5 * t)).astype(int)
    idx = np.clip(np.arange(n) - d, 0, n - 1)
    y = y + 0.7 * y[idx]
    return verb(y, "hall", 0.45)


@sound("hit_void", 2)
def hit_void(rng, v):
    n = ns(1.0)
    k = ns(0.35)
    suck = whoosh(k, rng, 3000, 600, 200, 0.6, 0.9) * 0.9
    y = np.zeros(n)
    place(y, suck, 0)
    boom = drop(70, 28, n - k, 0.08) * env_exp(n - k, 0.3, 0.001) * 1.2
    place(y, boom, k)
    place(y, burst(ns(0.2), rng, 100, 1500, 0.03) * 0.6, k)
    return verb(softclip(y * 1.3, 1.5), "hall", 0.35)


@sound("cast_lightning", 2)
def cast_lightning(rng, v):
    n = ns(0.6)
    t = tvec(n)
    buzz = saw(rng.uniform(60, 90) * (1 + 0.3 * smooth_rand(n, 40, rng, lo=-1, hi=1)), n)
    buzz = fft_filter(buzz, band(200, 5000)) * (0.4 + 0.6 * (smooth_rand(n, 60, rng) > 0.5)) * 0.5
    sparks = crackles(n, rng, 120, 2000, 12000, 0.0008) * 2.0
    zap = sine(np.geomspace(4500, 700, n)) * env_exp(n, 0.12) * 0.35
    return softclip((buzz + sparks + zap) * env_adsr(n, 0.005, 0.1, 0.7, 0.2), 2.0)


@sound("hit_lightning", 2)
def hit_lightning(rng, v):
    n = ns(1.6)
    crack = burst(n, rng, 500, 14000, 0.008, 0.0002) * 1.5
    rumble = fft_filter(brown(n, rng, False), lp(260)) * env_exp(n, 0.5, 0.03) * 1.2
    sz = crackles(n, rng, 200, 3000, 12000, 0.001, env_exp(n, 0.25)) * 0.8
    return verb(softclip(crack + rumble + sz, 2.0), "hall", 0.3)


@sound("cast_poison", 2)
def cast_poison(rng, v):
    n = ns(0.8)
    bub = np.zeros(n)
    for i in range(rng.integers(12, 20)):
        m = ns(rng.uniform(0.015, 0.04))
        f0 = rng.uniform(250, 600)
        f = f0 * np.geomspace(1, rng.uniform(1.8, 3.0), m)
        place(bub, sine(f) * np.hanning(m) * 0.3, ns(rng.uniform(0, 0.7)))
    hiss = fft_filter(white(n, rng), band(2500, 7000)) * env_swell(n, 0.5) * 0.3
    return verb(bub + hiss, "room", 0.3)


@sound("hit_poison", 2)
def hit_poison(rng, v):
    n = ns(0.8)
    splat = burst(n, rng, 400, 3000, 0.06) * 0.9
    siz = fft_filter(white(n, rng), band(3000, 9000)) * env_exp(n, 0.3, 0.02) * 0.35
    siz *= 0.6 + 0.4 * smooth_rand(n, 30, rng)
    bub = np.zeros(n)
    place(bub, cast_poison(rng, v) * 0.5, 0)
    return splat + siz + bub


# ============================================================== movement / items
@sound("dodge", 3, fmt="wav")
def dodge(rng, v):
    n = ns(0.36)
    w = whoosh(n, rng, 400, 1600, 500, 0.6, 0.35) * 1.0
    cloth = fft_filter(white(n, rng), band(900, 4000)) * (smooth_rand(n, 40, rng) ** 2) * env_swell(n, 0.4) * 0.5
    scuff = np.zeros(n)
    place(scuff, burst(ns(0.1), rng, 300, 4000, 0.03) * 0.5, ns(0.24))
    return w + cloth + scuff


def _gulp(rng):
    k = ns(0.12)
    x = white(k, rng)
    g = tv_filter(x, lambda t, f: bp((350 * 2 ** np.clip(t / 0.08, 0, 1))[:, None], 0.15)(f), 512, 64)
    return g * env_swell(k, 0.3) * 1.5


@sound("flask_life", 2)
def flask_life(rng, v):
    n = ns(1.3)
    y = np.zeros(n)
    pop = sine(np.geomspace(900, 400, ns(0.04))) * env_exp(ns(0.04), 0.01) * 0.5
    place(y, pop, 0)
    place(y, burst(ns(0.02), rng, 2000, 8000, 0.003) * 0.5, 0)
    for i in range(3):
        place(y, _gulp(rng), ns(0.12 + i * 0.16 + rng.uniform(-0.02, 0.02)))
    heal = np.zeros(n)
    for m in [62, 66, 69, 74]:
        heal += sine(mtof(m) * (1 + 0.003 * np.sin(2 * np.pi * 5 * tvec(n)))) * 0.08
    heal *= env_points(n, [(0, 0), (0.4, 0), (0.6, 1), (1, 0)])
    return mono(reverb(y + heal, ir("room"), 0.2))


@sound("flask_spirit", 2)
def flask_spirit(rng, v):
    n = ns(1.4)
    y = np.zeros(n)
    pop = sine(np.geomspace(1100, 500, ns(0.04))) * env_exp(ns(0.04), 0.01) * 0.5
    place(y, pop, 0)
    for i in range(2):
        place(y, _gulp(rng), ns(0.12 + i * 0.17))
    sp = np.zeros(n)
    for i in range(10):
        place(sp, partials(mtof(rng.choice([81, 86, 88, 93])), ns(0.5), [1, 2.76], [0.12, 0.04], [0.2, 0.06], rng),
              ns(0.45 + rng.uniform(0, 0.5)))
    return mono(reverb(y + sp, ir("hall"), 0.3))


@sound("coin", 3, loud=-16, fmt="wav")
def coin(rng, v):
    n = ns(0.5)
    y = np.zeros(n)
    for i in range(rng.integers(2, 5)):
        f = rng.uniform(2200, 3600)
        place(y, partials(f, ns(0.35), [1, 1.53, 2.27, 3.1], [0.3, 0.2, 0.12, 0.06], [0.12, 0.08, 0.05, 0.03], rng),
              ns(i * rng.uniform(0.03, 0.07)))
    return y


@sound("pickup_item", 2)
def pickup_item(rng, v):
    n = ns(0.35)
    thump = burst(n, rng, 100, 700, 0.03)
    rustle = fft_filter(white(n, rng), band(1500, 6000)) * (smooth_rand(n, 50, rng) ** 2) * env_exp(n, 0.1) * 0.6
    click = partials(rng.uniform(1200, 1600), n, [1, 2.3], [0.15, 0.06], [0.03, 0.02], rng)
    return thump + rustle + click


@sound("pickup_mat", 2)
def pickup_mat(rng, v):
    n = ns(0.35)
    y = np.zeros(n)
    for i in range(3):
        f = rng.uniform(500, 900)
        place(y, partials(f, ns(0.15), [1, 2.6, 4.3], [0.4, 0.2, 0.1], [0.03, 0.02, 0.015], rng)
              + burst(ns(0.15), rng, 400, 3000, 0.008) * 0.4, ns(i * 0.05 + rng.uniform(0, 0.02)))
    return y


@sound("pickup_orb")
def pickup_orb(rng, v):
    n = ns(0.8)
    f = np.geomspace(mtof(74), mtof(86), n)
    y = sine(f) * env_swell(n, 0.25) * 0.3 + sine(f * 1.5) * env_swell(n, 0.35) * 0.12
    return mono(reverb(y, ir("hall"), 0.35))


def _chime(rng, notes, spacing, dur=1.6, bright=0.85, decay=0.2):
    n = ns(dur + spacing * len(notes))
    y = np.zeros(n)
    for i, m in enumerate(notes):
        place(y, bell(mtof(m), dur, rng, decay, bright) * 0.4, ns(i * spacing))
    return y


@sound("loot_magic")
def loot_magic(rng, v):
    return mono(reverb(_chime(rng, [81, 88], 0.09), ir("hall"), 0.35))


@sound("loot_rare")
def loot_rare(rng, v):
    return mono(reverb(_chime(rng, [74, 78, 81, 86], 0.08), ir("hall"), 0.4))


@sound("loot_unique")
def loot_unique(rng, v):
    n = ns(3.0)
    y = np.zeros(n)
    place(y, bell(mtof(50), 3.0, rng, 0.5, 0.7) * 0.6, 0)
    ch = np.zeros(n)
    for m in [62, 69, 74, 78, 81]:
        ch += formant(saw(vibrato(n, mtof(m), 5, 10, 0.2, rng)), "a", 1.2) * 0.12
    ch *= env_points(n, [(0, 0), (0.25, 1), (0.6, 0.7), (1, 0)])
    place(y, _chime(rng, [86, 90, 93, 98], 0.07, 1.0)[:n] * 0.6, ns(0.1))
    return mono(reverb(y + ch, ir("big"), 0.4))


def _creak_wood(rng, dur, lo, hi):
    """Stick-slip friction: jittery impulse train (rate wandering lo..hi Hz) through a wooden body."""
    k = ns(dur)
    imp = np.zeros(k)
    rate_ctl = smooth_rand(k, 5, rng)
    t = 0.0
    while t < dur:
        i = int(t * SR)
        if i >= k:
            break
        imp[i] = rng.uniform(0.4, 1.0) * (1 if rng.uniform() < 0.8 else -1)
        r = lo + (hi - lo) * rate_ctl[i]
        t += (1.0 / r) * rng.uniform(0.75, 1.25)
    body = peaks([330, 780, 1450, 2500], [0.3, 0.28, 0.25, 0.22], [1, 0.9, 0.6, 0.35])
    c = fft_filter(imp, body) + fft_filter(white(k, rng), band(600, 3000)) * 0.08 * rate_ctl
    return c * env_swell(k, 0.45, 0.7)


@sound("chest_open", 2)
def chest_open(rng, v):
    n = ns(1.2)
    y = np.zeros(n)
    # latch
    place(y, partials(rng.uniform(900, 1300), ns(0.2), [1, 2.4, 3.8], [0.4, 0.2, 0.1], [0.04, 0.02, 0.015], rng)
          + burst(ns(0.2), rng, 1000, 6000, 0.005) * 0.6, 0)
    # creak: stick-slip impulse train through wood resonances
    place(y, _creak_wood(rng, 0.7, 70, 190) * 4.0, ns(0.12))
    # lid thump
    place(y, drop(110, 60, ns(0.3), 0.03) * env_exp(ns(0.3), 0.06) * 0.7 + burst(ns(0.3), rng, 100, 1200, 0.03), ns(0.85))
    return mono(reverb(y, ir("room"), 0.25))


@sound("levelup", 1)
def levelup(rng, v):
    n = ns(2.6)
    y = np.zeros(n)
    for i, m in enumerate([62, 66, 69, 74, 78, 81]):
        place(y, bell(mtof(m), 2.0, rng, 0.25, 0.85) * 0.25, ns(i * 0.08))
    ch = np.zeros(n)
    for m in [50, 57, 62, 66, 69]:
        ch += formant(saw(vibrato(n, mtof(m), 5, 10, 0.2, rng)), "a", 1.1) * 0.1
    ch *= env_points(n, [(0, 0), (0.2, 1), (0.55, 0.8), (1, 0)])
    sh = fft_filter(white(n, rng), band(5000, 14000)) * env_points(n, [(0, 0), (0.1, 1), (1, 0)]) * 0.08
    return reverb(y + ch + sh, ir("big"), 0.4)  # stereo


# ============================================================== UI (stereo-safe mono)
@sound("ui_click", 2, loud=-22, fmt="wav")
def ui_click(rng, v):
    n = ns(0.08)
    return partials(rng.uniform(1700, 2100), n, [1, 2.7], [0.5, 0.15], [0.012, 0.006], rng) + burst(n, rng, 2000, 8000, 0.002) * 0.4


@sound("ui_hover", 1, loud=-30, fmt="wav")
def ui_hover(rng, v):
    n = ns(0.06)
    return partials(2600, n, [1], [0.4], [0.01], rng)


@sound("ui_open", 1, loud=-20, fmt="wav")
def ui_open(rng, v):
    n = ns(0.45)
    w = whoosh(n, rng, 600, 2400, 1200, 0.5, 0.4) * 0.6
    th = burst(n, rng, 80, 500, 0.04)
    pg = fft_filter(white(n, rng), band(2000, 7000)) * (smooth_rand(n, 60, rng) ** 3) * env_swell(n, 0.5) * 0.5
    return w + th * 0.8 + pg


@sound("ui_close", 1, loud=-21, fmt="wav")
def ui_close(rng, v):
    n = ns(0.35)
    w = whoosh(n, rng, 1600, 800, 300, 0.5, 0.5) * 0.5
    th = np.zeros(n)
    place(th, burst(ns(0.15), rng, 80, 600, 0.03) + drop(140, 70, ns(0.15), 0.02) * env_exp(ns(0.15), 0.04) * 0.5, ns(0.18))
    return w + th


# ============================================================== combat misc
@sound("telegraph", 2)
def telegraph(rng, v):
    n = ns(0.5)
    w = whoosh(n, rng, 150, 900, 900, 0.5, 0.95) * 0.8
    ping = partials(rng.uniform(700, 760), n, [1, 2.76, 5.4], [0.25, 0.1, 0.05], [0.25, 0.1, 0.05], rng)
    pp = np.zeros(n)
    place(pp, ping, ns(0.05))
    return w + pp


@sound("slam", 2)
def slam(rng, v):
    n = ns(1.6)
    boom = drop(85, 28, n, 0.08) * env_exp(n, 0.35, 0.001) * 1.4
    hit = burst(n, rng, 60, 2500, 0.05) * 1.0
    deb = np.zeros(n)
    for i in range(rng.integers(10, 18)):
        place(deb, burst(ns(0.08), rng, 600, 5000, 0.01) * rng.uniform(0.1, 0.5), ns(0.04 + rng.exponential(0.15)))
    dust = fft_filter(pink(n, rng, False), band(400, 4000)) * env_exp(n, 0.5, 0.05) * 0.3
    return verb(softclip(boom + hit + deb + dust, 1.8), "hall", 0.3)


@sound("enemy_death", 3)
def enemy_death(rng, v):
    n = ns(0.9)
    fall = drop(110, 45, n, 0.05) * env_exp(n, 0.12, 0.002) * 1.0
    body = burst(n, rng, 80, 900, 0.07) * 0.9
    rattle = np.zeros(n)
    for i in range(rng.integers(3, 7)):
        place(rattle, burst(ns(0.05), rng, 1000, 6000, 0.006) * rng.uniform(0.1, 0.35), ns(0.05 + rng.uniform(0, 0.25)))
    second = np.zeros(n)
    place(second, burst(ns(0.3), rng, 80, 600, 0.05) * 0.5, ns(rng.uniform(0.18, 0.3)))
    return verb(fall + body + rattle + second, "room", 0.2)


# ============================================================== voices
def _voice(rng, n, f, vowels, morph, jitter=0.02, breath=0.2, shift=1.0, rough=0.0, rough_rate=30.0):
    src = glottal(f, n, rng, jitter, 0.15, breath)
    if rough > 0:
        src *= 1.0 + rough * np.sin(2 * np.pi * rough_rate * tvec(n) + smooth_rand(n, 10, rng) * 6)
    return formant_morph(src, vowels[0], vowels[1], morph, shift)


@sound("hurt", 3)
def hurt(rng, v):
    n = ns(0.42)
    f0 = rng.uniform(130, 170)
    f = f0 * env_points(n, [(0, 1.25), (0.2, 1.1), (1, 0.75)])
    vox = _voice(rng, n, f, ("a", "u"), np.linspace(0, 1, n), 0.03, 0.35, 1.0, 0.25, 35)
    vox *= env_points(n, [(0, 0), (0.05, 1), (0.4, 0.6), (1, 0)])
    imp = np.zeros(n)
    place(imp, fft_filter(hit_blunt(rng, v), hp(120, 2)) * 0.3, 0)
    return softclip(vox * 0.9 + imp, 1.3)


@sound("player_death")
def player_death(rng, v):
    n = ns(2.6)
    k = ns(1.4)
    f = 140 * env_points(k, [(0, 1.2), (0.3, 1.0), (1, 0.55)])
    vox = _voice(rng, k, f, ("a", "o"), np.linspace(0, 1, k), 0.04, 0.4, 1.0, 0.3, 28)
    vox *= env_points(k, [(0, 0), (0.05, 1), (0.6, 0.5), (1, 0)])
    y = np.zeros(n)
    place(y, vox * 0.9, 0)
    place(y, enemy_death(rng, 1) * 0.9, ns(0.9))
    boom = drop(60, 25, n, 0.3) * env_exp(n, 0.9, 0.2) * 0.6
    return verb(y + boom, "big", 0.35)


@sound("zombie_groan", 3)
def zombie_groan(rng, v):
    n = ns(rng.uniform(1.0, 1.5))
    f = rng.uniform(75, 105) * env_points(n, [(0, 0.9), (0.3, 1.05), (1, 0.8)])
    vox = _voice(rng, n, f, ("o", "u"), env_swell(n, 0.5), 0.06, 0.4, 0.9, 0.5, rng.uniform(9, 14))
    gurgle = fft_filter(white(n, rng), band(200, 1200)) * (smooth_rand(n, 18, rng) ** 3) * 0.6
    y = (vox + gurgle) * env_points(n, [(0, 0), (0.15, 1), (0.7, 0.8), (1, 0)])
    return softclip(y * 1.4, 1.6)


@sound("zombie_attack", 2)
def zombie_attack(rng, v):
    n = ns(0.6)
    f = rng.uniform(110, 140) * env_points(n, [(0, 0.8), (0.2, 1.3), (1, 0.9)])
    vox = _voice(rng, n, f, ("a", "ae"), env_swell(n, 0.3), 0.08, 0.5, 1.0, 0.6, 20)
    return softclip(vox * env_points(n, [(0, 0), (0.08, 1), (1, 0)]) * 1.6, 2.0)


@sound("wolf_snarl", 3)
def wolf_snarl(rng, v):
    n = ns(rng.uniform(0.6, 0.9))
    f = rng.uniform(100, 140) * (1 + 0.08 * smooth_rand(n, 6, rng, lo=-1, hi=1))
    src = glottal(f, n, rng, 0.08, 0.3, 0.8)
    src *= 1 + 0.9 * np.sin(2 * np.pi * rng.uniform(28, 40) * tvec(n))
    y = fft_filter(src, peaks([700, 1500, 2600], [0.25, 0.2, 0.2], [1, 0.6, 0.3]))
    y *= env_points(n, [(0, 0), (0.1, 1), (0.6, 0.8), (1, 0)])
    bark = np.zeros(n)
    place(bark, burst(ns(0.12), rng, 400, 3000, 0.03) * 0.6, 0)
    return softclip((y + bark) * 1.5, 1.8)


@sound("wolf_howl", 2)
def wolf_howl(rng, v):
    n = ns(2.4)
    f0 = rng.uniform(380, 450)
    f = f0 * env_points(n, [(0, 0.85), (0.15, 1.25), (0.6, 1.35), (1, 0.95)])
    f = f * 2 ** (6 * np.sin(2 * np.pi * 5.5 * tvec(n)) / 1200)
    s = sine(f) + 0.3 * sine(f * 2) + 0.1 * sine(f * 3)
    br = fft_filter(white(n, rng), bp(f0 * 2.5, 0.4)) * 0.15
    y = formant(s + br, "u", 1.3) * env_points(n, [(0, 0), (0.12, 1), (0.75, 0.9), (1, 0)])
    return verb(y, "big", 0.5)


@sound("vampire_hiss", 2)
def vampire_hiss(rng, v):
    n = ns(0.8)
    h = fft_filter(white(n, rng), peaks([4500, 7000, 9500], [0.25, 0.2, 0.2], [1, 0.8, 0.4]))
    h *= env_points(n, [(0, 0), (0.12, 1), (0.6, 0.9), (1, 0)])
    vo = _voice(rng, n, rng.uniform(220, 300), ("i", "e"), np.linspace(0, 1, n), 0.05, 0.6, 1.2) * 0.25
    vo *= env_swell(n, 0.3)
    click = np.zeros(n)
    place(click, burst(ns(0.02), rng, 2000, 9000, 0.002) * 0.6, 0)
    return h + vo + click


@sound("demon_roar", 2)
def demon_roar(rng, v):
    n = ns(1.4)
    f = rng.uniform(85, 115) * env_points(n, [(0, 0.8), (0.25, 1.25), (1, 0.7)])
    vox = _voice(rng, n, f, ("a", "o"), env_swell(n, 0.4), 0.05, 0.5, 0.85, 0.7, 45)
    ring = vox * np.sin(2 * np.pi * rng.uniform(140, 220) * tvec(n)) * 0.5
    y = softclip((vox + ring) * 2.0, 2.5) * env_points(n, [(0, 0), (0.1, 1), (0.7, 0.8), (1, 0)])
    return verb(y, "hall", 0.3)


@sound("banshee_wail", 2)
def banshee_wail(rng, v):
    n = ns(2.4)
    f0 = rng.uniform(650, 800)
    curve = env_points(n, [(0, 0.8), (0.3, 1.5), (0.7, 1.2), (1, 0.6)])
    y = np.zeros(n)
    for d in (-12, 0, 9):
        f = f0 * curve * 2 ** (d / 1200) * 2 ** (25 * np.sin(2 * np.pi * 6.5 * tvec(n) + rng.uniform(0, 6)) / 1200)
        y += formant(glottal(f, n, rng, 0.02, 0.1, 0.4), "i", 1.5) * 0.4
    y *= env_points(n, [(0, 0), (0.2, 1), (0.8, 0.8), (1, 0)])
    return verb(y, "big", 0.55)


@sound("harpy_screech", 2)
def harpy_screech(rng, v):
    n = ns(0.7)
    f = rng.uniform(1100, 1400) * env_points(n, [(0, 1.0), (0.3, 1.3), (1, 0.8)])
    y = formant(glottal(f, n, rng, 0.06, 0.3, 0.7), "ae", 2.0)
    y *= 1 + 0.6 * np.sin(2 * np.pi * 55 * tvec(n))
    return softclip(y * env_points(n, [(0, 0), (0.06, 1), (1, 0)]) * 1.5, 2.0)


@sound("anomaly_glitch", 3)
def anomaly_glitch(rng, v):
    n = ns(rng.uniform(0.5, 0.8))
    y = np.zeros(n)
    pos = 0
    while pos < n:
        k = ns(rng.uniform(0.02, 0.09))
        kind = rng.integers(0, 4)
        if kind == 0:
            seg = sine(rng.choice([440, 880, 1320, 1760, 2093]), k) * 0.4
        elif kind == 1:
            seg = white(k, rng) * 0.5
            seg = np.round(seg * 4) / 4
        elif kind == 2:
            seg = pulse(rng.uniform(40, 200), k, 0.2) * 0.5
        else:
            seg = np.zeros(k)
        rep = rng.integers(1, 4)
        for r in range(rep):
            place(y, seg, pos)
            pos += k
    # sample-and-hold decimation
    hold = rng.integers(3, 12)
    y = np.repeat(y[::hold], hold)[:n]
    return fft_filter(y, lp(9000, 1)) * 0.9


@sound("static_burst", 2)
def static_burst(rng, v):
    n = ns(0.9)
    x = white(n, rng) * (smooth_rand(n, 30, rng) > 0.4)
    x = fft_filter(x, band(800, 9000)) * env_swell(n, 0.3)
    hum = sine(120, n) * 0.15 + sine(180, n) * 0.08
    return x + hum * env_swell(n, 0.5)


@sound("bat_flutter", 2)
def bat_flutter(rng, v):
    n = ns(0.7)
    rate = rng.uniform(16, 22)
    ph = phase(rate * (1 + 0.1 * smooth_rand(n, 5, rng, lo=-1, hi=1)), n)
    flap = np.exp(-((ph - 0.5) ** 2) / 0.008)
    w = fft_filter(white(n, rng), band(900, 3500)) * flap
    sq = np.zeros(n)
    for i in range(rng.integers(2, 5)):
        k = ns(0.03)
        place(sq, sine(np.geomspace(rng.uniform(6000, 8000), 4500, k)) * np.hanning(k) * 0.2, ns(rng.uniform(0, 0.6)))
    return (w + sq) * env_swell(n, 0.5, 0.6)


@sound("rat_squeak", 3)
def rat_squeak(rng, v):
    n = ns(0.45)
    y = np.zeros(n)
    t0 = 0.0
    for i in range(rng.integers(2, 4)):
        k = ns(rng.uniform(0.05, 0.1))
        f = rng.uniform(2800, 4200) * env_points(k, [(0, 0.9), (0.4, 1.15), (1, 0.85)])
        s = (sine(f) + 0.3 * sine(f * 2)) * np.hanning(k) * 0.4
        place(y, s, ns(t0))
        t0 += rng.uniform(0.08, 0.14)
    return y


@sound("boss_roar", 3)
def boss_roar(rng, v):
    n = ns(2.8)
    f = rng.uniform(48, 62) * env_points(n, [(0, 0.8), (0.2, 1.3), (0.6, 1.15), (1, 0.6)])
    y = np.zeros(n)
    for d in (-15, 0, 12):
        y += _voice(rng, n, f * 2 ** (d / 1200), ("a", "o"), env_swell(n, 0.5), 0.05, 0.6, 0.7, 0.8, 32) * 0.5
    low = sine(f * 0.5) * 0.6
    y = softclip((y + low) * 2.2, 2.5) * env_points(n, [(0, 0), (0.12, 1), (0.7, 0.85), (1, 0)])
    return verb(y, "big", 0.35)


# ============================================================== world / state
@sound("dread_rise", 1)
def dread_rise(rng, v):
    n = ns(5.0)
    t = tvec(n)
    y = np.zeros((n, 2))
    for i, m in enumerate([38, 39, 45, 50, 51]):
        f = mtof(m) * 2 ** (t / 5.0 * 0.6)
        y += pan(saw(f) * 0.15, (i - 2) * 0.4)
    y = fft_filter(y, lp(1500))
    y *= env_points(n, [(0, 0), (0.85, 1), (0.92, 0.2), (1, 0)])[:, None]
    rb = bell(mtof(45), 4.0, rng, 0.6, 0.7)[::-1] * 0.5
    yy = np.zeros(n)
    place(yy, rb, ns(0.6))
    hb = np.zeros(n)
    for k in (4.3, 4.6):
        place(hb, drop(70, 35, ns(0.3), 0.04) * env_exp(ns(0.3), 0.08) * 0.9, ns(k))
    y = y + stereo(yy + hb)
    return reverb(y, ir("big"), 0.4)


@sound("extract_hum", 1)
def extract_hum(rng, v):
    n = ns(4.2)
    t = tvec(n)
    build = np.clip(t / 3.5, 0, 1)
    y = np.zeros((n, 2))
    for i, (h, a) in enumerate([(1, 1.0), (2, 0.5), (3, 0.35), (4, 0.2), (6, 0.12)]):
        f = 73.4 * h * (1 + 0.003 * np.sin(2 * np.pi * (0.5 + i * 0.3) * t))
        y += pan(sine(f) * a * 0.3, (i % 2 - 0.5) * 0.6)
    ch = np.zeros((n, 2))
    for m in [62, 69, 74, 78]:
        ch += pan(formant(saw(vibrato(n, mtof(m), 5, 8, 0.2, rng)), "o", 1.1) * 0.1, rng.uniform(-0.6, 0.6))
    y = y * (0.3 + 0.7 * build)[:, None] + ch * (build ** 2)[:, None]
    y *= env_points(n, [(0, 0), (0.1, 1), (0.83, 1), (0.86, 0.3), (1, 0)])[:, None]
    flash = np.zeros(n)
    place(flash, bell(mtof(86), 1.0, rng, 0.2, 0.9) * 0.5 + burst(ns(1.0), rng, 3000, 12000, 0.15) * 0.3, ns(3.5))
    return reverb(y + stereo(flash), ir("big"), 0.35)


@sound("bell", 1)
def big_bell(rng, v):
    n = ns(6.0)
    y = bell(mtof(45), 6.0, rng, 0.9, 0.8)
    return reverb(y, ir("big"), 0.45)


@sound("bell_small", 1)
def bell_small(rng, v):
    n = ns(3.0)
    return reverb(bell(mtof(64), 3.0, rng, 0.35, 0.85), ir("hall"), 0.4)


@sound("heartbeat", 1, loud=-16)
def low_hp_heartbeat(rng, v):
    """Low-health heartbeat: one lub-dub, played on a timer by Sfx when life is low."""
    n = ns(0.75)
    t = tvec(n)
    lub = np.sin(2 * np.pi * phase(62 + 50 * np.exp(-t / 0.025))) * env_exp(n, 0.1, 0.004)
    dub = np.zeros(n)
    k = ns(0.4)
    place(dub, np.sin(2 * np.pi * phase(70 + 45 * np.exp(-tvec(k) / 0.025))) * env_exp(k, 0.08, 0.004) * 0.75, ns(0.26))
    thump = burst(n, rng, 120, 600, 0.03) * 0.7
    place(thump, burst(ns(0.3), rng, 140, 700, 0.025) * 0.5, ns(0.26))
    return softclip((lub + dub) * 1.2 + thump, 1.5)


@sound("paper", 2, loud=-18)
def paper(rng, v):
    """A note or page picked up: dry paper rustle and a soft fold."""
    n = ns(0.6)
    rust = fft_filter(white(n, rng), band(1500, 9000)) * (smooth_rand(n, 45, rng) ** 3) * env_swell(n, 0.35)
    crk = crackles(n, rng, 300, 2500, 9000, 0.0015, env_swell(n, 0.4)) * 0.6
    fold = np.zeros(n)
    place(fold, burst(ns(0.12), rng, 300, 2500, 0.02) * 0.5, ns(0.42))
    return rust * 1.2 + crk + fold
