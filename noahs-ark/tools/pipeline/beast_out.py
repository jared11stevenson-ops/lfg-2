# Writers: a standard GLB (for Godot and any other tool) and the compact pack the game streams.
import numpy as np, json, struct, io
from PIL import Image
def webp(im, q=84, size=None): b = io.BytesIO(); (im.resize((size, size), Image.LANCZOS) if size and size != im.width else im).save(b, 'WEBP', quality=q, method=4); return b.getvalue()
def glb(path, lod, hair, S, K, im_c, im_n, meta):
    J = dict(asset=dict(version='2.0', generator='two-of-every-sort'), scene=0, scenes=[dict(nodes=[0])], nodes=[], meshes=[], accessors=[], bufferViews=[], materials=[], textures=[], images=[], samplers=[dict(magFilter=9729, minFilter=9987)], skins=[], animations=[], extensionsUsed=['EXT_texture_webp'], extensionsRequired=['EXT_texture_webp']); buf = bytearray()
    def view(b, tgt=None):
        while len(buf) % 4: buf.append(0)
        v = dict(buffer=0, byteOffset=len(buf), byteLength=len(b)); buf.extend(b); tgt and v.update(target=tgt); J['bufferViews'].append(v); return len(J['bufferViews']) - 1
    def acc(a, typ, tgt=None, norm=False, mm=False):
        ct = {'float32': 5126, 'uint32': 5125, 'uint8': 5121, 'uint16': 5123}[a.dtype.name]; d = dict(bufferView=view(a.tobytes(), tgt), componentType=ct, count=len(a), type=typ)
        if mm: d.update(min=np.atleast_1d(a.min(0)).tolist(), max=np.atleast_1d(a.max(0)).tolist())
        J['accessors'].append(d); return len(J['accessors']) - 1
    def tex(im): J['images'].append(dict(bufferView=view(webp(im, 90)), mimeType='image/webp')); J['textures'].append(dict(sampler=0, extensions=dict(EXT_texture_webp=dict(source=len(J['images']) - 1)))); return dict(index=len(J['textures']) - 1)
    J['materials'].append(dict(name='body', pbrMetallicRoughness=dict(baseColorTexture=tex(im_c), metallicFactor=0, roughnessFactor=.8), normalTexture=tex(im_n)))
    def prim(l, m, col=None): a = dict(POSITION=acc(l['p'], 'VEC3', 34962, mm=True), NORMAL=acc((l['n'] / np.maximum(1e-9, np.linalg.norm(l['n'], axis=1, keepdims=True))).astype(np.float32), 'VEC3', 34962), TEXCOORD_0=acc(l['u'], 'VEC2', 34962), JOINTS_0=acc(l['j'], 'VEC4', 34962), WEIGHTS_0=acc(l['w'], 'VEC4', 34962)); col is not None and a.update(COLOR_0=acc(np.concatenate([(col ** 2.2).astype(np.float32), np.ones((len(col), 1), np.float32)], 1), 'VEC4', 34962)); return dict(attributes=a, indices=acc(l['f'].ravel(), 'SCALAR', 34963), material=m)
    w2 = (lod['g'][lod['f']] == 2).all(1); J['meshes'].append(dict(name='body', primitives=[prim({**lod, 'f': lod['f'][~w2]}, 0)])); n = len(S['names'])
    if w2.any(): k, inv = np.unique(lod['f'][w2], return_inverse=True); J['meshes'].append(dict(name='wings', primitives=[prim({**{a: lod[a][k] for a in 'pnujwg'}, 'f': inv.reshape(-1, 3).astype(np.uint32)}, 0)]))
    if hair:
        from beast_parts import hair_sheet; J['materials'].append(dict(name='hair', pbrMetallicRoughness=dict(baseColorTexture=tex(hair_sheet()), metallicFactor=0, roughnessFactor=.9), alphaMode='MASK', alphaCutoff=.35, doubleSided=True)); J['meshes'].append(dict(name='hair', primitives=[prim(hair, 1, hair['c'])]))
    J['nodes'] = [dict(name=meta['id'], children=[1 + n + i for i in range(len(J['meshes']))] + [1])]; H = S['head']
    for i in range(n): p = S['par'][i]; ch = [1 + k for k in range(n) if S['par'][k] == i]; J['nodes'].append(dict(name=S['names'][i], translation=(H[i] - (H[p] if p >= 0 else 0)).tolist(), **(dict(children=ch) if ch else {})))
    ib = np.tile(np.eye(4, dtype=np.float32), (n, 1, 1)); ib[:, 3, :3] = -H; J['skins'].append(dict(joints=[1 + i for i in range(n)], skeleton=1, inverseBindMatrices=acc(ib.reshape(n, 16).astype(np.float32), 'MAT4')))
    for i, m in enumerate(J['meshes']): J['nodes'].append(dict(name=m['name'], mesh=i, skin=0))
    for nm, (Q, T, d) in K.items(): # loops close on their first key
        t = acc(np.linspace(0, d, len(Q) + 1, dtype=np.float32), 'SCALAR', mm=True); sm, ch = [], []
        for i in range(n): sm.append(dict(input=t, output=acc(np.concatenate([Q[:, i], Q[:1, i]]).astype(np.float32), 'VEC4'))); ch.append(dict(sampler=len(sm) - 1, target=dict(node=1 + i, path='rotation')))
        sm.append(dict(input=t, output=acc((np.concatenate([T, T[:1]]) + H[0]).astype(np.float32), 'VEC3'))); ch.append(dict(sampler=len(sm) - 1, target=dict(node=1, path='translation'))); J['animations'].append(dict(name=nm, samplers=sm, channels=ch))
    J['asset']['extras'] = meta; J['buffers'] = [dict(byteLength=len(buf))]; j = json.dumps(J, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4); buf += b'\0' * (-len(buf) % 4); open(path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(j) + len(buf)) + struct.pack('<II', len(j), 0x4E4F534A) + j + struct.pack('<II', len(buf), 0x4E4942) + bytes(buf))
