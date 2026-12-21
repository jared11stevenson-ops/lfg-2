"""v0.8 Deeper Woods audio (woodsart): the Orchard of Hands and the Drowned Mill. Grasping soil, water slaps and
wading, the sluice ratchet, the wheel's groan, pruning shears, two new creature voices, two ambiences, two woods
beds with dread stems, and a theme for each boss. All synthesised here."""
import numpy as np

from common import sound, STEM_Q
from dsp import *  # noqa: F401,F403
from music_defs import Mix, irs, stems, strings, solo, choir, organ, music_box, glass, drone_bed, bowed_metal, taiko, tom, \
    brass, anvil, flute, gurdy, heartbeat, whisper_choir, _drums, CH, ROOT
from amb_defs import _gust, _creak, _cricket, _crow
from sfx_defs import ir, verb, burst, drop, crackles, whoosh, _voice


# ================================================================ sfx
def _slap(rng, size=1.0):
    """water struck: a short broadband slap, a body of low slosh and a spray of droplets"""
    n = ns(0.9 * size)
    y = burst(n, rng, 250, 4500, 0.05 * size) * 0.9
    y += fft_filter(white(n, rng), band(90, 700)) * env_exp(n, 0.18 * size, 0.004) * 0.7
    for k in range(rng.integers(6, 12)):
        f = rng.uniform(600, 1800)
        place(y, drop(f * 1.6, f, ns(0.05), 0.012) * env_exp(ns(0.05), 0.02) * rng.uniform(0.05, 0.15), ns(rng.uniform(0.05, 0.6 * size)))
    return y


@sound("grasp", 2, loud=-13)
def grasp(rng, v):
    """Hands tear up out of turned soil: a dull thump, clods spilling, wet knuckles cracking, a grip closing."""
    n = ns(1.4)
    y = np.zeros(n)
    place(y, drop(110, 45, ns(0.4), 0.08) * env_exp(ns(0.4), 0.12, 0.003) * 0.8, 0)
    place(y, crackles(ns(0.9), rng, 140, 300, 2500, 0.006, env_exp(ns(0.9), 0.35, 0.02)) * 1.4, ns(0.02))
    place(y, fft_filter(brown(ns(0.6), rng, False), band(80, 900)) * env_exp(ns(0.6), 0.2, 0.01) * 0.5, ns(0.03))
    for k in range(rng.integers(4, 7)):   # knuckles
        place(y, burst(ns(0.04), rng, 1500, 6000, 0.004) * rng.uniform(0.3, 0.6), ns(rng.uniform(0.15, 0.7)))
    sq = fft_filter(white(ns(0.35), rng), bp(700 + 150 * v, 0.6)) * env_swell(ns(0.35), 0.3) * 0.35
    place(y, sq, ns(0.45))
    return verb(y, "room", 0.12)


@sound("splash", 3, loud=-13)
def splash(rng, v):
    """Something heavy meets the flood (or the flood surges against a wall)."""
    y = _slap(rng, (0.8, 1.0, 1.3)[v - 1])
    return verb(y, "hall", 0.18)


@sound("wade_step", 4, loud=-19, fmt="wav")
def wade_step(rng, v):
    """A step through knee-deep water: the push, the slosh closing behind, a drip."""
    n = ns(0.55)
    sw = fft_filter(white(n, rng), band(180, 1600)) * env_points(n, [(0, 0), (0.18, 1), (0.5, 0.5), (1, 0)]) * 0.7
    lo = fft_filter(brown(n, rng, False), band(60, 300)) * env_exp(n, 0.12, 0.03) * 0.5
    y = sw + lo
    f = rng.uniform(800, 1400)
    place(y, drop(f * 1.5, f, ns(0.05), 0.01) * env_exp(ns(0.05), 0.02) * 0.12, ns(rng.uniform(0.25, 0.4)))
    return y


@sound("sluice", 1, loud=-12)
def sluice(rng, v):
    """The sluice lever thrown: iron ratchet clacks, the gate's timber groans up its rack, then the race roars away."""
    n = ns(4.0)
    y = np.zeros(n)
    for k in range(9):
        t = 0.05 + k * (0.11 + 0.01 * k)
        place(y, (burst(ns(0.05), rng, 900, 5000, 0.006) + drop(900, 600, ns(0.05), 0.01) * env_exp(ns(0.05), 0.01) * 0.4) * 0.7, ns(t))
    place(y, _creak(rng, 1.6, 30, 70) * 1.2, ns(0.4))
    rush = fft_filter(white(ns(3.0), rng), band(150, 3000)) * env_points(ns(3.0), [(0, 0), (0.25, 1), (0.6, 0.7), (1, 0)]) * 0.55
    rush += fft_filter(brown(ns(3.0), rng, False), band(40, 200)) * env_points(ns(3.0), [(0, 0), (0.3, 1), (1, 0)]) * 0.5
    place(y, rush, ns(0.9))
    return verb(y, "big", 0.25)


