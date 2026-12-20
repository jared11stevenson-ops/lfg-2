"""v0.7 Ashwick town district audio (townart): St. Aldric's toll, the mill wheel's creak, a knock nobody answers,
the stuck clock's one tick, the town's ambience and its music. All synthesised here."""
import numpy as np

from common import sound
from dsp import *  # noqa: F401,F403
from music_defs import Mix, irs, CH, ROOT, strings, solo, choir, organ, music_box, glass, drone_bed, bowed_metal
from amb_defs import _gust, _creak, _crow
from sfx_defs import ir, verb, burst, drop
from siege_defs import wood_knock


# ================================================================ sfx
@sound("town_bell", 1, loud=-13)
def town_bell(rng, v):
    """St. Aldric's tolls once across the square: a big, slightly cracked bell (the hum beats against itself)."""
    n = ns(9.0)
    y = np.zeros(n)
    f0 = float(mtof(40)) * 1.012   # a little sharp of anything the refuge plays: it does not belong to you
    b = bell(f0, 8.5, rng, 1.1, 0.7)
    crack = partials(f0 * 2.41, ns(8.5), [1.0, 1.007], [0.25, 0.22], [2.2, 2.0], rng)   # the crack: two near partials beating
    place(y, b + crack, 0)
    place(y, fft_filter(white(ns(0.3), rng), band(200, 1200)) * env_swell(ns(0.3), 0.8) * 0.05, 0)   # the rope, high up
    return reverb(y, ir("big"), 0.5)


@sound("mill_creak", 3, loud=-17)
def mill_creak(rng, v):
    """The mill wheel turning: a long wet wooden groan on the axle, water sheeting off the paddles."""
    n = ns(3.2)
    y = _creak(rng, rng.uniform(1.4, 2.2), 38 + 6 * v, 95 + 10 * v) * 0.9
    out = np.zeros(n)
    place(out, y, ns(rng.uniform(0.0, 0.3)))
    sl = fft_filter(white(n, rng), band(300, 2600)) * (0.35 + 0.65 * smooth_rand(n, 3.0, rng)) * env_swell(n, 0.4, 1.0) * 0.18
    drips = np.zeros(n)
    for k in range(rng.integers(5, 9)):
        f = rng.uniform(700, 1500)
        place(drips, drop(f * 1.4, f, ns(0.06), 0.02) * 0.25, ns(rng.uniform(0.2, 2.8)))
    return verb(out + sl + drips, "room", 0.18)


@sound("door_knock_none", 2, loud=-12)
def door_knock_none(rng, v):
    """You knock on a shuttered door: three knocks, then the house's silence (a faint ring of the empty room inside)."""
    n = ns(3.4)
    y = np.zeros(n)
    times = (0.0, 0.32, 0.64) if v == 1 else (0.0, 0.28, 0.75)
    for k, t in enumerate(times):
        place(y, wood_knock(rng, 120.0 - 5 * k, (0.9, 0.8, 1.0)[k], 0.45), ns(t))
    room = make_ir(1.6, 0.02, 0.6, rng, er=6, er_spread=0.03)
    inside = fft_filter(y, lp(700)) * 0.5
    return y * 0.7 + mono(reverb(inside, room, wet=1.0, dry=0.0))[:n] * 0.8


@sound("clock_tick", 1, loud=-18)
def clock_tick(rng, v):
    """The clock tries to move on: the escapement catches once, a spring groans, nothing follows."""
    n = ns(1.6)
    y = np.zeros(n)
    tk = partials(1900.0, ns(0.25), [1, 2.3, 3.9], [1.0, 0.5, 0.25], [0.04, 0.025, 0.015], rng) + burst(ns(0.25), rng, 2000, 8000, 0.003) * 0.6
    place(y, tk, 0)
    sp = fm(130.0, 1.5, 0.6 * env_swell(ns(0.9), 0.5), ns(0.9)) * env_swell(ns(0.9), 0.5) * 0.12
    place(y, sp, ns(0.12))
    return reverb(y, ir("hall"), 0.35)


