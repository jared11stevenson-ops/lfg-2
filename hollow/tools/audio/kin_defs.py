"""v0.9 Kindred audio (kinart): companion voices (non-verbal barks, effort grunts, pain when downed) for the eight
survivors, and the sounds of every companion kit (data/companions.json 'contract.sfx'). All synthesised here."""
import numpy as np

from common import sound
from dsp import *  # noqa: F401,F403
from sfx_defs import ir, verb, burst, drop, crackles, whoosh, swing_blunt, hit_blunt, shot, block, paper, proj_release
from music_defs import anvil

# ================================================================ voices
# f0 (Hz), formant shift, breath, roughness, jitter: one voice per survivor (so a grunt says who it was)
VOICE = {
    "blacksmith": (92, 0.9, 0.18, 0.4, 0.025),
    "physician": (205, 1.14, 0.3, 0.06, 0.015),
    "carpenter": (112, 0.96, 0.22, 0.25, 0.025),
    "occultist": (180, 1.08, 0.55, 0.12, 0.02),
    "researcher": (128, 1.0, 0.28, 0.08, 0.018),
    "cook": (100, 0.88, 0.2, 0.22, 0.02),
    "scout": (220, 1.18, 0.36, 0.1, 0.02),
    "quartermaster": (172, 1.06, 0.26, 0.18, 0.02),
}


def _vox(rng, sid, dur, f_curve, v1, v2, amp_pts, breath_k=1.0, rough_k=1.0, nasal=False):
    f0, sh, br, ro, ji = VOICE[sid]
    n = ns(dur)
    f = f0 * env_points(n, f_curve)
    src = glottal(f, n, rng, ji, 0.12, br * breath_k)
    if ro * rough_k > 0:
        src *= 1.0 + ro * rough_k * np.sin(2 * np.pi * 28 * tvec(n) + smooth_rand(n, 10, rng) * 6)
    y = formant_morph(src, v1, v2, np.linspace(0, 1, n), sh)
    if nasal:   # closed mouth: a hum (low-passed, with a nasal bump)
        y = fft_filter(y, mul(lp(900 * sh, 2), peaks([250 * sh, 2200 * sh], [0.3, 0.2], [1.0, 0.25])))
    return y * env_points(n, amp_pts)


def _breath(rng, dur, lo=400, hi=4000, pts=((0, 0), (0.2, 1), (1, 0))):
    n = ns(dur)
    return fft_filter(white(n, rng), band(lo, hi)) * env_points(n, list(pts))


def _bark(sid):
    def fn(rng, v):
        if v == 1:     # "hm": a short thinking hum, rising
            y = _vox(rng, sid, 0.42, [(0, 0.95), (0.6, 1.08), (1, 1.12)], "u", "u", [(0, 0), (0.1, 1), (0.7, 0.8), (1, 0)], 0.6, 0.4, nasal=True)
        elif v == 2:   # "huh": breath onset, a short open vowel falling
            n = ns(0.45)
            y = np.zeros(n)
            place(y, _breath(rng, 0.12, 500, 3500) * 0.35, 0)
            place(y, _vox(rng, sid, 0.3, [(0, 1.12), (1, 0.88)], "a", "u", [(0, 0), (0.12, 1), (0.5, 0.6), (1, 0)]), ns(0.07))
        else:          # a tired exhale through the nose, half voiced
            n = ns(0.6)
            y = _breath(rng, 0.6, 300, 2500, ((0, 0), (0.15, 1), (0.6, 0.5), (1, 0))) * 0.6
            y += _vox(rng, sid, 0.6, [(0, 1.0), (1, 0.82)], "o", "u", [(0, 0), (0.15, 0.5), (1, 0)], 1.4, 0.3, nasal=True) * 0.6
        return verb(y, "room", 0.08)
    return fn


def _grunt(sid):
    def fn(rng, v):
        d = (0.26, 0.32, 0.22)[v - 1]
        n = ns(d + 0.06)
        y = np.zeros(n)
        place(y, _breath(rng, 0.05, 800, 5000, ((0, 0), (0.3, 1), (1, 0))) * 0.4, 0)
        vv = (("a", "o"), ("e", "a"), ("o", "u"))[v - 1]
        place(y, _vox(rng, sid, d, [(0, 1.18), (0.3, 1.25), (1, 0.95)], vv[0], vv[1], [(0, 0), (0.08, 1), (0.6, 0.7), (1, 0)], 0.8, 1.6), ns(0.03))
        return softclip(verb(y, "room", 0.06) * 1.3, 1.4)
    return fn