@sound("wheel_groan", 2, loud=-13)
def wheel_groan(rng, v):
    """The great wheel takes the weight of the water: a slow, enormous timber groan with water sheeting off it."""
    n = ns(5.0)
    y = np.zeros(n)
    place(y, _creak(rng, 3.2, 14 + 4 * v, 40 + 8 * v) * 1.4, ns(0.2))
    place(y, fft_filter(_creak(rng, 2.0, 20, 50), lp(600)) * 1.0, ns(2.4))
    body = fft_filter(brown(n, rng, False), band(30, 160)) * env_swell(n, 0.45, 1.2) * 0.6
    sheet = fft_filter(white(n, rng), band(400, 3500)) * (0.4 + 0.6 * smooth_rand(n, 2.5, rng)) * env_swell(n, 0.5, 1.0) * 0.18
    return verb(y + body + sheet, "big", 0.35)


@sound("shears", 3, loud=-12)
def shears(rng, v):
    """Pruning shears the size of a door: a long steel scrape, then the snap of the blades closing."""
    n = ns(0.9)
    y = np.zeros(n)
    sc = whoosh(ns(0.35), rng, 2500, 5500, 3500, 0.35, 0.6) * 0.5
    ring_ = partials(rng.uniform(1700, 2100), ns(0.35), [1, 1.41, 2.76, 4.1], [1, 0.6, 0.4, 0.2], [0.3, 0.2, 0.12, 0.08], rng) * 0.25
    place(y, sc + ring_ * env_swell(ns(0.35), 0.8), 0)
    place(y, burst(ns(0.12), rng, 1200, 9000, 0.012) * 1.1, ns(0.33))
    place(y, partials(rng.uniform(900, 1100), ns(0.5), [1, 2.3, 3.6], [1, 0.5, 0.3], [0.25, 0.12, 0.08], rng) * 0.6, ns(0.33))
    return verb(y, "room", 0.15)


@sound("harvest_rasp", 3, loud=-15)
def harvest_rasp(rng, v):
    """Voice of the orchard's things (pickers, graspers): dry straw rustle under a breath dragged through a narrow throat."""
    n = ns(rng.uniform(0.9, 1.3))
    f = rng.uniform(95, 130) * env_points(n, [(0, 1.0), (0.5, 1.08), (1, 0.85)])
    vox = _voice(rng, n, f, ("i", "e"), env_swell(n, 0.6), 0.08, 0.85, 1.25, 0.6, rng.uniform(16, 24))
    straw = crackles(n, rng, 260, 2500, 9000, 0.002, env_swell(n, 0.5)) * 0.8
    y = (fft_filter(vox, hp(300)) * 0.8 + straw) * env_points(n, [(0, 0), (0.2, 1), (0.8, 0.7), (1, 0)])
    return softclip(y * 1.3, 1.4)


@sound("drowned_gurgle", 3, loud=-15)
def drowned_gurgle(rng, v):
    """Voice of the drowned: a low moan through water in the lungs, bubbling and choking."""
    n = ns(rng.uniform(1.1, 1.6))
    f = rng.uniform(70, 95) * env_points(n, [(0, 0.9), (0.4, 1.05), (1, 0.75)])
    vox = _voice(rng, n, f, ("o", "u"), env_swell(n, 0.5), 0.07, 0.5, 0.85, 0.7, rng.uniform(7, 11))
    bub = np.zeros(n)
    t = 0.0
    while t < n / SR - 0.05:
        fb = rng.uniform(250, 700)
        place(bub, drop(fb * 0.7, fb * 1.4, ns(0.04), 0.015) * env_exp(ns(0.04), 0.015) * rng.uniform(0.15, 0.35), ns(t))
        t += rng.uniform(0.03, 0.12)
    y = (fft_filter(vox, lp(1600)) + bub) * env_points(n, [(0, 0), (0.15, 1), (0.7, 0.8), (1, 0)])
    return softclip(y * 1.4, 1.5)


