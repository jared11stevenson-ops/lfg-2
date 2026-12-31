// Procedural PBR material library. Each layer is synthesised on the GPU at load into two texture arrays:
//   A (sRGB): albedo.rgb, roughness    B (linear): normal.xy, ambient occlusion/height, metalness
import { gl, Program, texture, target, bind, fullscreen, genMips, freeTex, FS_VERT } from './gl.js';

const LIBN = `
#define sat(x) clamp(x,0.,1.)
float h21(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
vec2 h22(vec2 p){vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));q+=dot(q,q.yzx+33.33);return fract((q.xx+q.yz)*q.zy);}
float vn(vec2 p,float P){vec2 i=floor(p),f=fract(p);f=f*f*f*(f*(f*6.-15.)+10.);
 return mix(mix(h21(mod(i,P)),h21(mod(i+vec2(1,0),P)),f.x),mix(h21(mod(i+vec2(0,1),P)),h21(mod(i+vec2(1,1),P)),f.x),f.y);}
float fbm(vec2 u,float P,int o){float s=0.,a=.5,n=0.;for(int i=0;i<o;i++){s+=a*vn(u*P,P);n+=a;P*=2.;a*=.5;u+=vec2(.37,.19);}return s/n;}
float rdg(vec2 u,float P,int o){float s=0.,a=.5,n=0.;for(int i=0;i<o;i++){s+=a*(1.-abs(vn(u*P,P)*2.-1.));n+=a;P*=2.;a*=.5;u+=vec2(.37,.19);}return s/n;}
vec3 vor(vec2 u,float P){vec2 p=u*P,i=floor(p),f=fract(p);float a=9.,b=9.,id=0.;for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){vec2 g=vec2(x,y),c=mod(i+g,P),o=h22(c+3.1)*.8+.1;float d=length(g+o-f);if(d<a){b=a;a=d;id=h21(c+7.7);}else if(d<b)b=d;}return vec3(a,b-a,id);}
float box(vec2 p,vec2 b,float r){vec2 q=abs(p)-b+r;return length(max(q,0.))+min(max(q.x,q.y),0.)-r;}
vec2 cr(vec2 u,vec2 n,float sh,out vec2 id){vec2 p=u*n;float r=floor(p.y);p.x+=mod(r,2.)*sh;id=vec2(mod(floor(p.x),n.x),mod(r,n.y));return fract(p)-.5;}
struct M{vec3 c;float r,m,h;};
`;
// u spans 0..1 over one tile (2 m unless noted). Output colour is display-referred sRGB, near neutral so tint carries hue.
export const LAYERS = {
  brick: `vec2 id;vec2 q=cr(u,vec2(8.,24.),.5,id);float n=fbm(u,16.,5),k=h21(id);vec2 e=vec2(.25,.0833);float d=box(q*e,e*.5-vec2(.012,.01)+(n-.5)*.008,.006);float b=1.-smoothstep(-.006,.004,d);
   float chip=smoothstep(.62,.75,fbm(u+.3,12.,4)+k*.15);M m;m.h=b*(.55+.3*k+.25*n-chip*.4)+(1.-b)*fbm(u,40.,3)*.22;m.c=mix(vec3(.55,.53,.5)*(.6+.4*n),mix(vec3(.62,.42,.36),vec3(.78,.6,.52),k)*(.65+.5*n),b);m.c=mix(m.c,vec3(.36,.33,.32),smoothstep(.55,.8,fbm(u+.7,3.,4))*.5);m.r=mix(.95,.78+.15*n,b);m.m=0.;return m;`,
  concrete: `float n=fbm(u,6.,6),g=fbm(u,64.,3);vec3 v=vor(u+fbm(u,8.,4)*.06,4.);float cr1=smoothstep(.016,.0,v.y)*smoothstep(.56,.7,fbm(u+.2,3.,3));vec3 pv=vor(u,40.);float pit=smoothstep(.2,.08,pv.x)*step(.8,pv.z);vec2 s=abs(fract(u*vec2(1.,1.))-.5);float seam=smoothstep(.496,.499,max(s.x,s.y));float str=fbm(u*vec2(1.,.0)+vec2(0.,.3),24.,3);
   M m;m.h=.6+.15*n+.1*g-cr1*.5-pit*.25-seam*.5;m.c=vec3(.62,.61,.59)*(.68+.4*n+.12*g)*(1.-.5*cr1)*(1.-.4*seam);m.c*=mix(1.,.75,smoothstep(.5,.75,str));m.r=.82+.12*g;m.m=0.;return m;`,
  corrugated: `float x=u.x*16.*6.28318;float w=sin(x)*.5+.5,n=fbm(u,8.,5);float ru=smoothstep(.52,.68,fbm(u*vec2(1.,1.)+vec2(.1,.5),4.,5)+(1.-w)*.08);float row=smoothstep(.985,.995,abs(fract(u.y*1.)-.5)*2.);vec2 rv=vec2(fract(u.x*8.)-.5,(fract(u.y*2.)-.5)*4.);float bolt=1.-smoothstep(.06,.08,length(rv));
   M m;m.h=w*.7+bolt*.35-row*.4+ru*n*.12;m.c=mix(vec3(.66,.66,.66)*(.75+.35*n),mix(vec3(.42,.24,.14),vec3(.6,.36,.2),n),ru);m.r=mix(.42+.2*n,.92,ru);m.m=mix(.85,.05,ru);return m;`,
  plate: `vec2 c=fract(u*2.)-.5;float e=max(abs(c.x),abs(c.y));float seam=smoothstep(.485,.495,e);vec2 rv=vec2(fract(u.x*16.)-.5,fract(u.y*16.)-.5);float edge=step(.42,e)*step(e,.482);float bolt=(1.-smoothstep(.2,.26,length(rv)))*edge;float n=fbm(u,6.,6);float ru=smoothstep(.5,.66,n+seam*.12+edge*.04);float sc=smoothstep(.8,.9,rdg(u*vec2(1.,1.),24.,2))*.3;
   M m;m.h=.5+bolt*.4-seam*.5+ru*fbm(u,40.,3)*.15;m.c=mix(vec3(.6)*(.8+.3*n)+sc*.12,mix(vec3(.38,.2,.12),vec3(.58,.34,.19),fbm(u+.4,16.,4)),ru);m.r=mix(.45+.2*n,.93,ru);m.m=mix(.8,.05,ru);return m;`,
  cobble: `vec2 id;vec2 w=u+vec2(fbm(u,6.,3),fbm(u+.4,6.,3))*.012;vec2 q=cr(w,vec2(10.,20.),.5,id);float k=h21(id),n=fbm(u,20.,5);vec2 e=vec2(.2,.1);float d=box(q*e,e*.5-vec2(.008+.006*k)+(n-.5)*.01,.026);float s=1.-smoothstep(-.03,.004,d);M m;m.h=s*(.5+.28*k+.16*n)+(1.-s)*n*.12;m.c=mix(vec3(.26,.25,.23)*(.6+.5*n),mix(vec3(.46,.45,.45),vec3(.68,.64,.6),k)*(.68+.45*n),smoothstep(.1,.6,s));m.r=mix(.95,.6+.22*n,s);m.m=0.;return m;`,
  asphalt: `float n=fbm(u,4.,5);vec3 g=vor(u,64.);vec3 v=vor(u,4.);float ck=smoothstep(.02,.0,v.y)*smoothstep(.45,.6,fbm(u+.6,3.,3));M m;m.h=.5+.25*(1.-g.x)+.1*n-ck*.5;m.c=vec3(.34,.34,.35)*(.7+.4*n+.25*(g.z-.5))*(1.-.5*ck);m.r=.88+.08*g.z;m.m=0.;return m;`,
  planks: `float X=u.x*8.;float id=floor(X),k=h21(vec2(id,3.));float yy=u.y+k;float e=abs(fract(X)-.5);float gap=smoothstep(.465,.49,e);float ey=abs(fract(yy*1.)-.5);gap=max(gap,smoothstep(.494,.498,ey));float gr=fbm(vec2(u.x*1.+k,yy*.0625*1.)+fbm(vec2(u.x,yy),4.,3)*.02,96.,3);float n=fbm(u,6.,5);float kn=smoothstep(.12,.0,length(vec2(fract(X)-.5,(fract(yy*2.+k*3.)-.5)*3.))-.02)*step(.55,h21(vec2(id,floor(yy*2.+k*3.))));
   M m;m.h=(1.-gap)*(.6+.2*gr+.12*k);m.c=mix(vec3(.5,.4,.32),vec3(.72,.6,.48),gr*.7+k*.3)*(.65+.45*n)*(1.-.75*gap);m.c*=1.-kn*.5;m.r=.68+.2*gr;m.m=0.;return m;`,
  plaster: `float n=fbm(u,4.,6);float p=smoothstep(.55,.58,fbm(u+.15,3.,6));float ed=smoothstep(.52,.555,fbm(u+.15,3.,6))-p;vec2 id;vec2 q=cr(u,vec2(8.,24.),.5,id);float b=1.-smoothstep(-.006,.004,box(q*vec2(.25,.0833),vec2(.113,.032),.006));vec3 v=vor(u,4.);float ck=smoothstep(.012,.0,v.y)*.6;
   M m;m.h=mix(.8+.06*n-ck*.2,.25+.2*b,p);m.c=mix(vec3(.8,.78,.73)*(.72+.35*n)*(1.-ck*.5),mix(vec3(.5,.47,.44),vec3(.62,.43,.36),b),p);m.c*=1.-ed*.35;m.c*=mix(1.,.7,smoothstep(.5,.8,fbm(vec2(u.x,u.y*.0+.2),16.,3)));m.r=.88;m.m=0.;return m;`,
  paint: `float n=fbm(u,5.,6);float ch=smoothstep(.63,.66,fbm(u+.45,6.,6));float g=fbm(u,64.,2);M m;m.h=.6+.05*g-ch*.18;m.c=mix(vec3(.82)*(.8+.25*n),mix(vec3(.4,.24,.16),vec3(.5,.48,.46),fbm(u,20.,3)),ch);m.r=mix(.38+.25*n,.85,ch);m.m=mix(.0,.35,ch);return m;`,
  slate: `vec2 id;vec2 q=cr(u,vec2(8.,12.),.5,id);float k=h21(id),n=fbm(u,16.,5);float ex=smoothstep(.5,.46,abs(q.x));float t=(.5-q.y);M m;m.h=ex*(.25+.55*(1.-t)+.12*k+.1*n)*smoothstep(.5,.47,abs(q.y+.0));m.c=mix(vec3(.38,.38,.41),vec3(.58,.55,.55),k)*(.65+.5*n)*(.4+.6*ex);m.r=.6+.25*n;m.m=0.;return m;`,
  bone: `float n=fbm(u,4.,6),g=rdg(u*vec2(1.,1.),6.,5);vec3 v=vor(u+n*.03,24.);float por=smoothstep(.22,.05,v.x)*smoothstep(.45,.7,fbm(u+.8,4.,3));vec3 f=vor(u+n*.05,3.);float ck=smoothstep(.015,.0,f.y);M m;m.h=.6+.25*n+.12*g-por*.35-ck*.4;m.c=mix(vec3(.6,.52,.41),vec3(.88,.82,.7),n)*(1.-.45*por)*(1.-.5*ck);m.r=.6+.25*n;m.m=0.;return m;`,
  fungus: `float n=fbm(u,4.,5);float g=rdg(u+n*.06,10.,4);vec3 v=vor(u,14.);float sp=smoothstep(.3,.12,v.x)*step(.5,v.z);M m;m.h=.35+.45*g+.25*sp;m.c=mix(vec3(.44,.36,.33),vec3(.74,.66,.58),g*.6+n*.4)+sp*vec3(.12,.1,.06);m.r=.55+.3*n;m.m=0.;return m;`,
  wallpaper: `vec2 p=fract(u*vec2(8.,8.))-.5;float st=smoothstep(.44,.47,abs(p.x));vec2 r=fract(u*8.+vec2(0.,.5))-.5;float a=atan(r.y,r.x);float fl=smoothstep(.02,.0,length(r)-.13-.05*cos(a*5.));float n=fbm(u,4.,6);float tr=smoothstep(.64,.66,fbm(u+.35,3.,6));float sta=smoothstep(.52,.7,fbm(u+.6,2.,5));
   M m;m.h=.6-tr*.3+.03*n;m.c=vec3(.8,.76,.66)*(.82+.2*n);m.c=mix(m.c,vec3(.62,.6,.5),fl*.7);m.c=mix(m.c,vec3(.68,.64,.54),st*.6);m.c=mix(m.c,vec3(.7,.68,.64)*(.8+.3*n),tr);m.c=mix(m.c,m.c*vec3(.72,.6,.44),sta*.7);m.r=.82;m.m=0.;return m;`,
  lino: `vec2 c=floor(u*8.),f=fract(u*8.)-.5;float k=mod(c.x+c.y,2.);float n=fbm(u,8.,5);float gp=smoothstep(.48,.495,max(abs(f.x),abs(f.y)));float w=smoothstep(.5,.75,fbm(u+.2,4.,5));M m;m.h=.6-gp*.3-w*.05;m.c=mix(vec3(.72,.69,.6),vec3(.42,.43,.38),k)*(.8+.25*n)*(1.-.5*gp);m.c=mix(m.c,vec3(.55,.5,.42),w*.45);m.r=.32+.4*w+.1*n;m.m=0.;return m;`,
  fabric: `vec2 p=u*128.;float a=sin(p.x*6.283)*.5+.5,b=sin(p.y*6.283)*.5+.5;float w=mod(floor(p.x)+floor(p.y),2.);float n=fbm(u,6.,5);M m;m.h=mix(a,b,w)*.24+.3*n;m.c=vec3(.8)*(.7+.35*n)*(.92+.08*mix(a,b,w));m.r=.92;m.m=0.;return m;`,
  soil: `float n=fbm(u,5.,6);vec3 v=vor(u,20.);float ms=smoothstep(.45,.65,fbm(u+.5,4.,5));M m;m.h=.3+.4*n+.2*(1.-v.x)*step(.6,v.z)+ms*.2*fbm(u,60.,2);m.c=mix(vec3(.36,.3,.25)*(.6+.7*n),vec3(.36,.4,.26)*(.6+.6*n),ms);m.r=.95;m.m=0.;return m;`,
  ashlar: `vec2 id;vec2 q=cr(u,vec2(3.,6.),.5,id);float k=h21(id),n=fbm(u,8.,6);vec2 e=vec2(.333,.1667);float d=box(q*e*2.,e-vec2(.012)+(n-.5)*.006,.02);float b=1.-smoothstep(-.02,.004,d);float chis=vn(u*vec2(80.,8.)+k*9.,80.)*.1;M m;m.h=b*(.6+.2*k+.18*n+chis)+(1.-b)*.1;m.c=mix(vec3(.34,.32,.3),mix(vec3(.55,.52,.48),vec3(.7,.66,.6),k)*(.7+.42*n),b);m.r=.85;m.m=0.;return m;`,
  tile: `vec2 id;vec2 q=cr(u,vec2(8.,16.),.5,id);float k=h21(id),n=fbm(u,6.,4);vec2 e=vec2(.25,.125);float d=box(q*e,e*.5-vec2(.007),.008);float b=1.-smoothstep(-.012,.002,d);float cz=smoothstep(.015,.0,vor(u,22.).y)*.3;M m;m.h=b*(.7+.05*k)+(1.-b)*.3;m.c=mix(vec3(.4,.38,.35),vec3(.82,.8,.76)*(.8+.2*k)*(1.-cz*.4),b);m.c=mix(m.c,m.c*vec3(.6,.55,.48),smoothstep(.55,.75,n)*.6);m.r=mix(.9,.14+.12*n,b);m.m=0.;return m;`,
  mesh: `vec2 p=u*16.;vec2 a=abs(fract(p)-.5);float bar=max(smoothstep(.34,.38,a.x),smoothstep(.34,.38,a.y));float n=fbm(u,8.,4);M m;m.h=bar;m.c=vec3(.5,.48,.46)*(.7+.4*n)*(.12+.88*bar);m.r=.5+.3*n;m.m=.75*bar;return m;`,
  leather: `vec3 v=vor(u+fbm(u,20.,2)*.02,56.);float n=fbm(u,5.,5);float cr2=smoothstep(.0,.25,v.y);M m;m.h=.4+.12*cr2+.35*rdg(u,5.,4);m.c=vec3(.7)*(.65+.45*n)*(.75+.25*cr2);m.r=.5+.25*n;m.m=0.;return m;`,
  drywall: `float n=fbm(u,5.,5),g=fbm(u,90.,2);float st=smoothstep(.62,.85,fbm(u+.6,2.,5));vec3 v=vor(u+fbm(u,5.,3)*.1,2.);float ck=smoothstep(.006,.0,v.y)*smoothstep(.55,.7,fbm(u+.3,3.,3));M m;m.h=.6+.06*g+.05*n-ck*.2;m.c=vec3(.8,.79,.76)*(.86+.2*n)*(1.-.18*st)*(1.-.35*ck);m.r=.86;m.m=0.;return m;`,
  enamel: `float n=fbm(u,4.,5),g=fbm(u,70.,2);float ch=smoothstep(.74,.76,fbm(u+.45,14.,5));float gr=smoothstep(.55,.85,fbm(u+.2,3.,5));M m;m.h=.6+.02*g-ch*.12;m.c=mix(vec3(.82)*(.88+.16*n)*(1.-.16*gr),vec3(.36,.3,.26),ch);m.r=mix(.3+.2*n,.8,ch);m.m=0.;return m;`,
};
export const MAT = Object.fromEntries(Object.keys(LAYERS).map((k, i) => [k, i]));
// Pseudo-layers handled in the G-buffer shader rather than sampled from the arrays.
Object.assign(MAT, { flat: 30, window: 31, atlas: 32, water: 33, glass: 34, skin: 35 });

