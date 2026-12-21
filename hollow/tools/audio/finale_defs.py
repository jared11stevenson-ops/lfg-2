"""v1.0 Roads That Return: the campfire title theme, the Dawn Road bed and the ending + credits cue.

All synthesised here from the shared instruments in music_defs (strings, solo, organ, choir, bells,
music box, plucked lute, hurdy-gurdy). Registering "mus_title" here replaces the v0.4 title track.
"""
import numpy as np

from common import sound, REGISTRY
from dsp import *  # noqa: F401,F403
from music_defs import Mix, irs, strings, solo, organ, choir, music_box, gurdy, flute, glass, taiko, CH, ROOT

CH2 = dict(CH)
CH2.update({"G": [47, 50, 55, 59], "Em": [52, 55, 59, 64], "Bm": [47, 50, 54, 59], "Dsus": [50, 55, 57, 62],
            "Gadd": [43, 50, 55, 57]})
ROOT2 = dict(ROOT)
ROOT2.update({"G": 43, "Em": 40, "Bm": 35, "Dsus": 38, "Gadd": 43})


def pluck_arp(mx, c, t0, bar, rng, gain=0.09, steps=8, oct_up=12, send="hall"):
    notes = [CH2[c][0], CH2[c][1] + oct_up, CH2[c][2] + oct_up, CH2[c][3] + oct_up, CH2[c][2] + oct_up, CH2[c][1] + oct_up]
    for j in range(steps):
        m = notes[j % len(notes)]
        pl = ks_pluck(float(mtof(m)), 2.4, rng, 0.9966, 0.32, 4200) * env_exp(ns(2.4), 1.0)
        mx.add(pl, t0 + j * bar / steps + rng.uniform(-0.012, 0.012), gain if j % 6 else gain * 1.25,
               p=(-0.4 + 0.8 * (j % 6) / 5), send=send, amt=0.45)


# ================================================================ title: a fire in the clearing
REGISTRY.pop("mus_title", None)