def _hurt(sid):
    def fn(rng, v):
        d = (0.55, 0.75)[v - 1]
        n = ns(d + 0.1)
        y = np.zeros(n)
        place(y, _vox(rng, sid, d, [(0, 1.45), (0.15, 1.6), (0.5, 1.25), (1, 0.8)], "a", "u" if v == 1 else "o",
                      [(0, 0), (0.05, 1), (0.4, 0.75), (1, 0)], 1.2, 2.0), 0)
        place(y, fft_filter(hit_blunt(rng, 1), hp(120, 2)) * 0.25, 0)
        return softclip(verb(y, "room", 0.1) * 1.2, 1.5)
    return fn


for _sid in VOICE:
    sound("kin_%s_bark" % _sid, 3, loud=-17)(_bark(_sid))
    sound("kin_%s_grunt" % _sid, 3, loud=-15)(_grunt(_sid))
    sound("kin_%s_hurt" % _sid, 2, loud=-14)(_hurt(_sid))


# ================================================================ kits
def mixl(*xs):
    """sum of mono arrays of different lengths (padded to the longest)"""
    n = max(len(x) for x in xs)
    y = np.zeros(n)
    for x in xs: y[:len(x)] += x
    return y


def _thud(rng, n, f0=90, f1=40, tau=0.12, amp=1.0):
    return (drop(f0, f1, n, 0.05) * env_exp(n, tau, 0.001) + burst(n, rng, 60, 600, tau * 0.5) * 0.6) * amp


def _wood_knock(rng, f=None, dur=0.3):
    n = ns(dur)
    f = f or rng.uniform(180, 260)
    k = partials(f, n, [1, 2.3, 3.7, 5.1], [0.6, 0.35, 0.2, 0.1], [0.07, 0.04, 0.025, 0.015], rng)
    return k + burst(n, rng, 600, 5000, 0.006) * 0.5


def _glass_clink(rng, f=None, dur=0.6):
    n = ns(dur)
    f = f or rng.uniform(2200, 2800)
    return partials(f, n, [1, 2.32, 4.25, 6.63], [0.4, 0.25, 0.15, 0.08], [0.25, 0.15, 0.09, 0.05], rng) + burst(n, rng, 3000, 9000, 0.003) * 0.3


def _twang(rng, f=None, dur=0.5):
    n = ns(dur)
    return ks_pluck(f or rng.uniform(90, 120), dur, rng, 0.994, 0.75) * env_exp(n, 0.14) * 0.8


@sound("kin_hammer", 2, loud=-12)
def kin_hammer(rng, v):
    """Osric's forge maul: a heavy swing, the ground cracking under it, a ring of iron."""
    n = ns(1.3)
    y = np.zeros(n)
    place(y, swing_blunt(rng, v) * 0.9, 0)
    t = ns(0.26)
    place(y, _thud(rng, ns(0.8), 110, 34, 0.18, 1.6), t)
    place(y, crackles(ns(0.7), rng, 260, 400, 4000, 0.004, env_exp(ns(0.7), 0.2, 0.002)) * 1.1, t)
    place(y, fft_filter(brown(ns(0.8), rng, False), band(60, 500)) * env_exp(ns(0.8), 0.3, 0.003) * 0.5, t)
    place(y, anvil(rng, 0.18), t)
    return softclip(verb(y, "hall", 0.15) * 1.3, 1.6)


@sound("kin_shieldwall", 1, loud=-12)
def kin_shieldwall(rng, v):
    """The shield rim slammed into the ground, iron ringing, and a low bellow."""
    n = ns(1.6)
    y = np.zeros(n)
    place(y, block(rng, 1) * 1.1, 0)
    place(y, _thud(rng, ns(0.6), 80, 30, 0.15, 1.2), 0)
    place(y, partials(220, ns(1.4), [1, 2.7, 4.1], [0.2, 0.12, 0.06], [0.7, 0.4, 0.25], rng), 0)
    place(y, _vox(rng, "blacksmith", 0.9, [(0, 0.95), (0.4, 1.05), (1, 0.85)], "o", "a", [(0, 0), (0.15, 1), (0.7, 0.8), (1, 0)], 0.6, 1.8) * 0.9, ns(0.12))
    return softclip(verb(y, "hall", 0.2) * 1.2, 1.4)


