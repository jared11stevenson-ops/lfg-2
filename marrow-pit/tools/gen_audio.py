#!/usr/bin/env python3
"""Generate placeholder audio (stdlib only). Run from marrow-pit/: python3 tools/gen_audio.py"""
import wave, struct, math, random, json, os
SR = 44100
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "audio", "placeholder")
rng = random.Random(1337)
S = 20  # loop length (s); 30 s would exceed the 15 MB budget
TAU = 2 * math.pi

def n(sec): return int(SR * sec)
def sine(f, sec, ph=0.0): return [math.sin(TAU * f * i / SR + ph) for i in range(n(sec))]
def saw(f, sec): return [2 * ((f * i / SR) % 1.0) - 1 for i in range(n(sec))]
def noise(sec): return [rng.uniform(-1, 1) for _ in range(n(sec))]
def lp(x, fc):
    a = 1 - math.exp(-TAU * fc / SR); y = 0.0; o = []
    for v in x:
        y += a * (v - y); o.append(y)
    return o
def hp(x, fc):
    l = lp(x, fc); return [a - b for a, b in zip(x, l)]
def bp(x, lo, hi): return hp(lp(x, hi), lo)
def env(x, a=0.005, d=None, curve=3.0):
    L = len(x); d = d if d is not None else L / SR; o = []
    for i, v in enumerate(x):
        t = i / SR
        e = min(1, t / a) if a > 0 else 1
        e *= max(0.0, 1 - t / d) ** curve if d else 1
        o.append(v * e)
    return o
def mix(*xs):
    L = max(len(x) for x in xs); o = [0.0] * L
    for x in xs:
        for i, v in enumerate(x): o[i] += v
    return o
def gain(x, g): return [v * g for v in x]
def cat(*xs):
    o = []
    for x in xs: o += x
    return o
def delay(x, sec): return [0.0] * n(sec) + x
def sweep(f0, f1, sec, shape="sine"):
    o = []; ph = 0.0; L = n(sec)
    for i in range(L):
        f = f0 + (f1 - f0) * i / L; ph += f / SR
        o.append(math.sin(TAU * ph) if shape == "sine" else 2 * (ph % 1) - 1)
    return o
def norm(x, peak=0.7):
    m = max(abs(v) for v in x) or 1; return [v * peak / m for v in x]
def seamless(x, xf=0.5):
    """Crossfade tail into head so loop start/end match."""
    k = n(xf); L = len(x) - k
    o = x[:L]
    for i in range(k):
        t = i / k
        o[i] = x[i] * t + x[L + i] * (1 - t)
    return o