# ================================================================ ambience
@sound("amb_orchard", kind="amb", loop=True, rms=-27)
def amb_orchard(rng, v):
    """The orchard at night: wind combing long grass, leaves hissing in the rows, branches creaking under their fruit,
    crickets that stop all at once, a crow, and (rarely) something knocking softly from inside the ground."""
    L = 60.0
    n = ns(L)
    g = _gust(n, rng, 0.1)
    g2 = np.roll(g, ns(1.1)) * 0.7 + _gust(n, rng, 0.17) * 0.3
    out = np.zeros((n, 2))
    for c, gg in enumerate((g, g2)):
        nz = pink(n, rng)
        low = fft_filter(nz, band(60, 300), True) * (0.3 + 0.7 * gg) * 0.8
        grass = fft_filter(white(n, rng), band(2500, 9000), True) * (gg ** 2.0) * 0.22
        leaves = fft_filter(nz, band(800, 3000), True) * (gg ** 1.8) * 0.5
        out[:, c] = low + grass + leaves
    bugs = np.zeros((n, 2))
    for f in (3900, 4400, 5200):
        _cricket(bugs, rng, L, f, rng.uniform(0.45, 0.7), 0.18, rng.uniform(-0.8, 0.8))
    hush = np.ones(n)
    for st in (14.0, 38.0):   # everything goes quiet for a few seconds
        a, b = ns(st), ns(st + 6.0)
        hush[a:b] = np.minimum(hush[a:b], 0.5 + 0.5 * np.cos(np.linspace(-np.pi, np.pi, b - a)))
    bugs *= hush[:, None]
    ev = np.zeros((n, 2))
    for st, p, d in ((5.0, -0.5, 2.4), (22.0, 0.4, 1.8), (47.0, -0.2, 2.8)):
        place(ev, pan(_creak(rng, d, 25, 70) * 0.22, p), ns(st), True)
    place(ev, pan(_crow(rng) * 0.1, 0.7), ns(31.0), True)
    for st in (16.5, 17.3, 17.9):   # knocking under the soil, during the hush
        place(ev, pan(fft_filter(burst(ns(0.12), rng, 60, 500, 0.03), lp(400)) * 0.5, -0.1), ns(st), True)
    irr = make_ir(1.6, 0.02, 0.4, rng, er=6, er_spread=0.08)
    ev = reverb(ev, irr, wet=0.6, dry=0.5, circular=True)
    bugs = reverb(bugs, irr, wet=0.3, dry=1.0, circular=True)
    return out + bugs + ev


@sound("amb_mill", kind="amb", loop=True, rms=-26)
def amb_mill(rng, v):
    """The drowned mill: water lapping the walls, the race running behind them, drips from the floor above,
    the wheel shifting on its axle, and the hollow boom of the halls."""
    L = 56.0
    n = ns(L)
    out = np.zeros((n, 2))
    for c in range(2):
        lap = fft_filter(white(n, rng), band(200, 1400), True) * (smooth_rand(n, 1.6, rng, True) ** 3) * 0.5
        race = fft_filter(pink(n, rng), band(90, 900), True) * (0.6 + 0.4 * smooth_rand(n, 0.1, rng, True)) * 0.35
        rumble = fft_filter(brown(n, rng), band(25, 110), True) * 0.35
        out[:, c] = lap + race + rumble
    drips = np.zeros((n, 2))
    t = 0.0
    while t < L - 0.2:
        f = rng.uniform(700, 1900)
        s = drop(f * 1.8, f, ns(0.08), 0.01) * env_exp(ns(0.08), rng.uniform(0.02, 0.05))
        place(drips, pan(s * rng.uniform(0.05, 0.16), rng.uniform(-0.9, 0.9)), ns(t), True)
        t += rng.uniform(0.15, 0.9)
    ev = np.zeros((n, 2))
    for st, p in ((8.0, -0.6), (29.0, 0.5), (44.0, 0.1)):
        place(ev, pan(_creak(rng, 2.6, 15, 45) * 0.3, p), ns(st), True)
    place(ev, pan(fft_filter(burst(ns(1.4), rng, 30, 160, 0.4), lp(200)) * 0.6, 0.3), ns(19.0), True)   # something heavy shifts in the water
    irr = make_ir(4.0, 0.04, 0.35, rng, er=12, er_spread=0.1)
    drips = reverb(drips, irr, wet=0.6, dry=0.6, circular=True)
    ev = reverb(ev, irr, wet=0.7, dry=0.4, circular=True)
    return out + drips + ev


