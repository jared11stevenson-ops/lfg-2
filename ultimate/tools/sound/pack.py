"""Cut, level and pack the generated sounds: python pack.py <raw folder> <voice.wav> <voice.json> <out folder>
Writes fx.mp3, voice.mp3 and index.js, which lists where each take sits as [start, length]. Needs numpy, soundfile and ffmpeg."""
import sys, os, json, subprocess, numpy as np, soundfile as sf
RAW, VW, VJ, OUT = sys.argv[1:5]; SR = 44100
def load(n):
    x, sr = sf.read(f'{RAW}/{n}.wav', dtype='float32'); x = x.mean(1) if x.ndim > 1 else x; m = int(len(x) * SR / sr); return np.interp(np.arange(m) * sr / SR, np.arange(len(x)), x).astype('f4')
def env(x, ms=8): n = int(SR * ms / 1000); return np.sqrt(np.convolve(x * x, np.ones(n) / n, 'same') + 1e-12)
def high(x, fc):  # one-pole rumble filter, run twice
    F = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR); return np.fft.irfft(F * (f ** 2 / (f ** 2 + fc ** 2)), len(x)).astype('f4')
def fade(x, a, b): x = x.copy(); a, b = int(a * SR), int(b * SR); x[:a] *= np.linspace(0, 1, a); x[-b:] *= np.linspace(1, 0, b) ** 1.5; return x
def level(x, rms=None, peak=None): return x * ((rms / np.sqrt(np.mean(x * x))) if rms else (peak / (np.abs(x).max() + 1e-9)))
def limit(x, c=.89): return (np.tanh(x / c) * c).astype('f4')
def hits(n, length, count, pre=.012, gap=.35, fc=90, peak=.85, floor=.12):
    """Find separate events in one long take and return the best few."""
    x = high(load(n), fc); e = env(x); top = e.max(); out = []; i = 0
    while i < len(x):
        if e[i] > top * floor:
            j = i + int(np.argmax(e[i:i + int(.12 * SR)])); quiet = e[max(0, i - int(.10 * SR)):i].mean() if i > 200 else 0; out.append((e[j] / (quiet + top * .02), i)); i += int(max(gap, length * .8) * SR)
        else: i += 40
    out = [o for o in sorted(out, reverse=True) if o[1] + int(.06 * SR) < len(x)][:count]; return [level(fade(x[max(0, i - int(pre * SR)):i + int(length * SR)], .003, min(.12, length * .4)), peak=peak) for _, i in out]
def one(n, length, rms, fin=.02, fout=.6, fc=60, start=0): x = high(load(n), fc)[int(start * SR):]; return [limit(level(fade(x[:int(length * SR)], fin, fout), rms=rms))]
def loop(n, length, rms, cross=1.6, fc=60, start=1.0):
    """A stretch whose tail is blended into its head, so it repeats without a seam."""
    x = high(load(n), fc)[int(start * SR):]; L, C = int(length * SR), int(cross * SR); y = x[:L + C].copy(); g = np.sqrt(env(y, 900)); y = y / (g / g.mean() + .15); k = np.linspace(0, np.pi / 2, C); y[:C] = y[:C] * np.sin(k) + y[L:L + C] * np.cos(k); return [limit(level(y[:L], rms=rms))]
PLAN = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cuts.json')))
buf, pos, FX = [], 0, {}
def put(key, clips, looped):
    global pos
    for c in clips:
        pad = int(.08 * SR); body = np.concatenate([c[-pad:], c, c[:pad]]) if looped else np.concatenate([np.zeros(pad, 'f4'), c, np.zeros(pad, 'f4')]); FX.setdefault(key, []).append([round((pos + pad) / SR, 4), round(len(c) / SR, 4)]); buf.append(body); pos += len(body)
for key, (how, n, args) in PLAN.items():
    if not os.path.exists(f'{RAW}/{n}.wav'): print('no take for', key); continue
    put(key, {'hits': hits, 'one': one, 'loop': loop}[how](n, **args), how == 'loop')
os.makedirs(OUT, exist_ok=True); x = np.concatenate(buf); sf.write('/tmp/fx.wav' if not os.environ.get('TMPDIR') else os.environ['TMPDIR'] + '/fx.wav', x, SR); T = os.environ.get('TMPDIR', '/tmp') + '/fx.wav'
run = lambda *a: subprocess.run(['ffmpeg', '-v', 'error', '-y', *a], check=True, stdin=subprocess.DEVNULL)
run('-i', T, '-c:a', 'libmp3lame', '-b:a', '96k', '-ac', '1', OUT + '/fx.mp3'); run('-i', VW, '-c:a', 'libmp3lame', '-b:a', '56k', '-ac', '1', OUT + '/voice.mp3')
V = json.load(open(VJ)); js = lambda o: '{\n' + ',\n'.join(f"  {json.dumps(k)}: {json.dumps(v)}" for k, v in o.items()) + ',\n}'
open(OUT + '/index.js', 'w').write('// Where each sound sits inside fx.mp3 and voice.mp3: [start, length] in seconds. Written by tools/sound/pack.py.\nexport const FX = ' + js(FX) + ';\nexport const VOICE = ' + js(V) + ';\n')
print({k: len(v) for k, v in FX.items()}, round(pos / SR), 's', os.path.getsize(OUT + '/fx.mp3'), os.path.getsize(OUT + '/voice.mp3'))
