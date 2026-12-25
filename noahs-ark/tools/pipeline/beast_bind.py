# Skin weights by distance through the body: fill the animal with voxels, walk outwards from each bone, scale by how thick the body is there.
import numpy as np
from scipy import ndimage as nd, sparse; from scipy.sparse.csgraph import dijkstra; from scipy.spatial import cKDTree
def bind(V, F, bones, res=72, power=4., smooth=3): # bones: [(a, b)]; returns voxel centres and weights
    lo, hi = V.min(0), V.max(0); s = np.sort(hi - lo)[-1] / res; s = max(s, np.prod(np.maximum(hi - lo, 1e-6)) ** (1 / 3) / 62); o = lo - 2 * s; n = np.ceil((hi - lo) / s).astype(int) + 5; T = V[F]; a = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1) / 2; k = np.maximum(1, np.ceil(a / (s * s) * 6)).astype(int); i = np.repeat(np.arange(len(F)), k); r = np.random.default_rng(1).random((len(i), 2)); f = r.sum(1) > 1; r[f] = 1 - r[f]; Q = np.concatenate([V, T[i, 0] + r[:, :1] * (T[i, 1] - T[i, 0]) + r[:, 1:] * (T[i, 2] - T[i, 0])])
    G = np.zeros(n, bool); G[tuple(np.floor((Q - o) / s).astype(int).T)] = True; C = nd.binary_closing(G, iterations=2); lab, _ = nd.label(~(C | G)); solid = lab != lab[0, 0, 0]; hit = lambda A, ax: np.maximum.accumulate(A, ax); votes = sum(hit(G, k).astype(int) + np.flip(hit(np.flip(G, k), k), k) for k in range(3)); solid |= votes >= 5; # a hole in the skin must not empty the body
    idx = -np.ones(n, int); vx = np.argwhere(solid); idx[tuple(vx.T)] = np.arange(len(vx)); X = o + (vx + .5) * s; edt = nd.distance_transform_edt(solid) * s; I, J, W = [], [], []
    for d in [(1, 0, 0), (0, 1, 0), (0, 0, 1), (1, 1, 0), (1, -1, 0), (1, 0, 1), (1, 0, -1), (0, 1, 1), (0, 1, -1), (1, 1, 1), (1, 1, -1), (1, -1, 1), (-1, 1, 1)]:
        q = vx + d; ok = ((q >= 0) & (q < n)).all(1); t = -np.ones(len(vx), int); t[ok] = idx[tuple(q[ok].T)]; m = t >= 0; I.append(np.nonzero(m)[0]); J.append(t[m]); W.append(np.full(m.sum(), np.linalg.norm(d) * s))
    A = sparse.csr_matrix((np.concatenate(W), (np.concatenate(I), np.concatenate(J))), (len(vx), len(vx))); A = A + A.T; kd = cKDTree(X); D = np.zeros((len(vx), len(bones)))
    for b, (p, q) in enumerate(bones): m = max(2, int(np.linalg.norm(q - p) / s * 2)); P = p + (q - p) * np.linspace(.04, .96, m)[:, None]; dd, sr = kd.query(P); sr = np.unique(sr[dd < max(2.5 * s, dd.min() + s)]); rad = max(1.2 * s, float(np.mean(edt[tuple(vx[sr].T)]))); d = dijkstra(A, directed=False, indices=sr, min_only=True); d = np.where(np.isfinite(d), d, np.linalg.norm(X - (p + q) / 2, axis=1) * 3); D[:, b] = np.maximum(d, .35 * s) / rad
    w = np.maximum(D, .25) ** -power; w /= w.sum(1, keepdims=True); M = (A > 0).astype(float); M = sparse.diags(1 / np.maximum(1, np.asarray(M.sum(1)).ravel())) @ M
    for _ in range(smooth): w = .5 * w + .5 * (M @ w)
    return X, w