@sound("kin_temper", 1, loud=-12)
def kin_temper(rng, v):
    """Hammer kisses your blade: a bright anvil ping, a shower of sparks, a rising shimmer."""
    n = ns(1.4)
    y = np.zeros(n)
    place(y, anvil(rng, 0.9), 0)
    place(y, crackles(ns(0.9), rng, 400, 3000, 9000, 0.002, env_exp(ns(0.9), 0.3, 0.001)) * 1.0, ns(0.01))
    sh = fm(np.linspace(900, 1800, ns(0.8)), 2.01, 1.5) * env_swell(ns(0.8), 0.7, 1.5) * 0.12
    place(y, sh, ns(0.25))
    return verb(y, "room", 0.2)


@sound("kin_scalpel", 2, loud=-16, fmt="wav")
def kin_scalpel(rng, v):
    """Ilse's thrown scalpel: a thin whistle and a tick."""
    n = ns(0.35)
    y = whoosh(n, rng, 3000, 7000, 4000, 0.3, 0.35) * 0.6
    place(y, partials(rng.uniform(4200, 5200), ns(0.12), [1, 2.1], [0.2, 0.1], [0.03, 0.02], rng), ns(0.2))
    return y


@sound("kin_bandage", 1, loud=-15)
def kin_bandage(rng, v):
    """A roll of linen thrown: cloth flutter, a soft landing, a warm settling tone."""
    n = ns(1.3)
    y = np.zeros(n)
    fl = fft_filter(white(ns(0.45), rng), band(300, 3000)) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 22 * tvec(ns(0.45))))) * env_swell(ns(0.45), 0.5)
    place(y, fl * 0.6, 0)
    place(y, burst(ns(0.15), rng, 150, 1500, 0.03) * 0.5, ns(0.45))
    ch = sum(sine(f, ns(0.8)) * a for f, a in ((392, 0.3), (587, 0.2), (784, 0.1))) * env_points(ns(0.8), [(0, 0), (0.2, 1), (1, 0)]) * 0.35
    place(y, ch, ns(0.45))
    return verb(y, "room", 0.2)


@sound("kin_salts", 1, loud=-14)
def kin_salts(rng, v):
    """Smelling salts: a cork pops, a sharp sniff, an ammonia hiss."""
    n = ns(0.9)
    y = np.zeros(n)
    place(y, drop(900, 400, ns(0.05), 0.01) * env_exp(ns(0.05), 0.015) * 0.6 + burst(ns(0.05), rng, 1000, 6000, 0.004) * 0.5, 0)
    place(y, _breath(rng, 0.25, 1500, 7000, ((0, 0), (0.8, 1), (1, 0))) * 0.7, ns(0.1))
    place(y, fft_filter(white(ns(0.5), rng), band(4000, 10000)) * env_exp(ns(0.5), 0.15, 0.01) * 0.25, ns(0.12))
    return y


@sound("kin_triage", 1, loud=-15)
def kin_triage(rng, v):
    """Chalk scraped in a cross, then a low warm chord swelling up from the ground."""
    n = ns(2.0)
    y = np.zeros(n)
    for k in range(2):
        sc = fft_filter(white(ns(0.22), rng), band(1500, 7000)) * env_points(ns(0.22), [(0, 0), (0.1, 1), (0.8, 0.8), (1, 0)])
        sc *= 1 + 0.6 * np.sin(2 * np.pi * 60 * tvec(ns(0.22)))
        place(y, sc * 0.4, ns(k * 0.25))
    pad = sum(saw(f * (1 + rng.uniform(-0.003, 0.003)), ns(1.6)) * a for f, a in ((130.8, 0.3), (196, 0.25), (261.6, 0.18), (329.6, 0.1)))
    pad = fft_filter(pad, lp(1400, 2)) * env_points(ns(1.6), [(0, 0), (0.35, 1), (1, 0)]) * 0.5
    place(y, pad, ns(0.4))
    return verb(y, "hall", 0.3)


@sound("kin_mallet", 2, loud=-14, fmt="wav")
def kin_mallet(rng, v):
    """Hob's mallet: a swing and a hard wooden knock."""
    n = ns(0.6)
    y = np.zeros(n)
    place(y, swing_blunt(rng, v) * 0.5, 0)
    place(y, _wood_knock(rng, rng.uniform(150, 210)) * 1.2 + _thud(rng, ns(0.3), 120, 60, 0.05, 0.6), ns(0.2))
    return y


