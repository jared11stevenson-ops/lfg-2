"""v0.6 Relics and Masteries audio (relicart): mastery rank-up, branch chosen, relic equipped, and the skill-transform
sounds (fissure, echo, orbit, arc). All synthesised here, nothing sampled."""
import numpy as np

from common import sound
from dsp import *  # noqa: F401,F403
from sfx_defs import ir, verb, burst, drop, _chime


@sound("mastery_rank", 1, loud=-13)
def mastery_rank(rng, v):
    """A skill grows: one low struck bell, then three glassy partials climbing a fifth apart over a bowed swell."""
    n = ns(2.4)
    y = np.zeros(n)
    place(y, bell(mtof(45), 2.2, rng, 0.6, 0.6) * 0.55, 0)
    for i, m in enumerate([69, 76, 81]):
        place(y, bell(mtof(m), 1.6, rng, 0.25, 1.0) * (0.22 + 0.05 * i), ns(0.16 + i * 0.11))
    t = tvec(n)
    bow = (saw(mtof(57) * (1 + 0.003 * np.sin(2 * np.pi * 5 * t))) * 0.5 + saw(mtof(64) * 1.002, n) * 0.35)
    bow = fft_filter(bow, band(300, 2400)) * env_points(n, [(0, 0), (0.18, 1), (0.5, 0.5), (1, 0)]) * 0.12
    sh = fft_filter(white(n, rng), band(6000, 13000)) * env_points(n, [(0, 0), (0.15, 1), (0.6, 0.2), (1, 0)]) * 0.05
    return reverb(y + bow + sh, ir("big"), 0.35)


@sound("branch_pick", 1, loud=-12)
def branch_pick(rng, v):
    """A path chosen: a wax seal pressed (thump + crackle) and a minor chord rung on two bells."""
    n = ns(2.2)
    y = np.zeros(n)
    place(y, drop(110, 48, ns(0.5), 0.06) * env_exp(ns(0.5), 0.14) * 0.9, 0)
    place(y, burst(ns(0.12), rng, 300, 3000, 0.02) * 0.5, 0)
    cr = np.zeros(ns(0.35))
    for k in range(14):   # wax crackle
        place(cr, burst(ns(0.01), rng, 2000, 9000, 0.002) * rng.uniform(0.1, 0.35), int(rng.uniform(0, ns(0.32))))
    place(y, cr, ns(0.03))
    for i, m in enumerate([57, 60, 64, 69]):
        place(y, bell(mtof(m), 1.8, rng, 0.35, 0.8) * 0.22, ns(0.12 + i * 0.035))
    return reverb(y, ir("hall"), 0.35)


@sound("relic_equip", 1, loud=-13)
def relic_equip(rng, v):
    """A relic taken up: a heavy clasp clank, then a low hum that swells and a breath of choir."""
    n = ns(1.6)
    y = np.zeros(n)
    clank = partials(380 * rng.uniform(0.97, 1.03), ns(0.6), [1, 2.76, 5.4, 8.9], [1, .6, .35, .2], [.12, .07, .04, .02], rng)
    place(y, clank * 0.5 + burst(ns(0.6), rng, 1500, 8000, 0.01) * 0.4, 0)
    t = tvec(n)
    hum = (sine(mtof(38), n) + 0.5 * sine(mtof(45), n) + 0.25 * sine(mtof(50), n)) * (1 + 0.2 * np.sin(2 * np.pi * 3 * t))
    hum *= env_points(n, [(0, 0), (0.1, 0), (0.45, 1), (1, 0)]) * 0.22
    ch = np.zeros(n)
    for m in [62, 66, 69]:
        ch += formant(saw(vibrato(n, mtof(m), 5, 8, 0.1, rng)), "o", 1.0) * 0.06
    ch *= env_points(n, [(0, 0), (0.15, 0), (0.5, 1), (1, 0)])
    return reverb(y + hum + ch, ir("hall"), 0.3)