# ================================================================ ambience
@sound("amb_town", kind="amb", loop=True, rms=-27)
def amb_town(rng, v):
    """Ashwick's streets: wind down empty lanes, a shutter knocking on its hook somewhere, the black stream far off,
    crows on a roof, a door creaking shut, and under it all the faint hum the bell leaves behind."""
    L = 50.0
    n = ns(L)
    out = np.zeros((n, 2))
    for c in range(2):
        w = fft_filter(pink(n, rng), band(60, 700), True) * (0.3 + 0.7 * smooth_rand(n, 0.09, rng, True)) * 0.45
        hiss = fft_filter(white(n, rng), band(1200, 5000), True) * smooth_rand(n, 0.15, rng, True) ** 2 * 0.05
        out[:, c] = w + hiss
    st = fft_filter(white(n, rng), band(250, 1800), True) * (0.7 + 0.3 * smooth_rand(n, 0.6, rng, True)) * 0.06   # the stream, far off
    out[:, 0] += st * 0.8; out[:, 1] += st * 0.55
    for t in (6.0, 7.1, 7.9, 29.0, 29.6):   # a loose shutter on its hook
        place(out, pan(wood_knock(rng, 170.0, 0.25, 0.25) * 0.18, 0.7), ns(t), True)
    for k in range(4):
        place(out, pan(_creak(rng, rng.uniform(0.8, 1.6), 60, 150) * 0.25, rng.uniform(-0.8, 0.8)), ns(rng.uniform(0, L - 2)), True)
    far = make_ir(3.0, 0.08, 0.6, rng, er=10, er_spread=0.15)
    cr = np.zeros((n, 2))
    for t in (13.0, 38.0):
        place(cr, pan(_crow(rng) * 0.35, rng.uniform(-0.8, 0.8)), ns(t), True)
    out += reverb(fft_filter(cr, lp(2500), True), far, wet=0.55, dry=0.45, circular=True)
    hum = np.zeros(n)
    for f, a in ((mtof(40) * 1.012, 1.0), (mtof(40) * 1.012 * 2.0, 0.4), (mtof(40) * 1.012 * 2.41, 0.25)):
        hum += np.sin(2 * np.pi * loopf(float(f), L) * tvec(n)) * a
    hum *= (0.5 + 0.5 * smooth_rand(n, 0.05, rng, True)) * 0.012
    out += stereo(hum)
    return out


# ================================================================ music
@sound("mus_town", kind="music", loop=True, rms=-19)
def mus_town(rng, v):
    """Ashwick proper: a waltz from a music box that has run down, over an organ that holds one chord too long.
    The tune is almost the refuge's own, but every phrase ends a semitone wrong. Bowed glass, a lone viola."""
    bpm = 66.0
    beat = 60.0 / bpm
    bar = beat * 3
    bars = 24
    L = bar * bars
    mx = Mix(L)
    phrase = ["Dm", "Dm", "Bb", "A", "Dm", "Gm", "Eb", "A"]
    mx.add(drone_bed(26, L, rng, 0.2, 0.15, 180.0), 0, 0.42)
    tune = [[69, None, 65], [67, 65, 64], [65, None, 62], [64, None, None],
            [69, 70, 69], [67, None, 62], [63, None, 62], [61, None, None]]   # the wrong notes: Eb, C#
    for b in range(bars):
        c = phrase[b % 8]
        ph = b // 8
        t0 = b * bar
        # the organ holds the chord (in the last phrase it holds the previous one a beat too long)
        if b % 2 == 0:
            for m in CH[c]:
                mx.add(stereo(organ(m, bar * 2 * 0.96, rng, 0.5, 0.9, 0.004)), t0 + (beat if ph == 2 else 0.0), 0.055, send="cath", amt=0.5)
        # waltz bass: root on one, a soft chord on two and three (sparser the further you are into it)
        mx.add(stereo(strings(ROOT[c], beat * 0.9, rng, 0.5, 0.05, 0.5, 3, 6.0)), t0, 0.16, send="hall", amt=0.3)
        if ph < 2:
            for k in (1, 2):
                for m in CH[c][1:3]:
                    mx.add(stereo(strings(m + 12, beat * 0.5, rng, 0.45, 0.03, 0.3, 2, 5.0)), t0 + k * beat, 0.035, send="hall", amt=0.4)
        # the music box: slowing down, slightly flat, a little more each bar of the last phrase
        drift = 1.0 - (0.004 * (b - 16) if ph == 2 else 0.0)
        for k, m in enumerate(tune[b % 8]):
            if m is None: continue
            mb = music_box(m + 12, rng, 2.6)
            if drift < 1.0: mb = resample(mb, drift)
            mx.add(stereo(mb), t0 + k * beat * (1.0 + (0.04 * k if ph == 2 else 0.0)), 0.22, p=0.25, send="hall", amt=0.45)
        if ph == 1:
            m = [62, None, 58, 57, 62, 58, 58, 57][b % 8]
            if m is not None:
                mx.add(stereo(solo(m, bar * 0.95, rng, 0.35, 0.8, 0.75, vib=9)), t0, 0.13, p=-0.2, send="hall", amt=0.5)
        if b % 4 == 3:
            mx.add(stereo(glass(float(mtof(81 + (1 if b % 8 == 7 else 0))), 3.5, rng)), t0 + beat, 0.06, p=0.5, send="cath", amt=0.6)
        if b % 8 == 0:
            mx.add(bell(float(mtof(40)) * 1.012, 7.0, rng, 0.9, 0.6), t0, 0.12, p=-0.3, send="cath", amt=0.6)
    return mx.render(irs(rng, use=["hall", "cath"]))