def write(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", max(-32767, min(32767, int(v * 32767)))) for v in x))
def tone(f, sec, a=0.005, curve=3.0, shape="sine"):
    return env(sine(f, sec) if shape == "sine" else saw(f, sec), a, sec, curve)
def thud(f=70, sec=0.3): return env(sweep(f * 2, f, sec), 0.002, sec, 3)
def burst(lo, hi, sec, curve=3): return env(bp(noise(sec), lo, hi), 0.002, sec, curve)

sfx = {}
sfx["ui_tap"] = gain(tone(900, 0.06, 0.001), 0.6)
sfx["ui_confirm"] = cat(tone(600, 0.1), tone(900, 0.18))
sfx["ui_back"] = cat(tone(700, 0.08), tone(450, 0.14))
sfx["ui_error"] = gain(env(mix(saw(130, 0.35), saw(137, 0.35)), 0.005, 0.35, 1.5), 0.5)
sfx["feed"] = mix(*[delay(burst(200, 1500, 0.08), 0.12 * k) for k in range(4)])
sfx["calm"] = env(mix(sine(220, 1.2), sine(330, 1.2), sine(277, 1.2)), 0.3, 1.2, 1.5)
sfx["bone_drop"] = mix(*[delay(gain(tone(f, 0.12, 0.001, 4), 0.7), t) for f, t in [(1400, 0), (1900, 0.09), (1100, 0.17)]])
sfx["coin"] = cat(tone(1760, 0.08, 0.001), tone(2349, 0.5, 0.001, 4))
sfx["hit_light"] = mix(burst(800, 6000, 0.12), thud(120, 0.12))
sfx["hit_heavy"] = mix(burst(200, 4000, 0.3), gain(thud(55, 0.5), 1.5))
sfx["miss"] = env(bp(noise(0.3), 300, 3000), 0.1, 0.3, 1.5)
sfx["creature_growl"] = env(lp(mix(saw(60, 1.0), saw(63, 1.0), gain(noise(1.0), 0.4)), 400), 0.1, 1.0, 1.2)
sfx["creature_howl"] = env(mix(sweep(300, 500, 1.4, "saw"), sweep(305, 520, 1.4, "saw")), 0.2, 1.4, 1.2)
sfx["creature_howl"] = lp(sfx["creature_howl"], 1500)
sfx["creature_hurt"] = lp(env(sweep(600, 250, 0.4, "saw"), 0.005, 0.4, 2), 2000)
sfx["creature_die"] = lp(env(mix(sweep(300, 40, 1.3, "saw"), gain(noise(1.3), 0.15)), 0.02, 1.3, 1.5), 900)
sfx["crowd_cheer"] = env(mix(bp(noise(1.4), 400, 2500), gain(bp(noise(1.4), 1500, 4000), 0.5)), 0.4, 1.4, 1.2)
sfx["crowd_jeer"] = env(mix(bp(noise(1.2), 150, 900), gain(sweep(180, 110, 1.2, "saw"), 0.3)), 0.2, 1.2, 1.3)
sfx["crowd_hush"] = env(bp(noise(1.5), 2000, 7000), 0.1, 1.5, 1.0)
sfx["verdict_spare"] = mix(tone(440, 1.3, 0.05, 2), tone(660, 1.3, 0.05, 2), tone(554, 1.3, 0.05, 2))
sfx["verdict_slay"] = mix(gain(thud(45, 1.2), 1.5), tone(98, 1.2, 0.01, 2), tone(104, 1.2, 0.01, 2))
sfx["gate_open"] = mix(env(lp(sweep(80, 50, 1.4, "saw"), 300), 0.1, 1.4, 1), env(bp(noise(1.4), 100, 600), 0.2, 1.4, 1))
sfx["gate_slam"] = mix(gain(thud(50, 0.8), 1.6), burst(100, 3000, 0.4), delay(gain(tone(200, 0.5, 0.001, 4), 0.3), 0.02))
sfx["breach_alarm"] = cat(*[env(saw(f, 0.25), 0.005, 0.25, 0.7) for f in (520, 390, 520, 390, 520)])
sfx["week_advance"] = mix(gain(tone(110, 1.3, 0.01, 2), 1), delay(tone(165, 1.0, 0.01, 2), 0.25), delay(tone(82, 1.0, 0.01, 2), 0.5))
sfx["ceremony_bell"] = mix(*[gain(tone(f, 1.4, 0.001, 2.5), g) for f, g in [(220, 1), (550, .6), (594, .5), (880, .3)]])

def drone(sec, freqs, cutoff, noise_amt=0.1, lfo=0.2):
    L = n(sec); out = [0.0] * L
    for f in freqs:
        # frequencies snapped to integer cycles per loop for seamless phase
        f = round(f * sec) / sec
        for i in range(L):
            out[i] += (2 * ((f * i / SR) % 1) - 1) * 0.5 + math.sin(TAU * f * i / SR)
    out = lp(out, cutoff)
    k = round(lfo * sec) / sec
    return [v * (0.75 + 0.25 * math.sin(TAU * k * i / SR)) + 0 for i, v in enumerate(out)], L

def loop_noise(sec, lo, hi, lfo=0.1):
    x = bp(noise(sec + 1), lo, hi)
    x = seamless(x, 1.0)[:n(sec)]
    k = round(lfo * sec) / sec
    return [v * (0.7 + 0.3 * math.sin(TAU * k * i / SR)) for i, v in enumerate(x)]

amb = {}
d = loop_noise(S, 40, 400, 0.1)
drips = [0.0] * n(20)
for _ in range(14):
    t = rng.uniform(0, S - 2); f = rng.uniform(900, 1800); tt = tone(f, 0.15, 0.001, 5)
    s = n(t)
    for i, v in enumerate(tt): drips[s + i] += v * 0.7
amb["enclosure_drip"] = mix(gain(d, 0.5), drips)
amb["arena_murmur"] = mix(loop_noise(S, 200, 1200, 0.07), gain(loop_noise(S, 800, 3000, 0.13), 0.4))
amb["city_wind"] = mix(loop_noise(S, 100, 900, 0.05), gain(loop_noise(S, 600, 2500, 0.11), 0.5))

music = {}
def beats(sec, bpm, pattern, fn, g=1.0):
    out = [0.0] * n(sec); step = 60 / bpm / 2
    for i in range(int(sec / step)):
        if pattern[i % len(pattern)]:
            s = n(i * step); h = fn()
            for j, v in enumerate(h):
                if s + j < len(out): out[s + j] += v * g
    return out
x, _ = drone(S, [55, 82.5, 110.3], 400, lfo=0.1)
music["hub_dread"] = mix(gain(x, 0.6), gain(loop_noise(S, 30, 300, 0.07), 0.3), beats(S, 30, [1, 0, 0, 0, 0, 0, 0, 0], lambda: thud(45, 1.2), 0.5))
x, _ = drone(S, [73.4, 77.8, 146.8], 700, lfo=0.25)
music["expedition_tension"] = mix(gain(x, 0.5), gain(loop_noise(S, 800, 3000, 0.2), 0.12), beats(S, 90, [1, 0, 0, 1, 0, 0, 1, 0], lambda: thud(60, 0.3), 0.4))
x, _ = drone(S, [49, 73.5], 250, lfo=0.125)
music["arena_drums"] = mix(gain(x, 0.4), beats(S, 120, [1, 0, 1, 1, 1, 0, 1, 0], lambda: thud(70, 0.35), 0.8),
                           beats(S, 120, [0, 0, 1, 0, 0, 0, 1, 0], lambda: burst(300, 3000, 0.12), 0.3))
x, _ = drone(S, [65.4, 77.8, 98.0, 130.8], 500, lfo=0.1)
bell = beats(S, 15, [1, 0, 0, 0], lambda: mix(tone(196, 2.5, 0.001, 2.5), gain(tone(466, 2.5, 0.001, 3), 0.4)), 0.35)
music["verdict_dirge"] = mix(gain(x, 0.6), bell)
# wrap tails of one-shots in music back to the head for seamless loops
for k, v in music.items():
    pass

def wrap(x, L):
    o = x[:L]
    for i in range(L, len(x)): o[i - L] += x[i]
    return o[:L]
for k in music: music[k] = wrap(music[k], n(S))
for k in amb: amb[k] = wrap(amb[k], n(S))

entries = []
for cat_, d_, prefix, bus, loop in (("sfx", sfx, "sfx", "sfx", False), ("amb", amb, "amb", "ambience", True), ("music", music, "music", "music", True)):
    for name, x in d_.items():
        peak = 0.8 if cat_ == "sfx" else (0.5 if cat_ == "amb" else 0.6)
        x = norm(x, peak)
        write(os.path.join(OUT, cat_, name + ".wav"), x)
        entries.append({"id": f"{prefix}.{name}", "path": f"res://assets/audio/placeholder/{cat_}/{name}.wav",
                        "placeholder": True, "loop": loop, "bus": bus})
with open(os.path.join(ROOT, "data", "asset_manifest_audio.json"), "w") as f:
    json.dump({"entries": entries}, f, indent=1)
print(len(entries), "entries")
