"""Small numpy DSP toolkit for the ASHWICK offline sound pipeline.

Everything here is original synthesis: noise shaping, FFT filters (static and
time-varying via STFT), band-limited oscillators (polyBLEP), FM, Karplus-Strong,
additive bells, formant filters, generated impulse-response reverbs, granular
clouds. Loop-friendly: functions take `circular=True` so that a loop of exactly
N samples wraps its own tails (filters, reverb, events) and is seamless.
"""
import numpy as np

SR = 44100


# ----------------------------------------------------------------- utils
def ns(sec):
    return int(round(sec * SR))


def tvec(n):
    return np.arange(n) / SR


def mtof(m):
    return 440.0 * 2.0 ** ((np.asarray(m, float) - 69.0) / 12.0)


def db(x):
    return 10.0 ** (x / 20.0)


def loopf(f, L):
    """Snap a frequency so it completes an integer number of cycles in L seconds."""
    return max(1.0, round(f * L)) / L


def nextpow2(n):
    return 1 << int(np.ceil(np.log2(max(2, n))))


def stereo(x):
    x = np.asarray(x, float)
    return np.stack([x, x], 1) if x.ndim == 1 else x


def mono(x):
    x = np.asarray(x, float)
    return x.mean(1) if x.ndim == 2 else x


def pan(x, p):
    """Constant-power pan, p in [-1, 1]. Mono in, stereo out."""
    x = mono(x)
    a = (p + 1.0) * np.pi / 4.0
    return np.stack([x * np.cos(a), x * np.sin(a)], 1)


def place(buf, sig, start, circular=False, gain=1.0):
    """Add sig into buf at sample `start` (wrapping if circular)."""
    n = buf.shape[0]
    if buf.ndim == 2 and sig.ndim == 1:
        sig = stereo(sig)
    if buf.ndim == 1 and sig.ndim == 2:
        sig = mono(sig)
    L = sig.shape[0]
    start = int(start)
    if circular:
        start %= n
        pos = 0
        while pos < L:
            s = (start + pos) % n
            k = min(L - pos, n - s)
            buf[s:s + k] += sig[pos:pos + k] * gain
            pos += k
    else:
        if start >= n or start + L <= 0:
            return
        a = max(0, -start)
        k = min(L, n - start)
        buf[start + a:start + k] += sig[a:k] * gain


