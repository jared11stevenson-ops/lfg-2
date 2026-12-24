"""Tiny SDF sculpting kit. Blender space: Z up, characters face -Y, +X is the character's left.
Every primitive carries a material weight vector (carapace, flesh, horn, glow) that is blended
together with the geometry, so colours follow the sculpt."""
import os
import numpy as np
from skimage.measure import marching_cubes

A, B, C, D = np.eye(4)            # carapace / flesh / horn / glow
V = lambda *a: np.array(a, float)
FAR = 0.09

def rot(rx=0, ry=0, rz=0):
    rx, ry, rz = np.radians([rx, ry, rz])
    X = np.array([[1,0,0],[0,np.cos(rx),-np.sin(rx)],[0,np.sin(rx),np.cos(rx)]])
    Y = np.array([[np.cos(ry),0,np.sin(ry)],[0,1,0],[-np.sin(ry),0,np.cos(ry)]])
    Z = np.array([[np.cos(rz),-np.sin(rz),0],[np.sin(rz),np.cos(rz),0],[0,0,1]])
    return Z @ Y @ X

def spline(pts, n=20):
    pts = np.array(pts, float)
    if len(pts) == 2: return pts[0] + (pts[1]-pts[0])*np.linspace(0,1,n)[:,None]
    P = np.vstack([2*pts[0]-pts[1], pts, 2*pts[-1]-pts[-2]])
    out = []
    for t in np.linspace(0, len(pts)-1-1e-6, n):
        i = int(t); f = t-i; p0,p1,p2,p3 = P[i:i+4]
        out.append(.5*((2*p1)+(-p0+p2)*f+(2*p0-5*p1+4*p2-p3)*f*f+(-p0+3*p1-3*p2+p3)*f**3))
    return np.array(out)