@sound("kin_barricade", 1, loud=-12)
def kin_barricade(rng, v):
    """Planks dropped and hammered: a clatter, a heavy thump, three fast nails."""
    n = ns(1.8)
    y = np.zeros(n)
    for k in range(6):
        place(y, _wood_knock(rng, rng.uniform(140, 320), 0.3) * rng.uniform(0.4, 0.8), ns(rng.uniform(0.0, 0.3)))
    place(y, _thud(rng, ns(0.8), 90, 32, 0.2, 1.5), ns(0.3))
    place(y, fft_filter(brown(ns(0.7), rng, False), band(80, 900)) * env_exp(ns(0.7), 0.25, 0.01) * 0.4, ns(0.32))
    for k in range(3):
        place(y, mixl(partials(rng.uniform(1300, 1600), ns(0.2), [1, 2.6, 4.4], [0.35, 0.2, 0.1], [0.06, 0.04, 0.02], rng), _wood_knock(rng, 250, 0.15) * 0.4), ns(0.85 + k * 0.17))
    return softclip(verb(y, "room", 0.15) * 1.2, 1.4)


@sound("kin_trap", 1, loud=-13)
def kin_trap(rng, v):
    """The spike board set and sprung: a snap of green wood and iron teeth jumping."""
    n = ns(0.9)
    y = np.zeros(n)
    place(y, mixl(burst(ns(0.08), rng, 800, 7000, 0.01) * 0.9, _wood_knock(rng, 300, 0.2) * 0.6), 0)
    for k in range(5):
        place(y, partials(rng.uniform(900, 1400), ns(0.4), [1, 2.4, 3.9], [0.25, 0.14, 0.07], [0.12, 0.08, 0.05], rng), ns(0.04 + k * 0.018))
    place(y, _twang(rng, 160, 0.4) * 0.4, ns(0.03))
    return verb(y, "room", 0.12)


@sound("kin_lookout", 1, loud=-13)
def kin_lookout(rng, v):
    """The post driven in, a creak as it takes its weight, the lamp catching with a soft whoomph."""
    n = ns(1.8)
    y = np.zeros(n)
    place(y, mixl(_thud(rng, ns(0.5), 100, 40, 0.1, 1.0), _wood_knock(rng, 170, 0.3) * 0.6), 0)
    cr = fft_filter(saw(np.linspace(70, 55, ns(0.5)) * (1 + 0.1 * smooth_rand(ns(0.5), 20, rng, lo=-1, hi=1)), ns(0.5)), band(200, 1800))
    place(y, cr * env_points(ns(0.5), [(0, 0), (0.2, 1), (1, 0)]) * 0.25, ns(0.25))
    wh = fft_filter(pink(ns(0.8), rng, False), band(100, 1500)) * env_points(ns(0.8), [(0, 0), (0.15, 1), (1, 0)]) * 0.8
    place(y, wh + crackles(ns(0.8), rng, 90, 1500, 6000, 0.003, env_exp(ns(0.8), 0.4)) * 0.4, ns(0.75))
    return verb(y, "room", 0.12)


@sound("kin_salt", 2, loud=-15, fmt="wav")
def kin_salt(rng, v):
    """Sister Evander's thrown salt: a flick and a hissing scatter of grains."""
    n = ns(0.6)
    y = whoosh(ns(0.2), rng, 900, 2500, 1200, 0.4, 0.3) * 0.4
    y = np.pad(y, (0, n - len(y)))
    place(y, crackles(ns(0.45), rng, 1600, 3000, 10000, 0.0012, env_exp(ns(0.45), 0.15, 0.01)) * 0.9, ns(0.12))
    return y


@sound("kin_hex", 1, loud=-13)
def kin_hex(rng, v):
    """A brand burned into the air: a low dissonant drone swells, a sizzle, a breath of voices."""
    n = ns(1.6)
    y = np.zeros(n)
    dr = (saw(55, n) + saw(55 * 1.06, n) * 0.8 + saw(82.4 * 1.01, n) * 0.5)
    dr = fft_filter(dr, lp(700, 2)) * env_points(n, [(0, 0), (0.3, 1), (0.7, 0.6), (1, 0)]) * 0.5
    y += dr
    place(y, crackles(ns(0.8), rng, 800, 2000, 8000, 0.002, env_exp(ns(0.8), 0.3, 0.002)) * 0.8, ns(0.25))
    vo = formant(fft_filter(white(ns(1.0), rng), band(300, 5000)), "o", 1.05) * env_swell(ns(1.0), 0.5) * 0.6
    place(y, vo, ns(0.2))
    return verb(y, "hall", 0.3)