@sound("fissure", 2, loud=-11)
def fissure(rng, v):
    """The ground splits: a sub drop, tearing crackles running away from you, then gravel settling."""
    n = ns(1.8)
    y = np.zeros(n)
    place(y, drop(80, 32, ns(1.2), 0.25) * env_exp(ns(1.2), 0.45, 0.01) * 0.9, 0)
    rum = fft_filter(brown(n, rng, circular=False), band(30, 220)) * env_points(n, [(0, 0), (0.05, 1), (0.5, 0.5), (1, 0)])
    y += rum * 0.8
    for k in range(int(22 + 8 * v)):   # the tear: crackles getting quieter and duller as it runs
        tt = rng.uniform(0, 0.7) ** 1.3
        g = (1.0 - tt) * rng.uniform(0.25, 0.7)
        place(y, burst(ns(0.04), rng, 300, int(5000 - 4000 * tt), 0.006) * g, ns(tt))
    for k in range(18):   # gravel
        place(y, burst(ns(0.03), rng, 1500, 7000, 0.004) * rng.uniform(0.05, 0.18), ns(rng.uniform(0.4, 1.6)))
    return verb(y, "cave", 0.25)


@sound("echo", 2, loud=-14)
def echo(rng, v):
    """A ghost of the strike: a reversed swell into a soft bright hit, repeated twice, fading and darkening."""
    n = ns(1.3)
    y = np.zeros(n)
    sw = fft_filter(white(ns(0.25), rng), band(800, 6000)) * np.linspace(0, 1, ns(0.25)) ** 2.5 * 0.5
    hit = burst(ns(0.5), rng, 600, 7000, 0.03) * 0.7 + partials(mtof(76 + 2 * v), ns(0.5), [1, 2.01, 3.9], [1, .5, .3], [.2, .1, .05], rng) * 0.25
    one = np.zeros(ns(0.7)); place(one, sw, 0); place(one, hit, ns(0.25))
    for k, (dt, g, lpf) in enumerate(((0.0, 1.0, 12000), (0.2, 0.5, 5000), (0.4, 0.25, 2500))):
        place(y, fft_filter(one, lp(lpf)) * g, ns(dt))
    return verb(y, "hall", 0.4)


@sound("orbit", 1, loud=-15)
def orbit(rng, v):
    """Stones whirling about you: a pulsing whoosh that circles (pans) and speeds up, then catches."""
    n = ns(1.4)
    t = tvec(n)
    rate = 3.5 + 4.0 * t / t[-1]
    ph = np.cumsum(rate) / SR * 2 * np.pi
    am = (0.5 + 0.5 * np.sin(ph)) ** 2
    nz = fft_filter(white(n, rng), bp(900, 0.9)) * am * 0.6 + fft_filter(white(n, rng), band(150, 500)) * am * 0.3
    nz *= env_points(n, [(0, 0), (0.15, 1), (0.8, 1), (1, 0)])
    stone = np.zeros(n)
    for k in range(5):
        place(stone, partials(1400 * rng.uniform(0.8, 1.2), ns(0.12), [1, 2.3], [1, .4], [.02, .01], rng) * 0.15, ns(0.15 + k * 0.22))
    left = (nz + stone) * (0.5 + 0.5 * np.sin(ph * 0.5))
    right = (nz + stone) * (0.5 - 0.5 * np.sin(ph * 0.5))
    return np.stack([left, right], axis=1)


@sound("arc", 2, loud=-14)
def arc(rng, v):
    """A chain arc jumping between foes: a hard snap, a fizzing buzz and a tick where it lands."""
    n = ns(0.5)
    t = tvec(n)
    buzz = np.sign(np.sin(2 * np.pi * (90 + 30 * v) * t + 3 * smooth_rand(n, 40, rng))) * 0.3
    buzz = fft_filter(buzz + white(n, rng) * 0.3, band(400, 8000)) * env_exp(n, 0.12, 0.002)
    snap = burst(n, rng, 2000, 12000, 0.004) * 0.9
    y = buzz + snap
    place(y, burst(ns(0.05), rng, 3000, 10000, 0.005) * 0.4, ns(0.18))
    return verb(y, "room", 0.2)