def octa(n): n = n / np.maximum(1e-9, np.abs(n).sum(1, keepdims=True)); x, y = n[:, 0], n[:, 1]; s = lambda v: np.where(v >= 0, 1., -1.); lo = n[:, 2] < 0; X = np.where(lo, (1 - np.abs(y)) * s(x), x); Y = np.where(lo, (1 - np.abs(x)) * s(y), y); return np.clip(np.round(np.stack([X, Y], 1) * 127), -127, 127).astype(np.int8)
def thin(h, keep, wd, rows=99): # hair for a distance: fewer, wider locks (cards are runs of paired vertices)
    f = h['f']; st = np.r_[0, np.nonzero(f[2::2, 0] != f[:-2:2, 0] + 2)[0] + 1]; en = np.r_[st[1:], len(f) // 2]; rg = np.random.default_rng(3).permutation(len(st))[:max(1, int(len(st) * keep))]; ix, fc = [], []
    for k in rg:
        n = en[k] - st[k] + 1; b0 = f[2 * st[k], 0]; q = np.unique(np.linspace(0, n - 1, min(rows, n)).round().astype(int)); b = len(ix); [ix.extend((b0 + 2 * i, b0 + 2 * i + 1)) for i in q]; fc += [t for i in range(len(q) - 1) for t in ((b + 2 * i, b + 2 * i + 1, b + 2 * i + 3), (b + 2 * i, b + 2 * i + 3, b + 2 * i + 2))]
    ix = np.array(ix); o = {a: h[a][ix].copy() for a in 'pnucjwg'}; m = np.repeat((o['p'][0::2] + o['p'][1::2]) / 2, 2, 0); o['p'] = (m + (o['p'] - m) * wd).astype(np.float32); o['f'] = np.array(fc, np.uint32); return o
def pack(path, lods, hair, S, K, im_c, im_n, meta, size=1024, sheet=None): # header json + quantised streams: position u16x4 (w = sex flag), normal+colour, uv u16x2, joints u8x4, weights u8x4
    if isinstance(hair, dict): hair = [hair, thin(hair, .45, 1.5, 3), thin(hair, .14, 2.6, 2)]
    hair = hair or []; buf = bytearray(); al = [l['p'] for l in lods] + [h['p'] for h in hair]; lo = np.min([a.min(0) for a in al], 0); hi = np.max([a.max(0) for a in al], 0); e = float((hi - lo).max())
    def put(a):
        while len(buf) % 4: buf.append(0)
        o = len(buf); b = a.tobytes() if hasattr(a, 'tobytes') else a; buf.extend(b); return [o, len(b)]
    def part(l, col=None):
        f = l['f']; g = l['g'][f]; mx = (g.max(1) == 1) & (g.min(1) == 0)
        if mx.any() and col is None: # faces joining an antler to the skull stay with the skull: otherwise hiding the antler would drag them away
            k, inv = np.unique(f[mx], return_inverse=True); f = f.copy(); f[mx] = inv.reshape(-1, 3) + len(l['p']); l = {q: np.concatenate([a, a[k]]) if q in 'pnujwgc' and isinstance(a, np.ndarray) and len(a) == len(l['p']) else a for q, a in l.items()}; l['f'] = f; l['g'] = l['g'].copy(); l['g'][-len(k):] = 0
        n = len(l['p']); q = np.zeros((n, 4), np.uint16); q[:, :3] = np.round((l['p'] - lo) / e * 65535); q[:, 3] = l['g']; w = np.round(l['w'] * 255).astype(np.int32); w[:, 0] += 255 - w.sum(1); d = dict(n=n, i=l['f'].size, pos=put(q), nrm=put(np.concatenate([octa(l['n']), np.zeros((n, 2), np.int8)], 1)), uv=put(np.round(np.clip(l['u'], 0, 1) * 65535).astype(np.uint16)), jnt=put(l['j']), wgt=put(np.clip(w, 0, 255).astype(np.uint8)), idx=put(l['f'].ravel().astype(np.uint16) if n < 65536 else l['f'].ravel()))
        if col is not None: d['col'] = put(np.concatenate([np.round(np.clip(col, 0, 1) * 255), np.full((n, 1), 255)], 1).astype(np.uint8))
        return d
    J = dict(meta=meta, lo=lo.tolist(), e=e, lods=[part(l, l.get('c')) for l in lods], hair=[part(h, h['c']) for h in hair], bones=S['names'], par=S['par'], head=np.round(S['head'], 5).tolist(), clips={})
    for n, (Q, T, d) in K.items(): J['clips'][n] = dict(f=len(Q), d=d, q=put(np.round(np.clip(Q, -1, 1) * 32767).astype(np.int16)), t=put(T.astype(np.float32)))
    J['col'] = put(webp(im_c, 80, size)); J['nm'] = put(webp(im_n if size else im_n.resize((im_n.width * 2 // 3, im_n.height * 2 // 3), Image.LANCZOS), 74, size and size // 2)); J.update(sheet=put(webp(sheet, 80))) if sheet else None; j = json.dumps(J, separators=(',', ':'), default=float).encode(); j += b' ' * (-(len(j) + 4) % 4); open(path, 'wb').write(struct.pack('<I', len(j)) + j + bytes(buf))
