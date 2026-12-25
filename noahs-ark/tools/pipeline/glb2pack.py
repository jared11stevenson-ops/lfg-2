# Any rigged GLB made here -> the compact pack the game streams: one atlas, three levels of detail, clips resampled, rest rotations folded away.
#   python glb2pack.py in.glb id out.bin '{"tris":[near,mid,far],"hair":[..],"w":1536,"bulk":1,"h":1,"walk":m,"run":m}'
import sys, os, json, struct, io; sys.path.insert(0, os.path.dirname(__file__)); import numpy as np, bpy, bmesh; from PIL import Image; from scipy.spatial import cKDTree; import beast_out as bo
from beast_gait import qm, qc, qr
src, id_, out = sys.argv[1:4]; A = json.loads(sys.argv[4]) if len(sys.argv) > 4 else {}
b = open(src, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; J = json.loads(b[20:20 + n]); bin_ = b[28 + n:]
def acc(i):
    a = J['accessors'][i]; v = J['bufferViews'][a['bufferView']]; t = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]; k = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4, MAT4=16)[a['type']]; o = v.get('byteOffset', 0) + a.get('byteOffset', 0); st = v.get('byteStride', 0); s = np.dtype(t).itemsize * k
    r = np.frombuffer(bin_, t, a['count'] * k, o).reshape(-1, k) if not st or st == s else np.stack([np.frombuffer(bin_, t, k, o + j * st) for j in range(a['count'])]); r = r.copy(); return r / np.float32(np.iinfo(t).max) if a.get('normalized') else r
nd = J['nodes']; par = {c: i for i, x in enumerate(nd) for c in x.get('children', [])}; sk = J['skins'][0]; jt = sk['joints']; ib = acc(sk['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1); order = []
def visit(i): order.append(i); [visit(c) for c in nd[i].get('children', []) if c in jt]
[visit(i) for i in jt if par.get(i) not in jt]; new = {jt.index(o): k for k, o in enumerate(order)}; names = [nd[o]['name'] for o in order]; P = [order.index(par[o]) if par.get(o) in order else -1 for o in order]; IB = np.array([ib[jt.index(o)] for o in order]); BW = np.linalg.inv(IB); head = BW[:, :3, 3]
if names[0] != 'root': raise SystemExit('needs a root bone')
sx = np.array([A.get('bulk', 1), 1, A.get('bulk', 1)]); G = np.array([1, A.get('h', 1), 1]) * sx
def quat(M): # matrix to quaternion, branch free
    m = M[:3, :3] / np.linalg.norm(M[:3, :3], axis=0); K = np.array([[m[0, 0] - m[1, 1] - m[2, 2], 0, 0, 0], [m[1, 0] + m[0, 1], m[1, 1] - m[0, 0] - m[2, 2], 0, 0], [m[2, 0] + m[0, 2], m[2, 1] + m[1, 2], m[2, 2] - m[0, 0] - m[1, 1], 0], [m[2, 1] - m[1, 2], m[0, 2] - m[2, 0], m[1, 0] - m[0, 1], m[0, 0] + m[1, 1] + m[2, 2]]]) / 3; w, v = np.linalg.eigh(K, UPLO='L'); return v[:, -1]
def trs(t, r, s): x, y, z, w = r; M = np.eye(4); M[:3, :3] = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]) * np.array(s); M[:3, 3] = t; return M
def sample(t, k, v, q=False):
    if len(k) == 1: return v[0]
    i = int(np.clip(np.searchsorted(k, t, 'right') - 1, 0, len(k) - 2)); f = np.clip((t - k[i]) / (k[i + 1] - k[i]), 0, 1); a, c = v[i], v[i + 1]; c = -c if q and a @ c < 0 else c; r = a * (1 - f) + c * f; return r / np.linalg.norm(r) if q else r
