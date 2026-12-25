# feet.py packs... : skins each pack's middle mesh and reports how far each foot is from the ground (metres), clip by clip
import sys, json, numpy as np
def load(f):
    b = open(f, 'rb').read(); n = int.from_bytes(b[:4], 'little'); J = json.loads(b[4:4 + n]); o = 4 + n; return J, lambda r, t: np.frombuffer(b, t, r[1] // np.dtype(t).itemsize, o + r[0])
def mats(J, q, t):
    par = J['par']; H = np.array(J['head']); W = []; X = []
    for i, p in enumerate(par):
        x, y, z, w = q[i] / np.linalg.norm(q[i]); R = np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])
        if p < 0: W.append(R); X.append(H[i] + t)
        else: W.append(W[p] @ R); X.append(X[p] + W[p] @ (H[i] - H[p]))
    return np.array(W), np.array(X), H
def skin(J, V, clip, fr, lod=0):
    p = J['lods'][lod]; P = V(p['pos'], 'u2').reshape(-1, 4); v = P[:, :3] / 65535 * J['e'] + J['lo']; j = V(p['jnt'], 'u1').reshape(-1, 4); w = V(p['wgt'], 'u1').reshape(-1, 4) / 255.; c = J['clips'][clip]; n = len(J['bones']); q = V(c['q'], 'i2').reshape(-1, n, 4)[fr] / 32767.; t = V(c['t'], 'f4').reshape(-1, 3)[fr]
    W, X, H = mats(J, q, t); o = 0
    for k in range(4): o = o + w[:, k, None] * (np.einsum('nij,nj->ni', W[j[:, k]], v - H[j[:, k]]) + X[j[:, k]])
    return o, j[np.arange(len(j)), w.argmax(1)], P[:, 3]
def feet(f, clips=('idle', 'walk', 'run')):
    J, V = load(f); B = J['bones']; toes = {b: i for i, b in enumerate(B) if b.lower().startswith(('toe', 'foot', 'can', 'paw', 'hand', 'fore'))}; r = {}
    for c in clips:
        F = J['clips'][c]['f']; z = []
        for fr in range(0, F, max(1, F // 8)): o, d, g = skin(J, V, c, fr); z.append([o[g < 2, 1].min()] + [o[d == i, 1].min() if (d == i).any() else 9 for i in toes.values()])
        z = np.array(z); r[c] = z
    return J, list(toes), r
if __name__ == '__main__':
    for f in sys.argv[1:]:
        J, T, r = feet(f); print(f"{J['meta']['id']:10s} h{J['meta']['h']:.2f}", ' '.join(f"{c}:{(z[:, 0]).min()*100:+.1f}..{z[:, 0].max()*100:+.1f}" for c, z in r.items()), '| idle', ' '.join(f"{t}{v*100:+.1f}" for t, v in zip(T, r['idle'][0, 1:]) if v < 5))