export function buildMaterials(size) {
  const names = Object.keys(LAYERS), N = names.length;
  const A = texture({ w: size, h: size, d: N, array: true, fmt: 'SRGBA8', wrap: 'repeat', mips: true });
  const B = texture({ w: size, h: size, d: N, array: true, fmt: 'RGBA8', wrap: 'repeat', mips: true });
  for (const t of [A, B]) if (gl.aniso) { gl.bindTexture(t.target, t.tex); gl.texParameterf(t.target, gl.aniso.TEXTURE_MAX_ANISOTROPY_EXT, 8); }
  const progs = names.map(n => new Program('mat:' + n, FS_VERT, `in vec2 vUV;layout(location=0)out vec4 A;layout(location=1)out vec4 B;${LIBN}
   M mt(vec2 u){${LAYERS[n]}}
   void main(){vec2 e=vec2(1./${size}.,0.);M m=mt(vUV);float hx=mt(vUV+e).h-mt(vUV-e).h,hy=mt(vUV+e.yx).h-mt(vUV-e.yx).h;vec3 n=normalize(vec3(-hx,-hy,${(28 / size).toFixed(5)}));
   vec2 k=vec2(6./${size}.,0.);float av=(mt(vUV+k).h+mt(vUV-k).h+mt(vUV+k.yx).h+mt(vUV-k.yx).h)*.25;float ao=clamp(1.-max(0.,av-m.h)*2.2,.25,1.);
   vec3 c=clamp(m.c,0.,1.);A=vec4(mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),step(.04045,c)),clamp(m.r,.04,1.));B=vec4(n.xy*.5+.5,ao,m.m);}`));
  return { A, B, async run(onP) {
    for (let i = 0; i < N; i++) {
      const p = progs[i].finish(), t = target([{ t: A, layer: i }, { t: B, layer: i }]); bind(t); gl.disable(gl.BLEND); gl.disable(gl.DEPTH_TEST); p.use(); fullscreen(); gl.deleteFramebuffer(t.fb); gl.deleteProgram(p.p);
      onP?.((i + 1) / N); if (i % 4 === 3) await new Promise(r => setTimeout(r, 0));
    } genMips(A); genMips(B);
  } };
}