FR = {'idle': 48, 'walk': 24, 'run': 18, 'work': 24, 'graze': 40, 'roar': 40}; K = {}
for an in J['animations']:
    ch = {}
    for c in an['channels']: s = an['samplers'][c['sampler']]; ch[c['target']['node'], c['target']['path']] = acc(s['input'])[:, 0], acc(s['output'])
    d = max(k[-1] for k, _ in ch.values()); t0 = min(k[0] for k, _ in ch.values()); N = FR.get(an['name'], 24); Q = np.zeros((N, len(order), 4), np.float32); T = np.zeros((N, 3), np.float32)
    for f in range(N):
        t = t0 + (d - t0) * f / N; W = {}
        for k, o in enumerate(order):
            x = nd[o]; g = lambda p, df: sample(t, *ch[o, p], q=p == 'rotation') if (o, p) in ch else np.array(x.get(p, df), float); M = trs(g('translation', [0, 0, 0]), g('rotation', [0, 0, 0, 1]), g('scale', [1, 1, 1])); W[k] = W[P[k]] @ M if P[k] >= 0 else M
        wq = [quat(W[k] @ IB[k]) for k in range(len(order))]
        for k in range(len(order)):
            q = qm(qc(wq[P[k]]), wq[k]) if P[k] >= 0 else wq[k]; Q[f, k] = q if (q @ Q[f - 1, k] if f else q[3]) >= 0 else -q
        h = names.index('hips') if 'hips' in names else 1; T[f] = (W[h][:3, 3] - head[h] - (qr(wq[0], head[h] - head[0]) - (head[h] - head[0]))) * G
    K[an['name']] = (Q, T, d - t0)
head = head * G
# ---- gather primitives; pictures go side by side, plain colours ride on the vertices
def image(i): v = J['bufferViews'][J['images'][J['textures'][i]['source']]['bufferView']]; return Image.open(io.BytesIO(bin_[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]))
body, hair, ims = [], None, []
for x in nd:
    if 'mesh' not in x: continue
    for p in J['meshes'][x['mesh']]['primitives']:
        a = p['attributes']; m = J['materials'][p['material']]; pb = m['pbrMetallicRoughness']; w = acc(a['WEIGHTS_0']); j = acc(a['JOINTS_0']); d = dict(name=m['name'], p=acc(a['POSITION']) * G, n=acc(a['NORMAL']), j=np.vectorize(new.get)(j.astype(int)).astype(np.uint8), w=(w / w.sum(1, keepdims=True)).astype(np.float32), f=acc(p['indices']).reshape(-1, 3).astype(np.uint32)); d['p'] = d['p'].astype(np.float32); c = acc(a['COLOR_0'])[:, :3] if 'COLOR_0' in a else None; d['c'] = np.clip(c, 0, 1) ** (1 / 2.2) if c is not None else np.ones((len(d['p']), 3)); d['c'] = d['c'].astype(np.float32); d['u'] = acc(a['TEXCOORD_0']) if 'TEXCOORD_0' in a else None
        if m.get('alphaMode') == 'MASK': hair = d; him = image(pb['baseColorTexture']['index'])
        elif 'baseColorTexture' in pb: d['im'] = len(ims); ims.append((image(pb['baseColorTexture']['index']), image(m['normalTexture']['index']))); body.append(d)
        else: d['im'] = -1; body.append(d)
S = A.get('w', 768 * len(ims)); hgt = S // len(ims); BAR = .984; col = Image.new('RGB', (S, hgt), 'white'); nm = Image.new('RGB', (S, hgt), (128, 128, 255)); bh = int(round(hgt * BAR))
for i, (c, m) in enumerate(ims): col.paste(c.convert('RGB').resize((hgt, bh), Image.LANCZOS), (i * hgt, hgt - bh)); nm.paste(m.convert('RGB').resize((hgt, bh), Image.LANCZOS), (i * hgt, hgt - bh))
for d in body: d['u'] = (np.stack([(np.clip(d['u'][:, 0], .001, .999) + d['im']) / len(ims), (1 - BAR) + np.clip(d['u'][:, 1], 0, 1) * BAR], 1) if d['im'] >= 0 else np.tile([.5, .003], (len(d['p']), 1))).astype(np.float32)
# ---- levels of detail: each part collapses on its own so a sleeve never eats a hand
def reduce(d, want):
    key = np.round(d['p'] * 2e4).astype(np.int64); _, fi, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); f = inv[d['f']]; ok = (f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2]); f = f[ok]; fl = d['f'][ok]; me = bpy.data.meshes.new('m'); me.from_pydata(d['p'][fi].tolist(), [], f.tolist()); uv = me.uv_layers.new(name='u'); li = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', li); lu = d['u'][fl.ravel()] if len(me.polygons) == len(f) else d['u'][fi][li]; uv.data.foreach_set('uv', lu.astype(np.float32).ravel()); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); o = bpy.data.objects.new('o', me); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.objects.active = o; o.select_set(True)
    if want < len(f): m = o.modifiers.new('d', 'DECIMATE'); m.ratio = want / len(f); bpy.ops.object.modifier_apply(modifier='d')
    m = o.modifiers.new('t', 'TRIANGULATE'); bpy.ops.object.modifier_apply(modifier='t'); me = o.data; v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); v = v.reshape(-1, 3); f = np.empty(len(me.loops), np.int32); me.loops.foreach_get('vertex_index', f); u = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get('uv', u); u = u.reshape(-1, 2); nr = np.empty(len(v) * 3, np.float32); me.vertices.foreach_get('normal', nr); nr = nr.reshape(-1, 3); bpy.data.objects.remove(o)
    k = np.concatenate([f[:, None], np.round(u * 8192)], 1); _, a, inv = np.unique(k, axis=0, return_index=True, return_inverse=True); vi = f[a]; _, q = cKDTree(d['p']).query(v[vi]); return dict(p=v[vi], n=nr[vi], u=u[a], j=d['j'][q], w=d['w'][q], c=d['c'][q], f=inv.reshape(-1, 3).astype(np.uint32), g=np.zeros(len(vi), np.uint8))