@sound("kin_whisper", 1, loud=-14)
def kin_whisper(rng, v):
    """A name whispered by many mouths at once, sliding past the ear."""
    n = ns(2.0)
    y = np.zeros(n)
    for k in range(7):
        d = rng.uniform(0.25, 0.5)
        m = ns(d)
        src = fft_filter(white(m, rng), band(400, 7000))
        vs = ["a", "e", "i", "o", "u"]
        w = formant_morph(src, vs[rng.integers(5)], vs[rng.integers(5)], np.linspace(0, 1, m), rng.uniform(0.95, 1.2))
        w *= env_points(m, [(0, 0), (0.2, 1), (0.6, 0.7), (1, 0)])
        place(y, w * rng.uniform(0.4, 0.8), ns(rng.uniform(0.0, 1.4)))
    place(y, fft_filter(saw(60, ns(1.8)), lp(300)) * env_swell(ns(1.8), 0.6) * 0.15, ns(0.1))
    return verb(y, "hall", 0.4)


@sound("kin_lamp", 2, loud=-15, fmt="wav")
def kin_lamp(rng, v):
    """Pryce's arc lamp flared at a target: a fizzing electric pop."""
    n = ns(0.5)
    y = burst(n, rng, 2000, 10000, 0.02) * 0.6
    buzz = fft_filter(pulse(rng.uniform(110, 130), n, 0.2), band(200, 5000)) * env_exp(n, 0.12, 0.003) * 0.35
    y += buzz + crackles(n, rng, 500, 3000, 10000, 0.001, env_exp(n, 0.15)) * 0.5
    return y


@sound("kin_tuning", 1, loud=-13)
def kin_tuning(rng, v):
    """The great fork struck: a pure, beating tone that rings the air flat, with a ripple of low pressure."""
    n = ns(2.6)
    t = tvec(n)
    f = 440.0
    tone = (sine(f, n) + sine(f * 1.004, n) * 0.6) * np.exp(-t / 1.2) * 0.5 + sine(f * 6.27, n) * np.exp(-t / 0.08) * 0.25
    y = tone + burst(n, rng, 1500, 8000, 0.004) * 0.3
    rip = drop(90, 50, n, 0.3) * env_exp(n, 0.5, 0.01) * 0.35 * (1 + 0.5 * np.sin(2 * np.pi * 7 * t))
    return verb(y + rip, "hall", 0.25)


@sound("kin_notes", 1, loud=-16)
def kin_notes(rng, v):
    """Field notes: pages riffled, a pencil scratching fast."""
    n = ns(1.2)
    y = np.zeros(n)
    place(y, paper(rng, 1) * 0.8, 0)
    place(y, paper(rng, 2) * 0.6, ns(0.25))
    for k in range(5):
        sc = fft_filter(white(ns(0.08), rng), band(2500, 8000)) * env_points(ns(0.08), [(0, 0), (0.2, 1), (1, 0)])
        place(y, sc * 0.35, ns(0.55 + k * 0.1))
    return y


@sound("kin_jar", 1, loud=-13)
def kin_jar(rng, v):
    """Something drawn into a specimen jar: a sucking swell, a glass clink, the lid screwed tight."""
    n = ns(1.6)
    y = np.zeros(n)
    m = ns(0.7)
    sw = tv_filter(pink(m, rng, False), lambda tt, f: bp((400 * 8 ** np.clip(tt / 0.7, 0, 1))[:, None], 0.5)(f), 1024, 256)
    place(y, sw * env_swell(m, 0.85, 2.0) * 1.2, 0)
    place(y, _glass_clink(rng, 2500, 0.8) * 0.9, ns(0.68))
    for k in range(4):
        place(y, mixl(burst(ns(0.04), rng, 1500, 6000, 0.006) * 0.25, _glass_clink(rng, 3200, 0.05) * 0.1), ns(0.95 + k * 0.06))
    return verb(y, "room", 0.15)