def fade(x, fin=0.001, fout=0.01):
    x = np.array(x, float)
    a = min(ns(fin), x.shape[0] // 2)
    b = min(ns(fout), x.shape[0] // 2)
    if a > 0:
        w = np.linspace(0, 1, a)
        x[:a] *= w if x.ndim == 1 else w[:, None]
    if b > 0:
        w = np.linspace(1, 0, b)
        x[-b:] *= w if x.ndim == 1 else w[:, None]
    return x


def resample(x, ratio):
    """Change playback speed by `ratio` (2.0 = an octave up, half length)."""
    x = np.asarray(x, float)
    n = x.shape[0]
    m = max(2, int(n / ratio))
    src = np.linspace(0, n - 1, m)
    if x.ndim == 1:
        return np.interp(src, np.arange(n), x)
    return np.stack([np.interp(src, np.arange(n), x[:, c]) for c in range(x.shape[1])], 1)


def softclip(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive)


def smooth_rand(n, rate, rng, circular=False, lo=0.0, hi=1.0):
    """Slow random control signal (band-limited noise) in [lo, hi]."""
    w = rng.standard_normal(n)
    y = fft_filter(w, lambda f: lp(rate, 2)(f), circular=circular)
    y = (y - y.min()) / (y.max() - y.min() + 1e-12)
    return lo + (hi - lo) * y


# ----------------------------------------------------------------- noise
def white(n, rng):
    return rng.uniform(-1, 1, n)


def colored(n, rng, slope_db_oct=-3.0, circular=True):
    """Noise with a spectral slope (-3 pink, -6 brown)."""
    N = n if circular else nextpow2(n)
    X = np.fft.rfft(rng.standard_normal(N))
    f = np.fft.rfftfreq(N, 1 / SR)
    f[0] = f[1]
    X *= (f / 1000.0) ** (slope_db_oct / 6.0206)
    X[0] = 0
    y = np.fft.irfft(X, N)[:n]
    return y / (np.abs(y).max() + 1e-12)


def pink(n, rng, circular=True):
    return colored(n, rng, -3.0, circular)


def brown(n, rng, circular=True):
    return colored(n, rng, -6.0, circular)


# ----------------------------------------------------------------- filter shapes (gain vs frequency)
def lp(fc, order=2):
    return lambda f: 1.0 / np.sqrt(1.0 + (f / fc) ** (2 * order))


def hp(fc, order=2):
    return lambda f: 1.0 / np.sqrt(1.0 + (fc / np.maximum(f, 1e-3)) ** (2 * order))


def bp(fc, sigma_oct=0.5):
    return lambda f: np.exp(-0.5 * (np.log2(np.maximum(f, 1e-3) / fc) / sigma_oct) ** 2)


def band(lo, hi, order=2):
    a, b = hp(lo, order), lp(hi, order)
    return lambda f: a(f) * b(f)


def peaks(centers, widths, gains):
    def g(f):
        out = np.zeros_like(f)
        for c, w, a in zip(centers, widths, gains):
            out = out + a * bp(c, w)(f)
        return out
    return g


def mul(*gs):
    def g(f):
        out = np.ones_like(f)
        for x in gs:
            out = out * x(f)
        return out
    return g


def fft_filter(x, gain, circular=False):
    x = np.asarray(x, float)
    n = x.shape[0]
    N = n if circular else nextpow2(n + 8192)
    X = np.fft.rfft(x, N, axis=0)
    f = np.fft.rfftfreq(N, 1 / SR)
    g = gain(f) if callable(gain) else gain
    if X.ndim == 2:
        g = g[:, None]
    return np.fft.irfft(X * g, N, axis=0)[:n]


def tv_filter(x, gain_fn, nfft=2048, hop=512, circular=False):
    """Time-varying zero-phase filter. gain_fn(t[frames], f[bins]) -> (frames, bins)."""
    x = np.asarray(x, float)
    if x.ndim == 2:
        return np.stack([tv_filter(x[:, c], gain_fn, nfft, hop, circular) for c in range(x.shape[1])], 1)
    n = x.shape[0]
    if circular:
        reps = int(np.ceil(nfft / n)) + 1
        wrap = np.tile(x, reps)
        xp = np.concatenate([wrap[-nfft:], x, wrap[:nfft]])
    else:
        xp = np.concatenate([np.zeros(nfft), x, np.zeros(nfft)])
    win = np.hanning(nfft + 1)[:-1]
    nfr = (len(xp) - nfft) // hop + 1
    y = np.zeros(len(xp) + nfft)
    f = np.fft.rfftfreq(nfft, 1 / SR)
    chunk = 512
    for c0 in range(0, nfr, chunk):
        c1 = min(nfr, c0 + chunk)
        starts = hop * np.arange(c0, c1)
        idx = starts[:, None] + np.arange(nfft)[None, :]
        F = np.fft.rfft(xp[idx] * win, axis=1)
        t = (starts + nfft / 2 - nfft) / SR
        if circular:
            t = np.mod(t, n / SR)
        G = gain_fn(t, f)
        yf = np.fft.irfft(F * G, nfft, axis=1) * win
        for k in range(c1 - c0):
            s = starts[k]
            y[s:s + nfft] += yf[k]
    norm = np.sum(win ** 2) / hop
    return y[nfft:nfft + n] / norm


# ----------------------------------------------------------------- envelopes
def env_exp(n, tau, att=0.002):
    t = tvec(n)
    e = np.exp(-t / max(tau, 1e-4))
    a = ns(att)
    if a > 1:
        e[:a] *= np.linspace(0, 1, a)
    return e


def env_adsr(n, a=0.01, d=0.1, s=0.7, r=0.2):
    e = np.full(n, s, float)
    ia, idd, ir = ns(a), ns(d), ns(r)
    ia = min(ia, n)
    e[:ia] = np.linspace(0, 1, ia, endpoint=False) if ia > 0 else e[:ia]
    d_end = min(n, ia + idd)
    if d_end > ia:
        e[ia:d_end] = np.linspace(1, s, d_end - ia)
    ir = min(ir, n)
    if ir > 0:
        e[n - ir:] *= np.linspace(1, 0, ir)
    return e


def env_swell(n, peak=0.6, curve=2.0):
    """Rise to 1 at fraction `peak`, then fall to 0. Smooth (sine-power)."""
    t = np.linspace(0, 1, n)
    up = np.sin(np.clip(t / peak, 0, 1) * np.pi / 2) ** curve
    dn = np.cos(np.clip((t - peak) / (1 - peak + 1e-9), 0, 1) * np.pi / 2) ** curve
    return np.where(t < peak, up, dn)


def env_points(n, pts):
    """Piecewise-linear envelope from [(time_frac, value), ...]."""
    t = np.linspace(0, 1, n)
    xs, ys = zip(*pts)
    return np.interp(t, xs, ys)


# ----------------------------------------------------------------- oscillators
def _farr(f, n):
    return np.full(n, float(f)) if np.isscalar(f) else np.asarray(f, float)


def phase(f, n=None, ph0=0.0):
    f = _farr(f, n)
    return (np.cumsum(f) / SR + ph0) % 1.0


def sine(f, n=None, ph0=0.0):
    return np.sin(2 * np.pi * phase(f, n, ph0))


def _blep(ph, dt):
    y = np.zeros_like(ph)
    m = ph < dt
    x = ph[m] / dt[m]
    y[m] = x + x - x * x - 1.0
    m2 = ph > 1.0 - dt
    x = (ph[m2] - 1.0) / dt[m2]
    y[m2] = x * x + 2.0 * x + 1.0
    return y


def saw(f, n=None, ph0=0.0):
    f = _farr(f, n)
    dt = np.clip(f / SR, 1e-6, 0.5)
    ph = phase(f, None, ph0)
    return 2.0 * ph - 1.0 - _blep(ph, dt)


def pulse(f, n=None, duty=0.5, ph0=0.0):
    f = _farr(f, n)
    dt = np.clip(f / SR, 1e-6, 0.5)
    ph = phase(f, None, ph0)
    ph2 = (ph + duty) % 1.0
    a = 2.0 * ph - 1.0 - _blep(ph, dt)
    b = 2.0 * ph2 - 1.0 - _blep(ph2, dt)
    return (a - b) * 0.5


def tri(f, n=None, ph0=0.0):
    ph = phase(f, n, ph0)
    return 2.0 * np.abs(2.0 * ph - 1.0) - 1.0


def fm(fc, ratio, index, n=None, ph0=0.0):
    """Two-operator FM. index may be an array (envelope)."""
    fc = _farr(fc, n)
    n = len(fc)
    mod = np.sin(2 * np.pi * phase(fc * ratio))
    return np.sin(2 * np.pi * phase(fc) + _farr(index, n) * mod)


def vibrato(n, f0, rate=5.0, depth_cents=12.0, delay=0.3, rng=None, jitter=0.0):
    t = tvec(n)
    d = np.clip((t - delay) / 0.4, 0, 1) * depth_cents
    v = np.sin(2 * np.pi * rate * t + (rng.uniform(0, 6.28) if rng is not None else 0))
    f = f0 * 2.0 ** (d * v / 1200.0)
    if jitter > 0 and rng is not None:
        f = f * 2.0 ** (smooth_rand(n, 8.0, rng, lo=-1, hi=1) * jitter / 1200.0)
    return f


def supersaw(f, n, voices=5, cents=10.0, rng=None, spread=0.8):
    """Detuned saw stack, stereo."""
    out = np.zeros((n, 2))
    for i in range(voices):
        d = (i / max(1, voices - 1) - 0.5) * 2 * cents if voices > 1 else 0
        ff = _farr(f, n) * 2.0 ** (d / 1200.0)
        s = saw(ff, None, rng.uniform() if rng is not None else 0.0)
        p = (i / max(1, voices - 1) - 0.5) * 2 * spread if voices > 1 else 0
        out += pan(s, p)
    return out / np.sqrt(voices)


# ----------------------------------------------------------------- physical / additive models
def ks_pluck(freq, dur, rng, decay=0.996, bright=0.5, exc_lp=6000.0):
    n = ns(dur)
    P = max(2, int(round(SR / freq)))
    y = np.zeros(n + P + 1)
    exc = fft_filter(rng.uniform(-1, 1, P), lp(exc_lp, 1))
    y[1:P + 1] = exc
    s = np.clip(1.0 - bright, 0.0, 1.0) * 0.5
    start = P + 1
    while start < n + P + 1:
        end = min(start + P, n + P + 1)
        a = y[start - P:end - P]
        b = y[start - P - 1:end - P - 1]
        y[start:end] = decay * ((1 - s) * a + s * b)
        start = end
    return y[1:n + 1]


def partials(f0, n, ratios, amps, decays, rng=None, att=0.002, detune=0.0):
    t = tvec(n)
    out = np.zeros(n)
    for r, a, d in zip(ratios, amps, decays):
        ph = rng.uniform(0, 6.28) if rng is not None else 0.0
        fr = f0 * r * (1.0 + (rng.uniform(-detune, detune) if rng is not None else 0.0))
        if fr >= SR * 0.45:
            continue
        out += a * np.sin(2 * np.pi * fr * t + ph) * np.exp(-t / d)
    a = ns(att)
    if a > 1:
        out[:a] *= np.linspace(0, 1, a)
    return out


BELL_R = [0.5, 1.0, 1.183, 1.506, 2.0, 2.514, 2.662, 3.011, 4.166, 5.433, 6.796]
BELL_A = [0.6, 0.9, 0.55, 0.4, 0.7, 0.3, 0.25, 0.2, 0.15, 0.1, 0.07]
BELL_D = [9.0, 6.0, 4.5, 3.5, 3.0, 2.0, 1.6, 1.3, 0.9, 0.6, 0.4]


def bell(f0, dur, rng, decay_scale=1.0, bright=1.0):
    n = ns(dur)
    amps = [a * (bright ** i) for i, a in enumerate(BELL_A)]
    y = partials(f0, n, BELL_R, amps, [d * decay_scale for d in BELL_D], rng, detune=0.002)
    # hum beating: second slightly detuned hum
    y += 0.25 * partials(f0 * 1.003, n, [0.5, 1.0], [0.5, 0.4], [8 * decay_scale, 5 * decay_scale], rng)
    strike = fft_filter(white(ns(0.03), rng), band(800, 6000)) * env_exp(ns(0.03), 0.006)
    y[:len(strike)] += strike * 0.4
    return y


# vowel formants (F, bandwidth-ish sigma in octaves, gain)
VOWELS = {
    "a": ([800, 1150, 2900, 3900], [0.18, 0.16, 0.12, 0.12], [1.0, 0.5, 0.25, 0.12]),
    "o": ([450, 800, 2830, 3800], [0.18, 0.16, 0.12, 0.12], [1.0, 0.35, 0.1, 0.05]),
    "u": ([325, 700, 2530, 3500], [0.2, 0.18, 0.12, 0.12], [1.0, 0.18, 0.05, 0.03]),
    "e": ([400, 1600, 2700, 3300], [0.18, 0.14, 0.12, 0.12], [1.0, 0.4, 0.25, 0.1]),
    "i": ([270, 2140, 2950, 3900], [0.2, 0.12, 0.1, 0.1], [1.0, 0.3, 0.25, 0.1]),
    "ae": ([660, 1700, 2400, 3500], [0.16, 0.14, 0.12, 0.12], [1.0, 0.5, 0.3, 0.1]),
}


def formant(x, vowel, shift=1.0, circular=False):
    c, w, g = VOWELS[vowel]
    return fft_filter(x, peaks([ci * shift for ci in c], w, g), circular)


def formant_morph(x, v1, v2, morph, shift=1.0, circular=False):
    """Morph between two vowels with a 0..1 control array (crossfade of filtered copies)."""
    a = formant(x, v1, shift, circular)
    b = formant(x, v2, shift, circular)
    m = morph if x.ndim == 1 else morph[:, None]
    return a * (1 - m) + b * m


def glottal(f, n, rng, jitter=0.01, shimmer=0.1, breath=0.15):
    """Voice-like source: band-limited pulse with jitter, shimmer and breath noise."""
    f = _farr(f, n)
    f = f * (1.0 + jitter * smooth_rand(n, 30.0, rng, lo=-1, hi=1))
    src = saw(f) * 0.6 + pulse(f, None, 0.3) * 0.4
    src = fft_filter(src, lp(3000, 1))
    amp = 1.0 + shimmer * smooth_rand(n, 25.0, rng, lo=-1, hi=1)
    nz = fft_filter(white(n, rng), band(300, 6000)) * breath
    return src * amp + nz


# ----------------------------------------------------------------- reverb
def make_ir(t60=2.0, pre=0.015, damp=0.45, rng=None, er=10, er_spread=0.06, width=1.0, lowcut=60.0, bright=1.0):
    """Generated stereo impulse response: band-dependent exponential decay noise + early taps."""
    rng = rng or np.random.default_rng(1)
    dur = t60 * 1.15 + pre + 0.05
    n = ns(dur)
    t = tvec(n)
    out = np.zeros((n, 2))
    bands = [(lp(500, 2), t60 * 1.15), (band(500, 3000), t60), (hp(3000, 2), t60 * damp)]
    base = [rng.standard_normal(n), rng.standard_normal(n)]
    for c in range(2):
        nz = base[c] if c == 0 else base[0] * (1 - width) + base[1] * width
        acc = np.zeros(n)
        for g, tt in bands:
            acc += fft_filter(nz, g) * 10.0 ** (-3.0 * t / tt)
        acc *= 1.0 - np.exp(-t / 0.012)
        out[:, c] = acc
    out = fft_filter(out, mul(hp(lowcut, 1), lp(9000 * bright, 1)))
    # early reflections
    for c in range(2):
        for k in range(er):
            d = 0.004 + rng.uniform(0, er_spread)
            g = (0.6 * (1 - d / (er_spread + 0.005))) * rng.choice([-1, 1])
            i = ns(d)
            if i < n:
                out[i, c] += g * 3.0
    p = ns(pre)
    out = np.concatenate([np.zeros((p, 2)), out])[:n]
    out /= np.sqrt(np.sum(out ** 2) / 2 + 1e-12)
    return out


def convolve(x, ir, circular=False):
    """Mono or stereo x with stereo IR -> stereo. Circular keeps len(x) and wraps the tail."""
    x = np.asarray(x, float)
    xs = stereo(x)
    n = xs.shape[0]
    m = ir.shape[0]
    if circular:
        N = n
        if m > n:
            ir = ir[:n]
    else:
        N = nextpow2(n + m)
    out = np.zeros((n if circular else n + m - 1, 2))
    for c in range(2):
        X = np.fft.rfft(xs[:, c], N)
        H = np.fft.rfft(ir[:, c], N)
        y = np.fft.irfft(X * H, N)
        out[:, c] = y[:out.shape[0]]
    return out


def reverb(x, ir, wet=0.3, dry=1.0, circular=False, tail=True):
    xs = stereo(x)
    w = convolve(xs, ir, circular)
    if circular or not tail:
        return xs * dry + w[:xs.shape[0]] * wet
    out = w * wet
    out[:xs.shape[0]] += xs * dry
    return out


# ----------------------------------------------------------------- granular
def granular(src, n_out, rng, density=30.0, grain=(0.03, 0.12), pitch=(0.8, 1.25), spread=0.8,
             circular=True, amp_ctl=None):
    src = mono(src)
    out = np.zeros((n_out, 2))
    count = int(density * n_out / SR)
    for _ in range(count):
        L = ns(rng.uniform(*grain))
        r = rng.uniform(*pitch)
        need = int(L * r) + 2
        if need >= len(src):
            continue
        s0 = rng.integers(0, len(src) - need)
        seg = np.interp(np.arange(L) * r, np.arange(need), src[s0:s0 + need])
        seg *= np.hanning(L)
        pos = rng.integers(0, n_out)
        g = 1.0 if amp_ctl is None else amp_ctl[pos]
        place(out, pan(seg, rng.uniform(-spread, spread)), pos, circular, g)
    return out


# ----------------------------------------------------------------- mastering
def dc_block(x, circular=False):
    if circular:
        return x - x.mean(0)
    return fft_filter(x, hp(18.0, 2))


def soft_limit(x, ceiling=0.84, knee=0.6):
    k = ceiling * knee
    a = np.abs(x)
    over = a > k
    y = np.array(x, float)
    y[over] = np.sign(x[over]) * (k + (ceiling - k) * np.tanh((a[over] - k) / (ceiling - k)))
    return y


def master(x, peak_db=-1.5, rms_db=None, circular=False, limit=True):
    x = dc_block(np.asarray(x, float), circular)
    ceil = db(peak_db)
    if rms_db is not None:
        r = np.sqrt(np.mean(x ** 2)) + 1e-12
        x = x * (db(rms_db) / r)
        if limit and np.abs(x).max() > ceil * 0.6:
            x = soft_limit(x, ceil * 0.98)
    pk = np.abs(x).max() + 1e-12
    if pk > ceil or rms_db is None:
        x = x * (ceil / pk)
    return x