def fuse(L): o = 0; F = []; [(F.append(l['f'] + sum(len(x['p']) for x in L[:i]))) for i, l in enumerate(L)]; return {**{k: np.concatenate([l[k] for l in L]) for k in 'pnujwcg'}, 'f': np.concatenate(F).astype(np.uint32)}
tot = sum(len(d['f']) for d in body); T3 = A.get('tris', [9000, 2600, 800]); lods = []
for t in T3: lods.append(fuse([reduce(d, max(24 if d['im'] < 0 else 60, len(d['f']) * min(1, t / tot * (1 if d['im'] >= 0 or t > 6000 else .35)))) for d in body]))
# ---- hair cards rebuilt from their rows: fewer and wider with distance
hairs = []
if hair:
    N = len(hair['p']); from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components; f = hair['f']; key = np.concatenate([np.round(hair['p'] * 2e4), np.round(hair['u'] * 4096)], 1); _, fi, inv = np.unique(key, axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); fw = inv[f]; e = np.concatenate([fw[:, :2], fw[:, 1:]]); _, lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(fi),) * 2), directed=False); C = []
    for k in range(lab.max() + 1):
        ix = fi[np.nonzero(lab == k)[0]]; v = np.round(hair['u'][ix, 1], 4); rows = [ix[v == q] for q in np.unique(v)]; rows = [r[np.argsort(hair['u'][r, 0])][[0, -1]] for r in rows if len(r) >= 2]
        if len(rows) >= 2: C.append(rows)
    rg = np.random.default_rng(3).permutation(len(C)); print('cards', len(C)); HL = A.get('hair', [6000, 1500, 260])
    for t, rmax, wd in zip(HL, (A.get('rows', 6), 4, 3), (1, 1.5, 2.6)):
        cnt = sum(2 * (min(rmax, len(c)) - 1) for c in C); keep = rg[:max(1, int(len(C) * min(1, t / cnt)))]; wd = 1 if t >= cnt else max(1, min(wd, (cnt / t) ** .62)); ix, fc, w = [], [], []
        for k in keep:
            rs = C[k]; rs = [rs[i] for i in np.unique(np.linspace(0, len(rs) - 1, min(rmax, len(rs))).round().astype(int))]; b0 = len(ix); [ix.extend(r) for r in rs]; fc += [q for i in range(len(rs) - 1) for q in ((b0 + 2 * i, b0 + 2 * i + 1, b0 + 2 * i + 3), (b0 + 2 * i, b0 + 2 * i + 3, b0 + 2 * i + 2))]
        ix = np.array(ix); h = {q: hair[q][ix].copy() for q in 'pnujwc'}; mid = (h['p'][0::2] + h['p'][1::2]) / 2; h['p'] = (np.repeat(mid, 2, 0) + (h['p'] - np.repeat(mid, 2, 0)) * wd).astype(np.float32); h['f'] = np.array(fc, np.uint32); h['g'] = np.full(len(ix), A.get('hairflag', 0), np.uint8); hairs.append(h)
meta = dict(id=id_, h=float(max(l['p'][:, 1].max() for l in lods[:1] + hairs[:1])), leg=float(head[names.index('thighL')][1]) if 'thighL' in names else .8, **{k: A[k] for k in ('walk', 'run', 'ftint') if k in A}); hs = him.convert('RGBA').resize((512, 512) if him.width == him.height else (512, 256), Image.LANCZOS) if hair else None
bo.pack(out, lods, hairs or None, dict(names=names, par=P, head=head), K, col, nm, meta, None, hs); print('pack', id_, [len(l['f']) for l in lods], [len(h['f']) for h in hairs], os.path.getsize(out) // 1024, 'KB', {k: round(v[2], 2) for k, v in K.items()}, meta)