@sound("kin_ladle", 2, loud=-14, fmt="wav")
def kin_ladle(rng, v):
    """Brother Ambrose's ladle: a swing and a hollow, comic bonk."""
    n = ns(0.7)
    y = np.zeros(n)
    place(y, swing_blunt(rng, v) * 0.4, 0)
    bonk = partials(rng.uniform(340, 420), ns(0.45), [1, 1.6, 2.3, 3.1], [0.5, 0.3, 0.2, 0.1], [0.12, 0.08, 0.05, 0.03], rng)
    bonk = bonk * (1 + 0.15 * np.sin(2 * np.pi * 9 * tvec(ns(0.45))))
    place(y, bonk + _thud(rng, ns(0.45), 160, 80, 0.04, 0.5), ns(0.2))
    return y


@sound("kin_pie", 1, loud=-13)
def kin_pie(rng, v):
    """A pie, thrown: a wobbling whoosh and a fat, wet splat."""
    n = ns(1.1)
    y = np.zeros(n)
    place(y, whoosh(ns(0.4), rng, 250, 900, 400, 0.5, 0.4) * 0.6, 0)
    sp = mixl(burst(ns(0.5), rng, 150, 3000, 0.06) * 1.2, _thud(rng, ns(0.4), 130, 60, 0.05, 0.6))
    for k in range(8):
        f = rng.uniform(500, 1400)
        place(sp, drop(f * 1.4, f, ns(0.05), 0.01) * env_exp(ns(0.05), 0.02) * 0.2, ns(rng.uniform(0.03, 0.3)))
    place(y, sp, ns(0.4))
    return verb(y, "room", 0.12)


@sound("kin_broth", 1, loud=-15)
def kin_broth(rng, v):
    """A pot set down hot: a clank, a hiss of steam, bubbling."""
    n = ns(2.0)
    y = np.zeros(n)
    place(y, mixl(partials(300, ns(0.5), [1, 2.1, 3.3], [0.3, 0.2, 0.1], [0.15, 0.1, 0.05], rng), _thud(rng, ns(0.3), 100, 50, 0.05, 0.5)), 0)
    place(y, fft_filter(white(ns(1.2), rng), band(3000, 9000)) * env_points(ns(1.2), [(0, 0), (0.1, 1), (1, 0)]) * 0.25, ns(0.1))
    for k in range(18):
        f = rng.uniform(250, 700)
        place(y, drop(f * 1.6, f, ns(0.06), 0.015) * env_exp(ns(0.06), 0.02) * 0.18, ns(rng.uniform(0.3, 1.9)))
    return verb(y, "room", 0.12)


@sound("kin_bow", 2, loud=-15, fmt="wav")
def kin_bow(rng, v):
    """Wren's bow: a short draw creak, a release twang and the arrow's hiss."""
    return proj_release(rng, v)


@sound("kin_volley", 1, loud=-12)
def kin_volley(rng, v):
    """A volley: three quick releases, the arrows whistling up and coming down in a patter of thunks."""
    n = ns(1.9)
    y = np.zeros(n)
    for k in range(3):
        place(y, _twang(rng, rng.uniform(95, 125), 0.4) * 0.7, ns(k * 0.09))
    wh = tv_filter(white(ns(0.9), rng), lambda tt, f: bp((2500 + 1500 * np.sin(np.pi * np.clip(tt / 0.9, 0, 1)))[:, None], 0.25)(f), 1024, 256)
    place(y, wh * env_swell(ns(0.9), 0.4) * 0.35, ns(0.15))
    for k in range(9):
        place(y, mixl(_wood_knock(rng, rng.uniform(250, 380), 0.12) * 0.5, burst(ns(0.08), rng, 200, 2000, 0.01) * 0.4), ns(rng.uniform(0.95, 1.35)))
    return verb(y, "hall", 0.12)


@sound("kin_snare", 1, loud=-14)
def kin_snare(rng, v):
    """A snare springs: a rope zips tight and snaps."""
    n = ns(0.6)
    y = np.zeros(n)
    z = tv_filter(white(ns(0.16), rng), lambda tt, f: bp((800 * 5 ** np.clip(tt / 0.16, 0, 1))[:, None], 0.4)(f), 512, 128)
    place(y, z * env_swell(ns(0.16), 0.8) * 0.7, 0)
    place(y, mixl(burst(ns(0.1), rng, 300, 5000, 0.008) * 1.0, _twang(rng, 210, 0.3) * 0.4), ns(0.15))
    return y