# ================================================================ woods beds (main + dread stems)
def woods8(rng, root, flavor, L=80.0):
    mx = Mix(L)
    n = mx.n
    mx.add(drone_bed(root, L, rng), 0, 0.9, send="big", amt=0.25)
    mx.add(drone_bed(root + 12, L, rng, 0.4, 0.15, 500), 0, 0.3, send="big", amt=0.4)
    ints = [1, 6, 13, 11]
    for k in range(9):
        mx.stem = "main" if k % 3 == 0 else "dread"
        m = root + 24 + ints[rng.integers(0, len(ints))]
        mx.add(bowed_metal(float(mtof(m)), rng.uniform(7, 11), rng, rng.uniform(1.5, 3.0)), k * L / 9 + rng.uniform(0, 3), 0.3, send="big", amt=0.8, dry=0.4)
    mx.stem = "dread"
    pf = 46.25 if flavor == "orchard" else 41.2
    for k in range(int(L / 1.6)):
        mx.add(taiko(rng, pf, 0.35 if k % 2 else 0.5, stick=0.25, hi=1600), k * 1.6 + 0.8, 0.15, send="big", amt=0.35)
    mx.add(whisper_choir(n, rng, L), 0, 0.15, send="big", amt=0.7, dry=0.25)
    for st in (L * 0.25, L * 0.75):
        for d in (0, 1, 6):
            k = ns(12.0)
            trem = (0.55 + 0.45 * np.sin(2 * np.pi * 7.0 * tvec(k + ns(3.0))))[:, None]
            mx.add(strings(root + 48 + d, 12.0, rng, 0.6, 4.0, 3.0, 3, 20) * trem, st, 0.05, send="big", amt=0.7)
    mx.stem = "main"
    if flavor == "orchard":
        # a hurdy-gurdy drone like a harvest song half remembered, and a music box playing a hymn with notes missing
        mx.add(gurdy(root + 24, L, rng, 0.5), 0, 0.12, send="big", amt=0.4)
        tune = [69, 72, 74, 76, 74, 72, None, 69, 67, 69, None, None]
        for st in (6.0, 46.0):
            for j, m in enumerate(tune):
                if m is None:
                    continue
                mx.add(resample(music_box(m, rng), 1.0 - 0.004 * j), st + j * 1.1, 0.08, p=0.5, send="big", amt=0.9, dry=0.3)
        for st in (24.0, 62.0):
            t = st
            for m, d in [(72, 2.0), (71, 1.0), (69, 3.0), (64, 4.0)]:
                mx.add(flute(m, d, rng, 0.5), t, 0.13, p=-0.4, send="big", amt=1.0, dry=0.25)
                t += d
        for k in range(int(L / 3.2)):
            if k % 6 in (4,):
                continue
            mx.add(tom(rng, 92.5, 0.35, stick=0.2, hi=1400), k * 3.2, 0.18, send="big", amt=0.35)
        wind = np.stack([fft_filter(pink(n, rng), band(300, 1800), True) for _ in range(2)], 1)
        wind *= (smooth_rand(n, 0.08, rng, True) ** 2)[:, None]
        mx.add(wind, 0, 0.1)
    else:
        # drowned organ in a flooded loft, a slow wheel-rhythm of low toms, water glass high above
        for m in (root + 12, root + 15, root + 19):
            mx.add(organ(m, L, rng, warble=0.004, drawbars=(1, 0.5, 0.25, 0, 0.1, 0), loop=L), 0, 0.16, send="big", amt=0.7)
        for k in range(int(L / 2.5)):
            mx.add(tom(rng, 61.7, 0.55 if k % 4 == 0 else 0.3, stick=0.2, hi=1200), k * 2.5, 0.22, send="big", amt=0.45)
        for k in range(12):
            m = root + 36 + [0, 3, 7, 10, 14][rng.integers(0, 5)]
            mx.add(glass(float(mtof(m)), rng.uniform(3, 6), rng), rng.uniform(0, L), 0.12, p=rng.uniform(-0.8, 0.8), send="big", amt=1.0, dry=0.3)
        for st in (12.0, 52.0):
            mx.add(choir(root + 36, 14.0, rng, "o", 3, 3.0, 4.0), st, 0.06, send="big", amt=0.9, dry=0.3)
        water = np.stack([fft_filter(white(n, rng), band(300, 2000), True) for _ in range(2)], 1)
        water *= (smooth_rand(n, 1.2, rng, True) ** 3)[:, None]
        mx.add(water, 0, 0.06)
    return mx.render_stems(irs(rng, use=["big"]))


