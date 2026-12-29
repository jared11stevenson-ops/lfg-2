# a coconut palm grown from simple rules: curved ringed trunk, feathered drooping fronds
import random; rnd=random.Random(int(yaw)+3)
def mat(n,c,r=.6,tr=0):
    k=bpy.data.materials.new(n); k.use_nodes=True; b=k.node_tree.nodes['Principled BSDF']; b.inputs[0].default_value=(*c,1); b.inputs['Roughness'].default_value=r
    if tr: b.inputs['Subsurface Weight'].default_value=0
    return k
V=[];F=[];Mi=[]
def quad(a,b,c,d,mi): n=len(V); V.extend([a,b,c,d]); F.append((n,n+1,n+2,n+3)); Mi.append(mi)
H=9.2; bend=1.7
def tr(t): return Vector((bend*t*t,.25*math.sin(t*3),H*t))
rings=60; seg=10
for i in range(rings):
    t0,t1=i/rings,(i+1)/rings; r0=.24*(1-t0*.5)+.14*max(0,.12-t0)*6; r1=(.24*(1-t1*.5)+.14*max(0,.12-t1)*6)*1.10
    for j in range(seg):
        a0,a1=[2*math.pi*(j+q)/seg for q in(0,1)]; p=lambda t,r,a:tuple(tr(t)+Vector((math.cos(a)*r,math.sin(a)*r,0))); quad(p(t0,r0*1.06,a0),p(t0,r0*1.06,a1),p(t1,r1*.96,a1),p(t1,r1*.96,a0),1 if i%2 else 0)
top=tr(1)
for k in range(34):
    az=k*2.39996+rnd.uniform(-.2,.2); lift=1.30-1.55*(k/34)+rnd.uniform(-.1,.1); L=rnd.uniform(3.3,4.2); d=Vector((math.cos(az),math.sin(az),0)); side=Vector((-math.sin(az),math.cos(az),0)); pts=[]; p=Vector(top); el=lift
    for i in range(27): pts.append(Vector(p)); p=p+(d*math.cos(el)+Vector((0,0,math.sin(el))))*(L/26); el-=.075+.02*(i/26)
    for i in range(26):
        a,b=pts[i],pts[i+1]; w=.030*(1-i/27); quad(tuple(a-side*w),tuple(a+side*w),tuple(b+side*w),tuple(b-side*w),3)
        if i<2: continue
        for q in range(3):
            c=a+(b-a)*(q/3); f=i/26; ln=(1.0*math.sin(math.pi*min(1,f*.86+.14))**.7+.08)*rnd.uniform(.85,1.1); T=(b-a).normalized()
            for sg in(-1,1):
                dr=(side*sg*.80+T*.55+Vector((0,0,-.38-.5*f+rnd.uniform(-.15,.12)))).normalized(); e=c+dr*ln*.55; g=c+dr*ln+Vector((0,0,-.22*ln)); wv=T*.032; mi=2 if k<31 else 4
                quad(tuple(c-wv),tuple(c+wv),tuple(e+wv*.9),tuple(e-wv*.9),mi); quad(tuple(e-wv*.9),tuple(e+wv*.9),tuple(g+wv*.12),tuple(g-wv*.12),mi)
for k in range(8):
    a=k*.8; c=top+Vector((math.cos(a)*.28,math.sin(a)*.28,-.32)); n=6
    for i in range(n):
        for j in range(4):
            f=lambda i,j:tuple(c+Vector((math.cos(2*math.pi*i/n)*math.sin(math.pi*j/4),math.sin(2*math.pi*i/n)*math.sin(math.pi*j/4),1.2*math.cos(math.pi*j/4)))*.16); quad(f(i,j),f(i+1,j),f(i+1,j+1),f(i,j+1),5)
me=bpy.data.meshes.new('p'); me.from_pydata([tuple(v) for v in V],[],F)
for x in (mat('t',(.25,.195,.135),.9),mat('t2',(.215,.165,.112),.9),mat('l',(.085,.20,.030),.42),mat('r',(.26,.30,.09),.5),mat('old',(.34,.27,.10),.6),mat('nut',(.16,.17,.05),.5)): me.materials.append(x)
me.polygons.foreach_set('material_index',Mi); o=bpy.data.objects.new('p',me); sc.collection.objects.link(o)
