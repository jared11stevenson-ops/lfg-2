# Painting helpers shared by all beasts. Work happens on baked maps, so every texel knows where it sits on the animal.
import numpy as np
hexc = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255
def sm(a, b, t): t = np.clip((t - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def srgb(c): c = np.clip(c, 0, 1); return np.where(c < .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
_T = np.random.default_rng(7).random((64, 64, 64)).astype(np.float32)
def noise(p): # smooth value noise in space, about 0..1
    i = np.floor(p).astype(np.int32); f = (p - i).astype(np.float32); f = f * f * (3 - 2 * f); r = 0
    for x in (0, 1):
        for y in (0, 1):
            for z in (0, 1): r = r + _T[(i[..., 0] + x) & 63, (i[..., 1] + y) & 63, (i[..., 2] + z) & 63] * (f[..., 0] if x else 1 - f[..., 0]) * (f[..., 1] if y else 1 - f[..., 1]) * (f[..., 2] if z else 1 - f[..., 2])
    return r
def fbm(p, o=3): return sum(noise(p * 2 ** k + k * 7.3) * .5 ** k for k in range(o)) / (2 - 2. ** (1 - o))
def cells(p): # nearest and second nearest feature distances
    i = np.floor(p).astype(np.int32); a = np.full(p.shape[:-1], 9., np.float32); b = a.copy(); rnd = np.random.default_rng(5).random((32, 32, 32, 3)).astype(np.float32)
    for x in (-1, 0, 1):
        for y in (-1, 0, 1):
            for z in (-1, 0, 1): j = i + [x, y, z]; q = j + rnd[j[..., 0] & 31, j[..., 1] & 31, j[..., 2] & 31]; d = np.linalg.norm(q - p, axis=-1).astype(np.float32); b = np.where(d < a, a, np.minimum(b, d)); a = np.minimum(a, d)
    return a, b
lum = lambda C: C @ np.array([.3, .59, .11])
def mix(a, b, t): t = t[..., None] if np.ndim(t) == a.ndim - 1 else t; return a * (1 - t) + b * t
def ramp(t, stops): xs = [s[0] for s in stops]; cs = np.array([hexc(s[1]) for s in stops]); return np.stack([np.interp(t, xs, cs[:, i]) for i in range(3)], -1)
def ball(P, c, r): return np.linalg.norm((np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1) - np.asarray(c)) / r, axis=-1)
def eye(C, P, N, at, r, iris='#3a2412', slit=False): # dark wet eye with a soft lid line
    d = ball(P, at, r); C = mix(C, C * .35, sm(1.7, 1.0, d)); C = mix(C, hexc(iris), sm(1.06, .94, d)); C = mix(C, hexc('#070505'), sm(.62, .52, d) if not slit else sm(1, .8, np.hypot(d, 0) + 2.2 * np.abs(P[..., 1] - at[1]) / r)); return mix(C, hexc('#070505'), sm(.98, 1.05, d) * sm(1.22, 1.1, d))
def fur(P, N, H, k=1., lie=(.35, .30, .45)): # strands lying back along the body
    f = 150 / H * k; q = P * f; q = q * np.array([1, .22, .55]); a = noise(q + 3 * fbm(P * 9 / H, 2)[..., None]); b = noise(q * 2.1 + 11); return a * .6 + b * .4 - .5
