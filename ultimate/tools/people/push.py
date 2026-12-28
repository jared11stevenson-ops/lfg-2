import numpy as np
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
n=0
def tree(V,F): return BVHTree.FromPolygons(np.asarray(V).tolist(),[list(map(int,q)) for q in F])
def out(Y,F,XV,XF,gap,it=4,t=None):
    """move cloth vertices that sit inside (or too close to) the skin back outside, spreading the move to neighbours"""
    global n
    t=t or tree(XV,XF); Y=Y.copy(); E=np.array(sorted({(min(a,b),max(a,b)) for q in F for a,b in zip(q,list(q[1:])+[q[0]]) if a!=b})); d=np.bincount(E.ravel(),minlength=len(Y))[:,None]
    for k in range(it):
        D=np.zeros_like(Y); c=0
        for i,v in enumerate(Y):
            p,nn,fi,dist=t.find_nearest(Vector(v),.07)
            if p is None: continue
            s=(v-np.array(p))@np.array(nn)
            if s<gap: D[i]=np.array(nn)*(gap-s); c+=1
        if k==0: n=c
        if c==0: break
        S=D
        if k<it-1:
            for _ in range(3): m=np.zeros_like(S); np.add.at(m,E[:,0],S[E[:,1]]); np.add.at(m,E[:,1],S[E[:,0]]); m/=d; S=np.where((np.linalg.norm(m,axis=1)>np.linalg.norm(S,axis=1))[:,None],m*.9,S)
        Y+=S
    return Y