@sound("kin_mark", 1, loud=-15)
def kin_mark(rng, v):
    """The hunter's mark: a bright tink and a rising whistle."""
    n = ns(1.0)
    y = partials(1760, n, [1, 2.76, 5.4], [0.35, 0.2, 0.1], [0.35, 0.2, 0.1], rng)
    m = ns(0.5)
    wh = sine(np.linspace(1200, 2400, m), m) * env_swell(m, 0.8) * 0.12
    place(y, wh, ns(0.05))
    return verb(y, "room", 0.2)


@sound("kin_shotgun", 1, loud=-10)
def kin_shotgun(rng, v):
    """Marta's shotgun from under the counter: a pump, a wide blast, pellets rattling, a shell on the floor."""
    n = ns(2.0)
    y = np.zeros(n)
    place(y, mixl(_wood_knock(rng, 260, 0.1) * 0.6, burst(ns(0.08), rng, 1000, 6000, 0.01) * 0.5), 0)
    place(y, _wood_knock(rng, 300, 0.1) * 0.6, ns(0.12))
    place(y, shot(rng, 1) * 1.1 + shot(rng, 2) * 0.5, ns(0.3))
    place(y, crackles(ns(0.5), rng, 300, 1500, 7000, 0.002, env_exp(ns(0.5), 0.15)) * 0.6, ns(0.33))
    place(y, partials(2400, ns(0.3), [1, 2.4], [0.2, 0.1], [0.05, 0.03], rng), ns(1.2))
    return y


@sound("kin_revive", 1, loud=-15)
def kin_revive(rng, v):
    """Hauling someone back: a slow warm swell under a heartbeat that steadies."""
    n = ns(3.0)
    t = tvec(n)
    pad = sum(tri(f * (1 + 0.002 * k), n) * a for k, (f, a) in enumerate(((220, 0.3), (277.2, 0.2), (329.6, 0.2), (440, 0.1))))
    pad = fft_filter(pad, lp(1800, 2)) * env_points(n, [(0, 0), (0.6, 1), (1, 0.2)]) * 0.45
    y = pad
    for k, tt in enumerate((0.1, 0.38, 0.95, 1.23, 1.8, 2.08)):
        place(y, drop(70, 40, ns(0.15), 0.03) * env_exp(ns(0.15), 0.05, 0.002) * (0.5 if k % 2 else 0.8) * (0.6 + 0.2 * k / 5), ns(tt))
    return verb(y, "hall", 0.3)


@sound("kin_rankup", 1, loud=-13)
def kin_rankup(rng, v):
    """Bond deepened: two voices of a bell that meet in one chord."""
    n = ns(2.6)
    y = np.zeros(n)
    for k, f in enumerate((392, 494, 587, 784)):
        place(y, bell(f, 1.8, rng, 0.8, 0.8) * 0.3, ns(k * 0.11))
    for k, f in enumerate((294, 370, 440)):
        place(y, bell(f, 1.8, rng, 0.8, 0.6) * 0.22, ns(0.05 + k * 0.11))
    pad = sum(sine(f, ns(1.8)) * 0.1 for f in (196, 294, 392, 494)) * env_points(ns(1.8), [(0, 0), (0.3, 1), (1, 0)])
    place(y, pad, ns(0.5))
    return verb(y, "hall", 0.35)


@sound("kin_downed", 1, loud=-13)
def kin_downed(rng, v):
    """A companion goes down: a heavy fall, the world muffling, a slow heartbeat."""
    n = ns(2.6)
    y = np.zeros(n)
    place(y, mixl(_thud(rng, ns(0.6), 90, 35, 0.15, 1.4), burst(ns(0.3), rng, 200, 2000, 0.05) * 0.4), 0)
    dr = fft_filter(saw(48, ns(2.3)) + saw(48 * 1.5 * 0.995, ns(2.3)) * 0.5, lp(260)) * env_points(ns(2.3), [(0, 0), (0.2, 1), (1, 0)]) * 0.35
    place(y, dr, ns(0.15))
    for k, tt in enumerate((0.6, 0.85, 1.6, 1.85)):
        place(y, drop(62, 38, ns(0.15), 0.03) * env_exp(ns(0.15), 0.05, 0.002) * (0.8 if k % 2 == 0 else 0.5), ns(tt))
    return verb(y, "hall", 0.25)
