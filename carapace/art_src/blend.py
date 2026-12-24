"""Blender side: high -> low, unwrap, bake (Cycles), rig, export."""
import bpy, numpy as np, os
DRAFT = bool(os.environ.get('DRAFT'))   # quick shape review, never shipped
from PIL import Image

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.device = 'CPU'; sc.cycles.samples = 12
    sc.cycles.use_denoising = False

def to_obj(name, v, f, M=None):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(v)); me.vertices.foreach_set('co', np.asarray(v,np.float32).ravel())
    me.loops.add(len(f)*3); me.loops.foreach_set('vertex_index', np.asarray(f,np.int32).ravel())
    me.polygons.add(len(f)); me.polygons.foreach_set('loop_start', np.arange(0,len(f)*3,3,dtype=np.int32))
    me.polygons.foreach_set('loop_total', np.full(len(f),3,dtype=np.int32))
    me.update(calc_edges=True); me.validate()
    me.shade_smooth()
    if M is not None:
        a = me.color_attributes.new('M','FLOAT_COLOR','POINT'); a.data.foreach_set('color', M.astype(np.float32).ravel())
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); return ob

def sel(*obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.context.view_layer.objects.active = obs[-1]

def decimate(ob, tris):
    lo = ob.copy(); lo.data = ob.data.copy(); lo.name = ob.name+'_lo'; bpy.context.scene.collection.objects.link(lo)
    if 'M' in lo.data.color_attributes: lo.data.color_attributes.remove(lo.data.color_attributes['M'])
    n = len(lo.data.polygons)
    if n > tris:
        m = lo.modifiers.new('d','DECIMATE'); m.ratio = tris/n; sel(lo); bpy.ops.object.modifier_apply(modifier='d')
    return lo

class G:   # terse node graph helper
    def __init__(s, mat): mat.use_nodes = True; s.t = mat.node_tree; s.t.nodes.clear()
    def n(s, ty, _out=0, _set={}, **inp):
        nd = s.t.nodes.new('ShaderNode'+ty)
        for k,v in _set.items(): setattr(nd,k,v)
        for k,v in inp.items():
            k = int(k[1:]) if k[0]=='_' else k.replace('_',' ')
            if hasattr(v,'links') or isinstance(v, bpy.types.NodeSocket): s.t.links.new(v, nd.inputs[k])
            else: nd.inputs[k].default_value = v
        return nd if _out is None else nd.outputs[_out]
    def m(s, op, a, b=0., c=0., clamp=False): return s.n('Math',0,{'operation':op,'use_clamp':clamp},_0=a,_1=b,_2=c)
    def mix(s, f, a, b, mode='MIX'):
        nd = s.t.nodes.new('ShaderNodeMix'); nd.data_type='RGBA'; nd.blend_type=mode
        for i,v in ((0,f),(6,a),(7,b)):
            if isinstance(v, bpy.types.NodeSocket): s.t.links.new(v, nd.inputs[i])
            else: nd.inputs[i].default_value = v if i==0 else (*v[:3],1)
        return nd.outputs[2]
    def step(s, x, a, b): return s.n('MapRange',0,{'interpolation_type':'SMOOTHSTEP'},Value=x,From_Min=a,From_Max=b)

def srgb(h):
    c = [int(h[i:i+2],16)/255 for i in (0,2,4)]; return tuple(((x+.055)/1.055)**2.4 if x>.04 else x/12.92 for x in c)

def material(p):
    """p: colours (hex) c1,c2 carapace, fl flesh, hn horn, gl glow, ed worn edge; numbers: metal, rough, pit, scale"""
    mat = bpy.data.materials.new('hi'); g = G(mat); S = p.get('scale',1.)
    att = g.n('Attribute',None,{'attribute_name':'M'}); sp = g.n('SeparateColor',None,Color=att.outputs[0])
    a_, b_, c_, d_ = *sp.outputs, att.outputs['Alpha']
    co = g.n('NewGeometry',None).outputs
    pos, pt = co['Position'], co['Pointiness']
    nz = lambda sc, det=6, r=.55, dis=0., vec=pos: g.n('TexNoise',0,Vector=vec,Scale=sc*S,Detail=det,Roughness=r,Distortion=dis)
    big, mid, fine = nz(3.5), nz(14,8,.62,.6), nz(70,6,.7)
    st = g.n('Mapping',0,Vector=pos,Scale=(1,1,.12)); scr = nz(60,4,.7,1.5,st)
    pit = g.n('TexVoronoi',0,{'feature':'SMOOTH_F1'},Vector=pos,Scale=p.get('pitscale',55)*S)
    ao = g.n('AmbientOcclusion',1,{'samples':2 if DRAFT else 8,'inside':False,'only_local':True},Distance=p.get('aod',.12))
    edge = g.m('MULTIPLY', g.step(pt,.508,.545), g.m('ADD',g.m('MULTIPLY',mid,1.3),.15), clamp=True)
    cav = g.step(pt,.492,.44)
    cara = g.mix(g.step(g.m('ADD',g.m('MULTIPLY',big,.65),g.m('MULTIPLY',mid,.35)),.40,.62), srgb(p['c1']), srgb(p['c2']))
    cara = g.mix(g.m('MULTIPLY',g.step(fine,.55,.75),.35), cara, srgb(p['ed']))
    cara = g.mix(g.m('MULTIPLY',edge,p.get('wear',.75)), cara, srgb(p['ed']))
    fl = g.mix(g.step(mid,.35,.7), srgb(p['fl']), tuple(x*.45 for x in srgb(p['fl'])))
    hn = g.mix(g.step(scr,.35,.7), srgb(p['hn']), tuple(x*.4 for x in srgb(p['hn'])))
    hn = g.mix(g.m('MULTIPLY',edge,.6), hn, tuple(min(1,x*1.6+.05) for x in srgb(p['hn'])))
    cells = g.n('TexVoronoi',0,{'feature':'DISTANCE_TO_EDGE'},Vector=pos,Scale=95*S)
    gl = g.mix(g.step(cells,.0,.12), tuple(x*.25 for x in srgb(p['gl'])), srgb(p['gl']))
    col = g.mix(b_, cara, fl); col = g.mix(c_, col, hn); col = g.mix(d_, col, gl)
    col = g.mix(g.m('MULTIPLY',cav,.65), col, tuple(x*.12 for x in srgb(p['c1'])))
    grime = g.m('MULTIPLY', g.m('SUBTRACT',1.,ao), g.m('ADD',mid,.35), clamp=True)
    col = g.mix(g.m('MULTIPLY',grime,.8), col, srgb(p.get('gr','1a120c')))
    r = p.get('rough',.32)
    ro = g.m('ADD', r, g.m('MULTIPLY',g.m('SUBTRACT',mid,.5),.5)); ro = g.m('ADD',ro,g.m('MULTIPLY',b_,.35))
    ro = g.m('ADD',ro,g.m('MULTIPLY',c_,.18)); ro = g.m('ADD',ro,g.m('MULTIPLY',grime,.4))
    ro = g.m('SUBTRACT',ro,g.m('MULTIPLY',d_,.3)); ro = g.m('MAXIMUM',g.m('MINIMUM',ro,.95),.08)
    me = g.m('MULTIPLY', g.m('MULTIPLY',a_,p.get('metal',.35)), g.m('SUBTRACT',1.,g.m('MULTIPLY',grime,.8)), clamp=True)
    orm = g.n('CombineColor',0,Red=ao,Green=ro,Blue=me)
    glm = g.m('MULTIPLY', d_, g.step(cells,.0,.10))
    # micro relief
    h = g.m('MULTIPLY', g.step(pit,.0,.45), p.get('pit',.5)); h = g.m('MULTIPLY',h,g.m('SUBTRACT',1.,b_))
    h = g.m('ADD',h,g.m('MULTIPLY',mid,1.2)); h = g.m('ADD',h,g.m('MULTIPLY',scr,g.m('ADD',.25,g.m('MULTIPLY',c_,1.4))))
    h = g.m('ADD',h,g.m('MULTIPLY',g.m('MULTIPLY',b_,fine),2.2)); h = g.m('ADD',h,g.m('MULTIPLY',g.m('MULTIPLY',d_,g.step(cells,0.,.2)),1.5))
    bump = g.n('Bump',0,Strength=p.get('bump',.55),Distance=.006/S,Height=h)
    out = g.n('OutputMaterial',None); em = g.n('Emission',None); df = g.n('BsdfDiffuse',None,Normal=bump)
    def use(w):
        L = g.t.links
        if w=='nrm': L.new(df.outputs[0], out.inputs[0]); return
        L.new({'col':col,'orm':orm,'glow':glm}[w], em.inputs[0]); L.new(em.outputs[0], out.inputs[0])
    return mat, use

def unwrap(los, size):
    """one shared atlas for all parts, charts grown by xatlas (few, large islands)"""
    import xatlas
    at = xatlas.Atlas(); fs = []
    for o in los:
        me = o.data; v = np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',v)
        f = np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',f)
        at.add_mesh(v.reshape(-1,3), f.reshape(-1,3).astype(np.uint32)); fs.append(f)
    co = xatlas.ChartOptions(); co.max_cost = 9.; co.normal_deviation_weight = 1.1; co.roundness_weight = .02; co.straightness_weight = 2.; co.normal_seam_weight = .6; co.max_iterations = 2
    po = xatlas.PackOptions(); po.resolution = size; po.padding = 3 if size > 600 else 2; po.bilinear = True; po.create_image = False
    lo, hi = 20., 3000.; po.texels_per_unit = 0
    at.generate(co, po); print('charts', at.chart_count, 'atlases', at.atlas_count, 'size', at.width, at.height, 'use %.2f' % at.utilization, flush=True)
    m = max(at.width, at.height)
    for i,(o,f) in enumerate(zip(los,fs)):
        vm, idx, uv = at[i]; assert (vm[idx.ravel()] == f).all(), 'loop order changed'
        o.data.uv_layers.active.data.foreach_set('uv', (uv[idx.ravel()]*np.array([at.width,at.height])/m).astype(np.float32).ravel())

def bake(parts, pal, size, out, ext=.02):
    """parts: [(name, v, f, M, tris)] -> dict name -> low object with uvs in one shared atlas"""
    mat, use = material(pal); his, los = [], []; off = 0.
    for nm, v, f, M, tris in parts:
        hi = to_obj(nm, v, f, M); hi.data.materials.append(mat)
        lo = decimate(hi, tris); cull_hidden(lo, hi); w = v[:,0].max()-v[:,0].min(); dx = off-v[:,0].min(); off += w+.35
        for o in (hi, lo): o.data.transform(__import__('mathutils').Matrix.Translation((dx,0,0)))
        lo['dx'] = dx; his.append(hi); los.append(lo)
    lm = bpy.data.materials.new('lo'); lm.use_nodes = True
    tex = lm.node_tree.nodes.new('ShaderNodeTexImage'); lm.node_tree.nodes.active = tex
    for o in los: o.data.materials.clear(); o.data.materials.append(lm); o.data.uv_layers.new(name='UVMap')
    unwrap(los, size)
    jl = [o.copy() for o in los]
    for o,j in zip(los,jl): j.data = o.data.copy(); bpy.context.scene.collection.objects.link(j)
    sel(*jl); bpy.ops.object.join(); low = bpy.context.view_layer.objects.active
    sel(*his); bpy.ops.object.join(); high = bpy.context.view_layer.objects.active
    res = {}; sc = bpy.context.scene
    for w in ('col','orm','glow','nrm'):
        im = bpy.data.images.new(w,size,size,alpha=False,float_buffer=False); im.colorspace_settings.name = 'sRGB' if w=='col' else 'Non-Color'
        tex.image = im; use(w); sc.cycles.samples = 1 if DRAFT else {'orm':12,'col':4,'glow':2,'nrm':4}[w]
        sel(high, low)
        bpy.ops.object.bake(type='NORMAL' if w=='nrm' else 'EMIT', use_selected_to_active=True, cage_extrusion=ext, max_ray_distance=ext*2.2, margin=6, normal_space='TANGENT')
        a = np.empty(size*size*4,np.float32); im.pixels.foreach_get(a); res[w] = (a.reshape(size,size,4)[::-1,:,:3].clip(0,1)*255).astype(np.uint8)
    Image.fromarray(np.dstack([res['col'],res['glow'][:,:,0]])).save(out+'_col.png')
    Image.fromarray(res['orm']).save(out+'_orm.png'); Image.fromarray(res['nrm']).save(out+'_nrm.png')
    bpy.data.objects.remove(high); bpy.data.objects.remove(low)
    d = {}
    for o,(nm,*_) in zip(los,parts):
        o.data.transform(__import__('mathutils').Matrix.Translation((-o['dx'],0,0))); del o['dx']; d[nm] = o
    return d

def cull_hidden(lo, hi, rays=16 if DRAFT else 48):
    """drop low faces no ray can leave from: sealed interiors only waste texels and vertices"""
    import bmesh; from mathutils.bvhtree import BVHTree; from mathutils import Vector
    bm = bmesh.new(); bm.from_mesh(lo.data); bv = BVHTree.FromBMesh(bm, epsilon=0.)
    i = np.arange(rays)+.5; ph = np.arccos(1-2*i/rays); th = np.pi*(1+5**.5)*i
    D = [Vector(x) for x in np.stack([np.cos(th)*np.sin(ph),np.sin(th)*np.sin(ph),np.cos(ph)],1)]
    dead = []
    for f in bm.faces:
        n = f.normal; o = f.calc_center_median()+n*.003
        if not any(n.dot(d) > .08 and bv.ray_cast(o, d, 3.)[0] is None for d in D): dead.append(f)
    bmesh.ops.delete(bm, geom=dead, context='FACES'); bm.to_mesh(lo.data); bm.free()
    return len(dead)

def mirror(ob, name):
    import mathutils
    o = ob.copy(); o.data = ob.data.copy(); o.name = name; bpy.context.scene.collection.objects.link(o)
    o.data.transform(mathutils.Matrix.Scale(-1,4,(1,0,0))); o.data.flip_normals(); return o

def export(obs, path):
    sel(*obs)
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format='GLB', export_materials='NONE', export_yup=True,
        export_tangents=True, export_animations=False, export_apply=False, export_skins=True, export_normals=True, export_texcoords=True)