class Sculpt:
    def __init__(s): s.ops = []; s.lo = np.full(3, 1e9); s.hi = np.full(3, -1e9)
    def _bb(s, lo, hi): s.lo = np.minimum(s.lo, lo); s.hi = np.maximum(s.hi, hi)
    def _add(s, fn, lo, hi, m, k, op, mirror):
        lo, hi = np.array(lo,float), np.array(hi,float)
        if op == 'u':
            s._bb(lo, hi)
            if mirror: s._bb(lo*V(-1,1,1), lo*V(-1,1,1)); s._bb(hi*V(-1,1,1), hi*V(-1,1,1))
        s.ops.append((fn, lo, hi, np.array(m,float), k, op, mirror)); return s

    def ell(s, c, r, m=A, k=.02, R=None, op='u', mirror=False, fx=None):
        c, r = np.array(c,float), np.array(r,float); R = np.eye(3) if R is None else R
        def f(p):
            q = (p-c) @ R; k0 = np.linalg.norm(q/r,axis=1); k1 = np.linalg.norm(q/r**2,axis=1)+1e-9
            d = k0*(k0-1)/k1
            return d - fx(q/r) if fx else d
        e = np.abs(R) @ r
        return s._add(f, c-e, c+e, m, k, op, mirror)

    def shell(s, c, r, th=.02, cuts=(), m=A, k=.012, R=None, mirror=False, fx=None, op='u'):
        """hollow ellipsoid plate trimmed by half-spaces (point, outward normal) in world space"""
        c, r = np.array(c,float), np.array(r,float); R = np.eye(3) if R is None else R
        cuts = [(np.array(p,float), np.array(n,float)/np.linalg.norm(n)) for p,n in cuts]
        def f(p):
            q = (p-c) @ R; k0 = np.linalg.norm(q/r,axis=1); k1 = np.linalg.norm(q/r**2,axis=1)+1e-9
            d = k0*(k0-1)/k1
            if fx is not None: d = d - fx(q/r)
            d = np.abs(d)-th
            for a,n in cuts:
                e = (p-a)@n; h = np.clip(.5+.5*(d-e)/.012,0,1); d = e+(d-e)*h+.012*h*(1-h)
            return d
        e = np.abs(R) @ r + th
        return s._add(f, c-e, c+e, m, k, op, mirror)

    def tube(s, pts, rad, m=A, k=.015, flat=None, op='u', mirror=False, n=18, rf=None):
        """spline tube. rad: list of radii along it; flat=(axis, factor) squashes the section;
        rf(t) multiplies the radius along the length (rings, serration)."""
        c = spline(pts, n); rr = np.interp(np.linspace(0,1,n), np.linspace(0,1,len(rad)), rad)
        ax, fa = (None, 1) if flat is None else (np.array(flat[0],float)/np.linalg.norm(flat[0]), flat[1])
        sq = (lambda p: p) if ax is None else (lambda p: p + (fa-1)*(p@ax)[:,None]*ax)
        cc = sq(c); rm = rr.max()*1.1
        def f(p):
            q = sq(p); best = np.full(len(p), 1e9)
            for i in range(n-1):
                a, ba = cc[i], cc[i+1]-cc[i]; L = ba@ba+1e-12
                t = np.clip((q-a)@ba/L, 0, 1)
                r = rr[i]+(rr[i+1]-rr[i])*t
                if rf is not None: r = r*rf((i+t)/(n-1))
                v = q-a-t[:,None]*ba
                best = np.minimum(best, np.sqrt((v*v).sum(1))-r)
            return best if ax is None else best/max(1, fa)
        return s._add(f, c.min(0)-rm, c.max(0)+rm, m, k, op, mirror)

    def box(s, c, h, m=A, k=.012, R=None, rd=.01, op='u', mirror=False):
        c, h = np.array(c,float), np.array(h,float); R = np.eye(3) if R is None else R
        def f(p):
            q = np.abs((p-c)@R)-h+rd
            return np.linalg.norm(np.maximum(q,0),axis=1)+np.minimum(q.max(1),0)-rd
        e = np.abs(R)@h
        return s._add(f, c-e, c+e, m, k, op, mirror)

    def torus(s, c, R1, r, axis=(0,0,1), m=A, k=.01, op='u', mirror=False):
        c = np.array(c,float); ax = np.array(axis,float)/np.linalg.norm(axis)
        def f(p):
            v = p-c; h = v@ax; q = np.linalg.norm(v-h[:,None]*ax,axis=1)-R1
            return np.sqrt(q*q+h*h)-r
        return s._add(f, c-R1-r, c+R1+r, m, k, op, mirror)

    def custom(s, fn, lo, hi, m=A, k=.01, op='u', mirror=False): return s._add(fn, lo, hi, m, k, op, mirror)
    def paint(s, mask, m): s.ops.append((mask,None,None,np.array(m,float),0,'p',False)); return s
    def disp(s, fn): s.ops.append((fn,None,None,None,0,'d',False)); return s

    def eval(s, p):
        d = np.full(len(p), 1.0); M = np.zeros((len(p),4)); M[:,0] = 1
        for fn, lo, hi, m, k, op, mirror in s.ops:
            if op == 'p': w = np.clip(fn(p),0,1)[:,None]; M = M*(1-w)+m*w; continue
            if op == 'd': d = d - fn(p, M); continue
            q = p
            if mirror: q = p.copy(); q[:,0] = np.abs(q[:,0])*(1 if (lo[0]+hi[0])>=0 else -1)
            o = np.maximum(np.maximum(lo-q, q-hi), 0); bd = np.sqrt((o*o).sum(1))
            near = bd < FAR; di = bd+.02
            if near.any(): di[near] = fn(q[near])
            if op == 'u':
                h = np.clip(.5+.5*(d-di)/k, 0, 1); d = d+(di-d)*h-k*h*(1-h)
                h = np.clip((h-.5)*2.4+.5,0,1)[:,None]; M = M*(1-h)+m*h
            elif op == 's':
                e = -di; h = np.clip(.5-.5*(d-e)/k, 0, 1); d = d+(e-d)*h+k*h*(1-h)
                if m.sum() > 0: h = h[:,None]; M = M*(1-h)+m*h
            elif op == 'i':
                h = np.clip(.5-.5*(d-di)/k, 0, 1); d = d+(di-d)*h+k*h*(1-h)
        return d, M

    def mesh(s, vox=.005):
        if os.environ.get('DRAFT'): vox *= 1.9
        lo = s.lo-3*vox-.01; hi = s.hi+3*vox+.01; bs = 6
        nb = np.ceil((hi-lo)/(vox*bs)).astype(int); N = nb*bs+1
        g = [lo[i]+(np.arange(nb[i])+.5)*vox*bs for i in range(3)]
        G = np.stack(np.meshgrid(*g, indexing='ij'),-1).reshape(-1,3)
        d = np.concatenate([s.eval(c)[0] for c in np.array_split(G, max(1,len(G)//200000))]).reshape(nb)
        act = np.abs(d) < vox*bs*1.75
        near = np.zeros(N, bool); I = np.argwhere(act)
        for off in np.ndindex(bs+1,bs+1,bs+1):
            j = I*bs+np.array(off); near[j[:,0],j[:,1],j[:,2]] = True
        sgn = np.repeat(np.repeat(np.repeat(np.where(d<0,-1.,1.),bs,0),bs,1),bs,2)
        F = np.pad(sgn, ((0,1),)*3, mode='edge')*vox*bs
        J = np.argwhere(near); P = lo+J*vox
        F[near] = np.concatenate([s.eval(c)[0] for c in np.array_split(P, max(1,len(P)//200000))])
        v, f, _, _ = marching_cubes(F, 0, spacing=(vox,)*3); v = v+lo
        M = np.concatenate([s.eval(c)[1] for c in np.array_split(v, max(1,len(v)//200000))])
        # drop floating crumbs
        from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
        e = np.vstack([f[:,:2], f[:,1:]]); n = len(v)
        _, lab = connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(n,n)), directed=False)
        cnt = np.bincount(lab); keep = cnt[lab] > 60
        idx = np.cumsum(keep)-1; f = idx[f[keep[f].all(1)]]
        return v[keep], f, M[keep]

# ---- shared radius / relief functions
def rings(n, amp=.12, sharp=3):   # overlapping plates along a tube
    return lambda t: 1+amp*(1-((t*n)%1))**sharp
def serr(n, amp=.25): return lambda t: 1+amp*np.abs(((t*n)%1)-.5)*2