def _reg8(b, root, rms):
    fn = lambda r: woods8(r, root, b)  # noqa: E731

    def main(rng, v):
        return stems("woods8_" + b, fn, rms)["main"]

    def dread(rng, v):
        return stems("woods8_" + b, fn, rms)["dread"]
    sound("mus_" + b, kind="music", loop=True, norm=False)(main)
    sound("mus_%s_dread" % b, kind="music", loop=True, norm=False, q=STEM_Q)(dread)


_reg8("orchard", 30, -23)
_reg8("mill", 29, -23)


# ================================================================ boss themes
def _boss8(rng, bpm, phrase, lead, flavor):
    beat = 60.0 / bpm
    bar = beat * 4
    bars = 24
    L = bar * bars
    six = beat / 4
    mx = Mix(L)
    for b in range(bars):
        c = phrase[b % len(phrase)]
        ph = b // 8
        t0 = b * bar
        big = [0, 6, 8, 14] if ph == 0 else [0, 3, 6, 8, 11, 14]
        _drums(mx, rng, b, t0, six, big, [4, 10, 12, 15], 1.05, fill=(b % 8 == 7), send="room")
        r = ROOT[c]
        if flavor == "orchardist":
            # the shears: a dry metallic snip on every off-beat, gurdy ostinato, brass that sounds like a field horn
            for k in (2, 6, 10, 14):
                mx.add(anvil(rng, 0.5) * 0.6, t0 + k * six, 0.06, p=0.5 if k % 4 else -0.5, send="room", amt=0.3)
            for k in range(8):
                o = [0, 7, 12, 7, 0, 7, 13, 7][k]
                mx.add(solo(r + 24 + o, six * 1.8, rng, 0.01, 0.1, 0.8, 4), t0 + k * 2 * six, 0.09, send="hall", amt=0.25)
            mx.add(brass(r + 12, bar * 0.95, rng, True, rel=0.6, drive=1.8, bright=0.8), t0, 0.16, send="hall", amt=0.4)
        else:
            # the wheel: a heavy 3-against-4 pulse of low toms, drowned organ chords, a bride's choir high above
            for k in range(12):
                if k % 3 == 0:
                    mx.add(tom(rng, 61.7, 0.7), t0 + k * bar / 12, 0.25, send="room", amt=0.35)
            for m in CH[c]:
                mx.add(organ(m, bar * 0.98, rng, 0.05, 0.4, warble=0.006, drawbars=(1, 0.6, 0.3, 0.1)), t0, 0.07, send="hall", amt=0.6)
            mx.add(brass(r, bar * 0.9, rng, False, 0.02, 0.3, 2.4, 0.9), t0, 0.16, send="hall", amt=0.3)
        if ph >= 1 and b % 2 == 0:
            for m in CH[c][1:]:
                mx.add(choir(m + 12, bar * 2 * 0.95, rng, "a" if flavor == "orchardist" else "o", 3, 0.5, 1.0), t0, 0.2, send="hall", amt=0.6)
        if b % 4 == 0:
            for j, m in enumerate(lead):
                mx.add(solo(m, beat * 0.95, rng, 0.04, 0.3, 0.9, 10), t0 + j * beat, 0.1, send="hall", amt=0.5)
        if b % 8 == 0:
            mx.add(bell(float(mtof(48 if flavor == "orchardist" else 46)), 6.0, rng, 0.6, 0.8), t0, 0.14, p=-0.3, send="hall", amt=0.5)
    return mx.render(irs(rng, use=["room", "hall"]))


@sound("mus_orchardist", kind="music", loop=True, rms=-17)
def mus_orchardist(rng, v):
    return _boss8(rng, 112.0, ["Dm", "Dm", "Gm", "Gm", "Bb", "Bb", "A", "A"], [74, 72, 69, 70], "orchardist")


@sound("mus_millwife", kind="music", loop=True, rms=-17)
def mus_millwife(rng, v):
    return _boss8(rng, 96.0, ["Gm", "Gm", "Eb", "Eb", "Dm", "Dm", "Eb", "D"], [79, 77, 74, 75], "millwife")