@sound("mus_title", kind="music", loop=True, rms=-21)
def mus_title(rng, v):
    L = 80.0
    mx = Mix(L)
    prog = ["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "Asus", "F", "C"]
    for i, c in enumerate(prog):
        t = i * 8.0
        # warm low organ and a soft string bed that swells in over the first pass
        mx.add(organ(ROOT2[c] + 12, 8.3, rng, 1.2, 1.6, warble=0.0006, drawbars=(1, 0.45, 0.2, 0.08)), t, 0.32,
               send="hall", amt=0.35)
        bed = 0.05 + 0.06 * min(1.0, i / 4.0)
        for m in CH2[c][1:]:
            mx.add(strings(m, 8.4, rng, 0.55, 2.2, 2.4, 4, 7), t, bed, send="hall", amt=0.55)
        mx.add(sine(float(mtof(ROOT2[c] - 12)), ns(8.6)) * env_adsr(ns(8.6), 1.2, 0.5, 0.9, 1.5), t, 0.18)
        # the lute by the fire
        if i not in (0, 9):
            pluck_arp(mx, c, t, 8.0, rng, 0.085 if i < 4 else 0.07)
        # choir hum on the second half
        if i >= 5:
            for m in CH2[c][1:3]:
                mx.add(choir(m + 12, 8.2, rng, "u", 3, 1.8, 1.8), t, 0.10, send="hall", amt=0.6)
    g = gurdy(38, L, rng) * 0.5
    mx.add(stereo(g) * np.array([0.9, 1.0]), 0, 0.07, send="hall", amt=0.3)
    # a slow solo line over the second and third phrases
    mel = [(16, 69, 3), (19, 67, 1), (20, 65, 4), (24, 64, 2), (26, 65, 2), (28, 67, 4),
           (32, 69, 3), (35, 70, 1), (36, 69, 2), (38, 65, 2), (40, 62, 4), (44, 64, 2), (46, 65, 2),
           (48, 67, 3), (51, 65, 1), (52, 64, 4), (56, 65, 3), (59, 67, 1), (60, 69, 4), (64, 72, 3), (67, 70, 1),
           (68, 69, 4), (72, 67, 3), (75, 65, 3)]
    for t, m, d in mel:
        mx.add(solo(m, d * 0.97, rng, 0.3, 1.1, 0.75, 12), t, 0.16, p=0.12, send="hall", amt=0.55)
    for k in range(5):
        mx.add(bell(float(mtof(62 if k % 2 == 0 else 57)), 6.0, rng, 0.6, 0.6), 4.0 + k * 16.0, 0.035, p=0.55,
               send="hall", amt=1.0, dry=0.3)
    return mx.render(irs(rng, use=["hall"]))


# ================================================================ the Dawn Road: out of the dark, into grey light
@sound("mus_dawn", kind="music", loop=True, rms=-22)
def mus_dawn(rng, v):
    L = 64.0
    mx = Mix(L)
    prog = ["Dm", "Bb", "F", "Dsus", "Dm", "Bb", "Gadd", "D"]
    for i, c in enumerate(prog):
        t = i * 8.0
        for m in CH2[c][1:]:
            mx.add(strings(m, 8.4, rng, 0.5 + 0.06 * i, 2.6, 2.6, 4, 6), t, 0.08 + 0.008 * i, send="big", amt=0.6)
        mx.add(sine(float(mtof(ROOT2[c] - 12)), ns(8.6)) * env_adsr(ns(8.6), 2.0, 0.5, 0.9, 2.0), t, 0.16)
        # high glass harmonics: frost, then first light
        for j, m in enumerate(CH2[c][2:]):
            mx.add(glass(float(mtof(m + 24)), 6.0, rng), t + 1.0 + j * 2.7, 0.035, p=(-0.5 + j), send="big", amt=0.8)
        if i >= 4:
            for m in CH2[c][1:3]:
                mx.add(choir(m + 12, 8.2, rng, "o", 3, 2.0, 2.0), t, 0.08, send="big", amt=0.7)
    # a walking pulse: soft low drum every other bar, like footsteps a long way off
    for b in range(16):
        mx.add(taiko(rng, 52, 0.28, stick=0.3, hi=1400), b * 4.0, 0.16, send="big", amt=0.3)
    mel = [(8, 69, 4), (12, 67, 2), (14, 65, 2), (16, 64, 6), (24, 62, 2), (26, 64, 2), (28, 65, 4),
           (32, 69, 3), (35, 71, 1), (36, 72, 4), (40, 69, 4), (44, 67, 2), (46, 69, 2), (48, 74, 6), (56, 73, 4), (60, 74, 4)]
    for t, m, d in mel:
        mx.add(flute(m, d * 0.96, rng, 0.3), t, 0.08, p=-0.15, send="big", amt=0.6)
    return mx.render(irs(rng, use=["big"]))


# ================================================================ the ending, then the credits
@sound("mus_ending", kind="music", loop=True, rms=-20)
def mus_ending(rng, v):
    L = 120.0
    mx = Mix(L)
    # 0-16: the field (quiet), 16-48: the faces, the woods behind (building), 48-66: the morning (swell),
    # 66-120: the credits (the title theme, in the major, settling)
    plan = [("Dm", 0, 0.5), ("Bb", 8, 0.55), ("F", 16, 0.6), ("C", 24, 0.65), ("Gm", 32, 0.7), ("Bb", 40, 0.8),
            ("Asus", 48, 0.9), ("D", 52, 1.0), ("G", 56, 1.0), ("D", 60, 1.0),
            ("D", 66, 0.75), ("Bm", 74, 0.7), ("G", 82, 0.7), ("A", 90, 0.72), ("D", 98, 0.7), ("G", 106, 0.6), ("D", 112, 0.5)]
    for idx, (c, t, lvl) in enumerate(plan):
        nxt = plan[idx + 1][1] if idx + 1 < len(plan) else L
        dur = nxt - t
        for m in CH2[c][1:]:
            mx.add(strings(m, dur + 0.3, rng, 0.5 + 0.3 * lvl, 1.8, 2.4, 5, 8), t, 0.07 + 0.08 * lvl, send="big", amt=0.55)
        mx.add(organ(ROOT2[c] + 12, dur + 0.2, rng, 1.2, 1.8, drawbars=(1, 0.5, 0.25, 0.1)), t, 0.2 + 0.2 * lvl, send="big", amt=0.35)
        mx.add(sine(float(mtof(ROOT2[c] - 12)), ns(dur + 0.6)) * env_adsr(ns(dur + 0.6), 1.5, 0.5, 0.9, 2.0), t, 0.2)
        if 16 <= t < 66:
            for m in CH2[c][1:3]:
                mx.add(choir(m + 12, dur, rng, "a" if t >= 48 else "u", 3, 1.6, 2.0), t, 0.06 + 0.1 * lvl, send="big", amt=0.65)
        if t >= 66:
            pluck_arp(mx, c, t, 8.0, rng, 0.06, send="big")
    # the morning: one great held chord, timpani and bells on the scripture (~51 s)
    for k, tt in enumerate([52.0, 56.0, 60.0]):
        mx.add(taiko(rng, 46, 0.7, stick=0.5, hi=2400), tt, 0.32, send="big", amt=0.4)
        mx.add(bell(float(mtof(62 if k != 1 else 66)), 8.0, rng, 1.0, 0.8), tt + 0.05, 0.07, p=0.3, send="big", amt=0.8)
    # the melody, first on a lone string, then the full theme in D major for the credits
    mel = [(2, 69, 4), (6, 67, 2), (8, 65, 6), (14, 62, 2), (16, 64, 4), (20, 65, 2), (22, 67, 2), (24, 69, 6),
           (30, 70, 2), (32, 69, 4), (36, 67, 2), (38, 65, 2), (40, 70, 4), (44, 69, 4),
           (48, 69, 4), (52, 74, 6), (58, 73, 2), (60, 74, 6),
           (68, 74, 3), (71, 73, 1), (72, 71, 4), (76, 69, 2), (78, 71, 2), (80, 74, 4), (84, 76, 3), (87, 74, 1),
           (88, 73, 4), (92, 71, 2), (94, 73, 2), (96, 69, 4), (100, 74, 4), (104, 71, 4), (108, 69, 6), (114, 74, 5)]
    for t, m, d in mel:
        g = 0.13 if t < 48 else (0.2 if t < 66 else 0.12)
        mx.add(solo(m, d * 0.97, rng, 0.35, 1.2, 0.8, 12), t, g, p=0.1, send="big", amt=0.6)
        if t >= 66 and rng.uniform() < 0.6:
            mx.add(music_box(m + 12, rng), t + 0.02, 0.06, p=-0.3, send="big", amt=0.7)
    return mx.render(irs(rng, use=["big"]))
