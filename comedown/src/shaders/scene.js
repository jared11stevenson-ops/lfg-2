import { FRAME, LIB, WPOS, SKY, VOLUME, PROBES, BRDF, SHADOWS } from './common.js';

// ---------- geometry ----------
// Static vertex: pos, packed normal, uv (metres), colour, mat(layer, emissive, wetMask, flags)
export const STATIC_VS = FRAME + `
layout(location=0)in vec3 aP;layout(location=1)in vec4 aN;layout(location=2)in vec2 aU;layout(location=3)in vec4 aC;layout(location=4)in vec4 aM;
uniform mat4 uM,uPM;uniform vec4 uTint;
out vec3 vW,vN,vL;out vec2 vU;out vec4 vC;flat out vec4 vM;out vec4 vCur,vPrv;
void main(){vec4 w=uM*vec4(aP,1.);
#ifdef SWAY
 float k=aM.w>.5&&aM.w<.6?1.:0.;w.xyz+=k*aC.a*vec3(sin(TIME*1.7+w.x*.9+w.z),0.,cos(TIME*1.3+w.z*.8))*.06;
#endif
 vW=w.xyz;vN=mat3(uM)*aN.xyz;vL=aP;vU=aU;vC=aC*uTint;vM=aM;vCur=uVP*w;vPrv=uPrevVP*(uPM*vec4(aP,1.));gl_Position=vCur;}`;
// Skinned vertex: pos, normal, colour, mat(layer, rough, metal, id), bones, weights
export const SKIN_CORE = `
layout(location=0)in vec3 aP;layout(location=1)in vec4 aN;layout(location=3)in vec4 aC;layout(location=4)in vec4 aM;layout(location=5)in uvec4 aB;layout(location=6)in vec4 aW;
uniform highp sampler2D uBones;uniform int uRow,uPRow;
mat4 bm(uint b,int row){int x=int(b)*3;vec4 a=texelFetch(uBones,ivec2(x,row),0),c=texelFetch(uBones,ivec2(x+1,row),0),d=texelFetch(uBones,ivec2(x+2,row),0);return transpose(mat4(a,c,d,vec4(0,0,0,1)));}
mat4 skin(int row){vec4 w=aW/dot(aW,vec4(1.));mat4 m=bm(aB.x,row)*w.x;if(w.y>.004)m+=bm(aB.y,row)*w.y;if(w.z>.004)m+=bm(aB.z,row)*w.z;if(w.w>.004)m+=bm(aB.w,row)*w.w;return m;}`;
export const SKIN_VS = FRAME + SKIN_CORE + `
out vec3 vW,vN,vL,vLN,vR0,vR1;out float vB;out vec4 vC;flat out vec4 vM;out vec4 vCur,vPrv;
uniform vec4 uF0,uF1,uF2,uFa,uFb; // face: centre+scale | width,length,eyes,fem | lips,brow,on,pressed | brow up,brow down,smile,round | gaze x,y,wide,open
float bump(vec2 d,vec2 r){d/=r;return exp(-dot(d,d));}
vec3 face(vec3 p){if(uF0.w<=0.||uF2.z<.5||abs(aM.w*255.-1.)>.5)return p;vec3 q=(p-uF0.xyz)/uF0.w;if(q.z<.02||q.y<-.125||q.y>.075||abs(q.x)>.085)return p;float s=q.x<0.?-1.:1.,ax=abs(q.x),my=-.0705*(.5+.5*uF1.y),ml=.0225*(1.-.05*uF1.w),mc=my-.0006,fz=smoothstep(.02,.05,q.z);vec3 d=vec3(0);
 // brows
 float b=bump(vec2(ax-.03,q.y-.031),vec2(.026,.015)),bi=bump(vec2(ax-.013,q.y-.028),vec2(.012,.014)),bo=bump(vec2(ax-.043,q.y-.03),vec2(.012,.012));d.y+=uFa.x*.0062*b;float dn=max(uFa.y,0.),wr=max(-uFa.y,0.);d.y-=dn*.0062*bi-dn*.0015*bo;d.x-=s*dn*.0032*bi;d.z+=dn*.0018*bi;d.y+=wr*(.0068*bi-.0025*bo);
 // mouth: corners, then lips, then how far apart they are
 float c=bump(vec2(ax-ml*1.05,q.y-mc),vec2(.012,.012)),L=bump(vec2(q.x,q.y-mc),vec2(.02,.0105)),sm=uFa.z;d.y+=c*sm*.0062;d.x+=s*c*(max(sm,0.)*.0042+uFb.z*.0042-uFa.w*.0078);d.z-=c*max(sm,0.)*.003;d.z+=L*(uFa.w*.0052-uF2.w*.0028);
 d.y+=max(sm,0.)*.0036*bump(vec2(ax-.042,q.y+.03),vec2(.018,.014));float in1=1.-smoothstep(ml*.72,ml*1.02,ax),k=smoothstep(-.0016,.0016,q.y-mc)*2.-1.,op=uFb.w*in1*bump(vec2(0.,q.y-mc),vec2(1.,k>0.?.011:.02));d.y+=op*(k>0.?.0026*k:.0085*k);d.y-=uF2.w*.0016*k*L;
 return p+d*fz*uF0.w;}
void main(){mat4 m=skin(uRow);vec3 FP=face(aP);vec4 w=m*vec4(FP,1.);vW=w.xyz;vR0=m[0].xyz;vR1=m[1].xyz;vB=clamp((1.-determinant(mat3(m)))*2.2,0.,1.);vN=mat3(m)*aN.xyz;vLN=aN.xyz;vL=aP;vC=aC;vM=aM;vCur=uVP*w;vPrv=uPrevVP*(skin(uPRow)*vec4(FP,1.));gl_Position=vCur;}`;
export const SHADOW_VS = `layout(location=0)in vec3 aP;uniform mat4 uM,uL;void main(){gl_Position=uL*(uM*vec4(aP,1.));gl_Position.z=max(gl_Position.z,-1.);}`;
export const SHADOW_SKIN_VS = SKIN_CORE + `uniform mat4 uL;uniform vec3 uOff;void main(){vec4 w=skin(uRow)*vec4(aP,1.);w.xyz+=uOff;gl_Position=uL*w;}`;
export const SHADOW_FS = `void main(){}`;

const GOUT = `float crease(float n){n=1.-abs(n*2.-1.);return n*n;}
layout(location=0)out vec4 g0;layout(location=1)out vec4 g1;layout(location=2)out vec4 g2;layout(location=3)out vec2 g3;
uniform sampler2DArray uMA;uniform sampler2DArray uMB;uniform sampler2D uAtlas;uniform sampler2D uTop;uniform float uFade;
void put(vec3 a,float ao,vec3 n,float r,float m,float e,float id,float par,vec4 c,vec4 p,float ink){g0=vec4(sqrt(sat(a)),ao);g1=vec4(octEnc(n),clamp(r,.03,1.),m);g2=vec4(sqrt(sat(e/32.)),(id+.5)/16.,par,ink);
 vec2 v=(c.xy/c.w-uJit.xy)-(p.xy/p.w-uJit.zw);g3=v*.5;}
float open(vec3 p){vec3 u=volUVW(p);if(!inVol(u))return 1.;ivec2 q=ivec2(u.xz*uVolN.xz);return texelFetch(uTop,q,0).r<p.y+uVol.w*1.2?1.:0.;}
`;
export const STATIC_FS = FRAME + LIB + VOLUME + GOUT + `
in vec3 vW,vN,vL;in vec2 vU;in vec4 vC;flat in vec4 vM;in vec4 vCur,vPrv;
mat3 cot(vec3 N,vec3 p,vec2 u){vec3 a=dFdx(p),b=dFdy(p);vec2 c=dFdx(u),d=dFdy(u);vec3 e=cross(b,N),f=cross(N,a);vec3 T=e*c.x+f*d.x,B=e*c.y+f*d.y;float s=inversesqrt(max(max(dot(T,T),dot(B,B)),1e-12));return mat3(T*s,B*s,N);}
// Interior mapping: intersects the view ray with a virtual room behind each window cell.
vec3 room(vec2 uv,vec3 v,float seed,out float glow){vec2 c=floor(uv),f=fract(uv);float k=hash12(c+seed*17.),k2=hash12(c*1.7+seed*3.);vec3 d=vec3(v.xy,-abs(v.z)-.05);vec3 p=vec3(f,0.);vec3 q=(step(vec3(0),d)-p);q.z=-1.1;vec3 t=q/(d+1e-5*sign(d+1e-6));float m=min(min(t.x,t.y),t.z);vec3 h=p+d*m;
 vec3 wall=mix(vec3(.5,.36,.24),mix(vec3(.24,.42,.4),vec3(.58,.5,.36),k2),k);vec3 col=wall*(.35+.65*h.y);if(m==t.z){float fr=step(.3,fract(h.x*1.7+k))*step(.35,h.y)*step(h.y,.75);col*=mix(1.,.55,fr);float fig=smoothstep(.13,.1,length((h.xy-vec2(.3+.4*k2,.42))*vec2(1.,.55)))*step(.62,k2);col*=1.-.85*fig;}
 if(m==t.y&&d.y<0.)col*=.45;float cur=smoothstep(.16+.2*k2,.12+.2*k2,min(f.x,1.-f.x));col=mix(col,vec3(.42,.2,.13)*(.6+.4*sin(f.x*60.)),cur*.85);glow=step(.42,k);return col*(.7+.6*k2);}
void main(){vec3 N=normalize(vN);if(!gl_FrontFacing)N=-N;float L=floor(vM.x*255.+.5),e=vM.y,wm=vM.z;float fl=floor(vM.w*255.+.5);vec3 V=normalize(uCam.xyz-vW);float vd=length(uCam.xyz-vW);
 vec3 alb;float ro,me=0.,ao=1.;vec3 n=N;float id=0.,par=0.,em=0.,ink=1.;float h=.5;
 if(uFade<1.&&ign(gl_FragCoord.xy,0.)>uFade)discard;
 if(L<29.5){vec2 u=vU*(L==14.?4.:.5);vec4 A=texture(uMA,vec3(u,L)),B=texture(uMB,vec3(u,L));mat3 T=cot(N,vW,vU);vec3 tn=vec3(B.xy*2.-1.,0.);tn.z=sqrt(max(.05,1.-dot(tn.xy,tn.xy)));float nf=1.-.6*smoothstep(15.,70.,vd);if(L==2.){float k=smoothstep(.1,.34,length(vec2(dFdx(u.x),dFdy(u.x)))*16.);nf*=1.-k;B.z=mix(B.z,.8,k);}n=normalize(T*vec3(tn.xy*nf,tn.z));
  float mac=vnoise(vW*.35)*.6+vnoise(vW*1.3)*.4;alb=A.rgb*vC.rgb*1.45*(.8+.4*mac);ro=A.a;ao=B.z;me=B.a;h=B.z;
  if(L==7.){vec3 q=vW;float e=vnoise(q*.5+7.)*.5+vnoise(q*1.6+3.)*.27+vnoise(q*5.)*.15+vnoise(q*17.)*.08+.07*exp(-max(q.y,0.)*.7),p=smoothstep(.628,.64,e),ed=smoothstep(.6,.628,e)-p;if(e>.6){vec4 C=texture(uMA,vec3(u,0.));vec4 D=texture(uMB,vec3(u,0.));alb=mix(alb*(1.-.3*ed),C.rgb*vec3(.72,.55,.46)*mix(vec3(1.),vC.rgb,.25)*1.3*(.75+.4*mac),p);ao=mix(ao,D.z*.8,p);ro=mix(ro,C.a,p);vec3 t2=vec3(D.xy*2.-1.,0.);t2.z=sqrt(max(.05,1.-dot(t2.xy,t2.xy)));n=normalize(mix(n,normalize(T*vec3(t2.xy*nf,t2.z)),p));}float s=vnoise(vec3(q.x*4.,q.y*.3,q.z*4.));alb*=1.-.22*smoothstep(.5,.82,s);}
  if(L==1.){if(abs(N.y)<.5){float s=vnoise(vec3(vW.x*5.,vW.y*.35,vW.z*5.));alb*=1.-.28*smoothstep(.52,.8,s);}else if(N.y>.5){float s=vnoise(vW*.9+5.)*.6+vnoise(vW*3.1)*.4;alb*=1.-.3*smoothstep(.56,.74,s);ro=mix(ro,.55,.5*smoothstep(.56,.74,s));}}
  if(L==2.){vec3 q=vW*vec3(1.,.42,1.);float s=vnoise(q*.8+2.)*.42+vnoise(q*2.6)*.3+vnoise(q*9.)*.18+vnoise(vW*26.)*.1,rs=smoothstep(.53,.63,s)*.9;alb=mix(alb,mix(vec3(.1,.045,.024),vec3(.3,.13,.06),vnoise(vW*14.)),rs);ro=mix(ro,.92,rs);me*=1.-rs*.94;}
  if(L==14.){id=fl==2.?3.:2.;par=fl==2.?.8:0.;vec3 q=vW*3.1;float e=.02,a=crease(vnoise(q))+.5*crease(vnoise(q*2.3+4.));mat3 tb=basis(N);vec3 g=vec3(0),q1=q+tb[0]*e*3.1,q2=q+tb[1]*e*3.1;g=(tb[0]*(crease(vnoise(q1))+.5*crease(vnoise(q1*2.3+4.))-a)+tb[1]*(crease(vnoise(q2))+.5*crease(vnoise(q2*2.3+4.))-a))/e;n=normalize(n-g*.022);alb*=.9+.14*a;}
  if(fl==2.){id=3.;par=.8;}if(fl==3.){id=4.;par=1.;ro=min(ro,.35);}if(fl==4.){id=2.;}
  if(L==${18}.&&B.z<.34)discard;
 }else if(L<30.5){alb=vC.rgb;ro=wm;wm=0.;if(fl==2.){id=3.;par=.8;}if(fl==1.){me=1.;}}
 else if(L<31.5){mat3 T=cot(N,vW,vU);vec3 tv=transpose(T)*(-V);vec2 g=abs(fract(vU)-.5);float fr=smoothstep(.45,.465,max(g.x,g.y));float mu=smoothstep(.022,.014,abs(fract(vU.x)-.5))+smoothstep(.022,.014,abs(fract(vU.y)-.62));fr=max(fr,mu);float glow;vec3 r=room(vU,vec3(tv.x,tv.y,tv.z),floor(vC.a*255.+.5),glow);
  float lit=glow*e*32.;alb=mix(r*vC.rgb,vec3(.09,.085,.08),fr);em=mix(lit*(.35+.65*lum(r)*2.),0.,fr);ro=mix(.08,.6,fr);if(lit<.01){alb=mix(vec3(.02,.025,.03),alb,fr);}n=normalize(N+(vnoise(vW*2.)-.5)*.02);id=4.;par=1.-fr;}
 else if(L<32.5){vec4 A=texture(uAtlas,vU);if(A.a<.4)discard;alb=A.rgb*vC.rgb;ro=.75;em=e*32.;if(fl==2.){id=3.;par=.7;}}
 else if(L<33.5){vec2 p=vW.xz;vec3 w=vec3(0);float t=TIME;for(int i=0;i<4;i++){float s=pow(1.9,float(i));float a=float(i)*1.9;vec2 q=mat2(cos(a),sin(a),-sin(a),cos(a))*p*.35*s;w.xy+=(vec2(vnoise(vec3(q+vec2(.1,0),t*.5*sqrt(s))),vnoise(vec3(q+vec2(0,.1),t*.5*sqrt(s))))-vnoise(vec3(q,t*.5*sqrt(s))))*3.5/sqrt(s);}
  n=normalize(vec3(-w.x*.6,1.,-w.y*.6));alb=vC.rgb;ro=.06;id=5.;}
 else{alb=vC.rgb;ro=.05;id=4.;par=1.;em=e*32.;}
 if(L<31.)em=max(em,e*32.);
 // Weather: porous darkening, water film, puddles and ripple rings where the sky is open.
 float wet=uWet.x*wm;if(wet>.01&&id!=5.){float op=vd<45.?open(vW+N*.3):1.;wet*=mix(.12,1.,op);float up=sat(N.y);float pn=vnoise(vec3(vW.xz*.45,3.))*.65+vnoise(vec3(vW.xz*1.7,9.))*.35;float pud=smoothstep(.49,.6,pn+(.6-h)*.22)*smoothstep(.9,.98,up)*uWet.z*op;
  float por=sat((ro-.35)*1.6)*(1.-me);alb*=mix(1.,mix(.62,.42,por),wet);ro=mix(ro,mix(ro*.45,.09,up*.6),wet*.85);
  if(pud>.01){vec3 rn=vec3(0);if(vd<18.&&uWet.y>.01)for(int i=0;i<2;i++){vec2 q=vW.xz*(2.2+float(i)*1.3)+float(i)*5.;vec2 c=floor(q);float hh=hash12(c+float(i)*31.);float tt=fract(TIME*(.9+hh*.6)+hh);vec2 o=hash22(c+floor(TIME*(.9+hh*.6)+hh))*.6+.2;vec2 dl=fract(q)-o;float r=length(dl);float rg=sin((r-tt*.45)*60.)*exp(-abs(r-tt*.45)*22.)*(1.-tt);rn.xz+=dl/(r+.01)*rg*.35*uWet.y;}
   vec3 pnm=normalize(vec3(rn.x,1.,rn.z));n=normalize(mix(n,pnm,pud));ro=mix(ro,.04,pud);alb*=mix(1.,.55,pud);ao=mix(ao,1.,pud);me*=1.-pud;}
  else if(wet>.2&&up<.6&&vd<20.){float s=vnoise(vec3((vW.x+vW.z)*14.,vW.y*1.2+TIME*1.1,1.));n=normalize(n+vec3(s-.5,0.,s-.5)*.12*wet);}}
 put(alb,ao,n,ro,me,em,id,par,vCur,vPrv,ink);}`;

export const SKIN_FS = FRAME + LIB + VOLUME + GOUT + `
in vec3 vW,vN,vL,vLN,vR0,vR1;in float vB;in vec4 vC;flat in vec4 vM;in vec4 vCur,vPrv;uniform vec4 uCh;uniform vec4 uCh2;uniform vec4 uDye,uF0,uF1,uF2,uFa,uFb;uniform vec3 uEye,uBrow,uLip; // uCh: flash, wet, dirt, emblem  uCh2: tint
// Cloth folds in the bind pose: long soft drapes, and tight rings that gather where a joint is bent.
float drape(float al,float ar,float z,float g,float sg){vec3 q=vec3(ar*6.,al*8.+ar*9.*sg,z*6.);float wr=vnoise(q*.7+3.)*1.6;float a=crease(vnoise(q+wr)),b=g>.05?crease(vnoise(vec3(ar*9.,al*34.+wr*2.,z*9.)+7.)):0.;return a*.0115*(.55+.45*g)+b*.0062*g;}
float folds(vec3 p,float bend){float ax=abs(p.x),sg=sign(p.x),arm=smoothstep(.17,.25,ax)*smoothstep(.86,.95,p.y),h=0.;
 if(arm>0.){vec2 r=vec2(ax-.182,p.y-1.425);float al=dot(r,vec2(.588,-.809));h+=arm*drape(al,dot(r,vec2(.809,.588)),p.z,sat(exp(-sq((al-.285)/.07))*.8+bend*1.6*smoothstep(.1,.2,al)),sg);}
 if(arm<1.){float y=p.y,g=sat(exp(-sq((y-.5)/.07))*.6+smoothstep(.27,.13,y)*.9+exp(-sq((y-1.07)/.09))*.7+exp(-sq((y-.9)/.07))*.5+bend*1.6*step(y,1.2));h+=(1.-arm)*drape(y,p.x,p.z,g,mix(.3,sg,smoothstep(1.,.82,y)))*mix(1.,.62,smoothstep(1.1,1.2,y)*smoothstep(-.02,.06,p.z));}return h;}
vec3 tri(vec3 p,vec3 n,float L,float s,out float ao,out vec3 dn,out float ro){vec3 w=pow(abs(n),vec3(4.));w/=w.x+w.y+w.z;vec4 a=texture(uMA,vec3(p.zy*s,L)),b=texture(uMA,vec3(p.xz*s,L)),c=texture(uMA,vec3(p.xy*s,L));vec4 A=texture(uMB,vec3(p.zy*s,L)),B=texture(uMB,vec3(p.xz*s,L)),C=texture(uMB,vec3(p.xy*s,L));
 vec2 x=A.xy*2.-1.,y=B.xy*2.-1.,z=C.xy*2.-1.;dn=vec3(0,x.y,x.x)*w.x+vec3(y.x,0,y.y)*w.y+vec3(z.x,z.y,0)*w.z;ao=dot(vec3(A.z,B.z,C.z),w);ro=a.a*w.x+b.a*w.y+c.a*w.z;return a.rgb*w.x+b.rgb*w.y+c.rgb*w.z;}
void main(){vec3 N=normalize(vN);if(!gl_FrontFacing)N=-N;float L=floor(vM.x*255.+.5),ro=vM.y,me=vM.z,id=floor(vM.w*255.+.5);vec3 alb=vC.rgb*vC.rgb,seamG=vec3(0);float ao=vC.a,par=.5,em=0.;
 if(uDye.a>0.&&id!=1.){float ox=smoothstep(1.9,3.,alb.r/max(max(alb.g,alb.b),.004));alb=mix(alb,uDye.rgb*clamp(alb.r/.2,.25,1.7),ox*uDye.a);}
 if(id!=1.)alb=mix(vec3(lum(alb)),alb,.78)*1.18+vec3(.012,.012,.014);
 if(uFade<1.&&ign(gl_FragCoord.xy,0.)>uFade)discard;
 float ns=.5,vcam=length(uCam.xyz-vW);if(id==1.){L=19.;ns=.07;}if(!gl_FrontFacing)ns=0.;
 if(L<29.5){float a2,r2;vec3 dn;vec3 t=tri(vL,normalize(vLN),L,L==14.?6.:L==19.?5.:1.,a2,dn,r2);vec3 q0=dFdx(vL),q1=dFdy(vL);if(id!=1.)alb*=t*1.5*(.93+.14*vnoise(vL*6.));ao*=mix(1.,a2,.7);ro=id==1.?ro:mix(ro,r2,.4);
  // Detail is built in the bind pose and carried out by the same rotation that moved the vertex.
  vec3 Lb=normalize(vLN);vec3 nb=Lb+dn*ns;
  if(id==2.||(id==0.&&L==19.)){float fk=(id==2.?1.:.5)*(1.-smoothstep(7.,22.,vcam));if(fk>.01){float e=.0035,h0=folds(vL,vB);mat3 tb=basis(Lb);vec3 g=(tb[0]*(folds(vL+tb[0]*e,vB)-h0)+tb[1]*(folds(vL+tb[1]*e,vB)-h0))/e;nb-=g*fk*1.45;float dp=smoothstep(.0,.009,h0);ao*=mix(1.,.62+.38*dp,fk);alb*=mix(1.,.86+.2*dp,fk);}}
  // Seams: how close this point is to one was measured when the clothes were cut, and rides in the metal channel.
  float sv=id==2.?me:0.,sd=(1.-sv)*.02,bh=0.;if(id==2.)me=0.;if(id==2.&&vcam<9.){float px=fwidth(sd)+1e-5,f=(1.-smoothstep(4.5,9.,vcam))*smoothstep(.25,.6,(abs(dFdx(sd))+abs(dFdy(sd)))/max(length(dFdx(vL))+length(dFdy(vL)),1e-6)*1.5);if(sv>.03){float gr=smoothstep(.0011+px,0.,sd),st=smoothstep(.0006+px,.0002,min(abs(sd-.0034),abs(sd-.0078)))*smoothstep(.3,.42,abs(fract((vL.x+vL.y+vL.z*.7)*210.)-.5)+.12)*(1.-smoothstep(.0005,.0016,px));alb*=1.-.55*gr*f;alb=mix(alb,alb*1.7+.018,st*.75*f);bh=(-gr*.0011+.0009*exp(-sq((sd-.0052)/.0036))-.0005*exp(-sq((sd-.0034)/.0009)))*f;ao*=1.-.35*gr*f;}
   float wf=(1.-smoothstep(.9,2.4,vcam));if(wf>0.&&L==14.){vec3 wn=abs(Lb);vec2 wu=wn.z>wn.x?vL.xy:vL.zy;if(wn.y>.8)wu=vL.xz;float tw=sin((wu.x+wu.y)*2600.)*.5+.5,ft=max(0.,1.-fwidth(wu.x+wu.y)*900.);alb*=1.-.2*tw*wf*ft;}}
  if(bh!=0.||sv>.03){vec3 sx=dFdx(vW),sy=dFdy(vW),gN=normalize(vN);if(!gl_FrontFacing)gN=-gN;vec3 a1=cross(sy,gN),a2=cross(gN,sx);float dt=dot(sx,a1);if(abs(dt)>1e-12){vec3 sg=(a1*dFdx(bh)+a2*dFdy(bh))*sign(dt)/abs(dt);float sl=length(sg);sg*=min(1.,1.1/max(sl,1e-4));seamG=sg;}}
  vec3 r0=normalize(vR0),r1=normalize(vR1-r0*dot(r0,vR1));N=normalize(mat3(r0,r1,cross(r0,r1))*normalize(nb));N=normalize(N-seamG);}
 if(id==1.){par=.6;float fr=vnoise(vL*220.);alb*=.92+.16*fr;alb=mix(vec3(lum(alb)),alb,.86);alb=mix(alb,alb*vec3(1.08,.9,.88),smoothstep(.45,.75,vnoise(vL*16.))*.4);}
 if(id==7.&&vM.y<.35){par=.5;ro=.36;alb*=.9+.25*vnoise(vL*vec3(70.,9.,70.));}else if(id==7.){par=.35+.3*vnoise(vL*3.);vec3 hq=vec3(vL.x*620.,vL.y*70.,vL.z*620.);float h0=vnoise(hq),hf=1.-smoothstep(3.,9.,vcam);N=normalize(N+(vec3(vnoise(hq+vec3(.5,0,0)),.5,vnoise(hq+vec3(0,0,.5)))-vec3(h0,.5,h0))*1.5*hf);alb*=.5+.95*mix(.5,h0,hf*.8)+.25*smoothstep(.5,.9,vnoise(vL*vec3(70.,9.,70.)));ro=.42+.2*h0;}
 if(id==8.){em=ro*32.;ro=.4;id=0.;}
 if(id==4.){par=.8;if(uF0.w>0.&&length((vL-uF0.xyz)/uF0.w-vec3(.0312*(vL.x<uF0.x?-1.:1.)*uF1.x,.0005,.0655))<.0155*uF1.z){vec3 q=(vL-uF0.xyz)/uF0.w;float s=q.x<0.?-1.:1.,es=uF1.z;vec3 d=normalize(q-vec3(.0312*s*uF1.x,.0005,.0655));vec2 gz=uFb.xy+vec2(-.02*s,0.);vec3 f=vec3(sin(gz.x)*cos(gz.y),-sin(gz.y),cos(gz.x)*cos(gz.y)),rt=normalize(vec3(f.z,0.,-f.x)),up=cross(f,rt);vec2 e=vec2(dot(d,rt),dot(d,up));float r=dot(d,f)>0.?length(e)*.0128:1.,a=atan(e.y,e.x),fb=vnoise(vec3(cos(a)*9.,sin(a)*9.,r*900.)),px=fwidth(length(e)*.0128)+1e-5;
  vec3 sc=vec3(.66,.6,.53)*(1.-vec3(.1,.34,.36)*smoothstep(.0065,.0125,length((q.xy-vec2(.0312*s*uF1.x,.0005))*vec2(1.,.8))));sc*=1.-.1*smoothstep(.6,.75,vnoise(q*vec3(900.,1700.,900.)));vec3 ir=uEye*(1.1+1.6*fb)*(.65+.9*smoothstep(.0024,.0052,r))*(1.-.5*e.y*2.);ir=mix(ir,uEye*.25,smoothstep(.0049,.0062,r));
  alb=mix(ir,sc,smoothstep(.0060-px,.0064+px,r));alb=mix(vec3(.004),alb,smoothstep(.0024-px,.0027+px,r));alb*=1.-.55*smoothstep(.0015,.0095,q.y-.0005);
  vec3 v=normalize(uCam.xyz-vW),hx=normalize(cross(vec3(0,1,0),v));float gl=dot(normalize(vN),normalize(v+hx*.2+vec3(0,.3,0)));float h=smoothstep(.987,.992,gl)*(r<.0085?1.:.4);alb=mix(alb,vec3(.95),h);em+=h*.05;ro=.1;}}
 if(id==1.&&uF0.w>0.&&uF2.z>.5){vec3 q=(vL-uF0.xyz)/uF0.w;float a=abs(q.x);if(q.z>.035&&a<.07&&abs(q.y)<.125){float my=-.0705*(.5+.5*uF1.y),ml=.0225*(1.-.05*uF1.w),mc=my-.0006,nn=vnoise(q*520.);
  float t=(a-.011)/.037,by=.0275+.0065*sin(sat(t)*2.4)-.004*t+.003*uF1.w,th=.0054*(1.-.28*uF1.w)*(1.-.6*sat(t))*uF2.y,st=vnoise(vec3((q.x*sign(q.x)*.6+q.y*1.0)*2600.,(q.y-a*.5)*420.,1.));float k=smoothstep(-.06,.03,t)*(1.-smoothstep(.9,1.05,t))*smoothstep(th*1.15,th*.55,abs(q.y-by)+(st-.5)*.0026);alb=mix(alb,uBrow*(.6+.7*st),k*.85);ro=mix(ro,.7,k);
  vec3 lq=q-vec3(.0312*sign(q.x)*uF1.x,.0005,.0655);if(length(lq)<.0162*uF1.z&&lq.z>0.){float le=abs(lq.y*.82-lq.z*.35+.0012),lw=mix(.0013,.0032,uF1.w);alb=mix(alb,vec3(.018,.012,.01),smoothstep(lw,lw*.5,le)*step(-.004,lq.y));}
  float ld=length(vec2(q.x/(ml*1.03),(q.y-mc)/((q.y>mc?.0088:.0102)*uF2.x))),mu=a/(ml*1.02),mv=max(1.-mu*mu,0.),px2=max(fwidth(q.y),.00018);
  float lc0=mc+.0010*cos(mu*4.4)*mv-.0003,top=.0086*uF2.x*pow(mv,.72)*(1.-.2*exp(-sq(a/.0030))+.05*exp(-sq((a-.0052)/.0026))),bot=.0104*uF2.x*pow(mv,.62),dy=q.y-lc0,edge=dy>0.?top-dy:bot+dy;
  float lk=smoothstep(-.0006-px2,.0014+px2,edge)*step(.066,q.z)*step(mu,1.);vec3 lc=uLip*(dy>0.?.74:.96)*(.86+.24*vnoise(vec3(q.x*1500.,q.y*160.,2.)));lc*=1.+.16*exp(-sq((dy+.0052*uF2.x)/.0022))*step(dy,0.);alb=mix(alb,lc,lk*.78);ro=mix(ro,.42,lk*.8);ao=mix(ao,ao*.8,lk*step(0.,dy));
  alb*=1.-.2*exp(-sq((q.y-mc+.0150*uF2.x)/.0026))*smoothstep(ml*.95,ml*.2,a)*step(.06,q.z); // the shade under the lower lip
  float o=uFb.w*(1.-smoothstep(ml*.6,ml*.95,a)),sh=smoothstep(.05,.2,o);
  {float hw=.00062*(.35+.65*sqrt(mv))+.0004*smoothstep(.75,.98,mu)*step(mu,1.06),ln=(1.-smoothstep(hw*.4,hw+px2*.9,abs(q.y-lc0)))*(1.-smoothstep(1.,1.07,mu))*step(.064,q.z);alb=mix(alb,uLip*.11,ln*.86*(1.-sh));ao=mix(ao,ao*.6,ln*(1.-sh));}
  float in1=1.-smoothstep(ml*.9,ml*1.0,a),v=(q.y-mc)/.0021,sl=sh*in1*step(.066,q.z)*smoothstep(1.15,.85,abs(v));if(sl>0.){float H=max(o*.0115,.0004);vec3 inn=mix(vec3(.05,.012,.011),vec3(.21,.055,.05),smoothstep(-.1,-.9,v));float fy=(1.-v)*.5*H,tw=abs(fract(q.x/.0058+.5)-.5);vec3 tth=vec3(.36,.31,.24)*(.72+.28*smoothstep(.0,.0016,fy))*(1.-.35*smoothstep(.43,.5,tw))*(1.-.5*smoothstep(ml*.35,ml*.8,a));inn=mix(inn,tth,step(.0006,fy)*smoothstep(.0058,.0052,fy)*smoothstep(.12,.3,o));alb=mix(alb,inn,sl*.96);ro=mix(ro,.35,sl);ao=mix(ao,min(ao,.55),sl);}
  if(uF2.z>1.){float bz=max(smoothstep(-.046,-.062,q.y+max(0.,.02-q.z)*.35-a*.16),smoothstep(-.047,-.053,q.y)*smoothstep(.027,.02,a)*step(.07,q.z))*smoothstep(1.05,1.3,ld)*smoothstep(-.125,-.112,q.y)*(.65+.5*vnoise(q*70.))*smoothstep(.035,.056,q.z);float s1=vnoise(vec3(q.x*1500.+q.y*300.,q.y*620.,q.z*1500.)),s2=vnoise(vec3(q.x*2300.,q.y*1000.+q.x*260.,q.z*2300.)+9.),hs=max(smoothstep(.57,.72,s1),smoothstep(.6,.74,s2)*.8);float fw2=smoothstep(.0012,.0003,fwidth(q.x)+fwidth(q.y));alb=mix(alb,uBrow*1.3+.004,(uF2.z-1.)*bz*mix(.34,hs*.82+.1,fw2));ro=mix(ro,.62,bz*.5);}
  // Lines that come with the look on it.
  float fw=max(uFa.y,0.)*exp(-sq((a-.0065)/.0016))*smoothstep(.012,.02,q.y)*smoothstep(.046,.034,q.y)+max(uFa.x,abs(min(uFa.y,0.)))*(.5+.5*sin(q.y*760.))*smoothstep(.045,.052,q.y)*smoothstep(.075,.066,q.y)*smoothstep(.04,.02,a)*.45;alb*=1.-.34*sat(fw);
  alb*=.95+.1*nn;}}
 if(uCh.w>.5&&vLN.z<-.35&&id!=1.&&id!=7.){vec2 u=(vL.xy-vec2(0.,1.33))/vec2(-.36,.40)+.5;if(all(greaterThan(u,vec2(0)))&&all(lessThan(u,vec2(1)))){vec4 t=texture(uAtlas,vec2(u.x*.25,.75+(1.-u.y)*.25));alb=mix(alb,vec3(.72,.62,.46),t.a*.85*smoothstep(.2,.45,vnoise(vL*30.)+.25));}}
 alb*=uCh2.rgb;float gr=vnoise(vL*7.)*vnoise(vL*23.);alb*=mix(1.,.55,uCh.z*smoothstep(.15,.5,gr+(.5-vL.y*.4)));
 float wet=uCh.y;if(wet>0.&&vd_open()>.5){alb*=mix(1.,.62,wet*(id==1.?.2:1.));ro=mix(ro,id==1.?.4:id==2.?max(ro*.8,.56):max(ro*.5,.24),wet*.8);}
 float rim=pow(1.-abs(dot(N,normalize(uCam.xyz-vW))),2.);alb=mix(alb,vec3(.9,.8,.7),uCh.x*(.12+rim*.6));put(alb,ao,N,ro,me,em+uCh.x*(.04+rim*.9),id,par,vCur,vPrv,1.);}`.replace('void main(){vec3 N=normalize(vN);if(!gl', 'float vd_open(){return open(vW+vec3(0.,.4,0.));}\nvoid main(){vec3 N=normalize(vN);if(!gl');

// ---------- screen-space ----------
const GIN = `uniform sampler2D uG0,uG1,uG2,uD;in vec2 vUV;`;
export const AO_FS = FRAME + LIB + WPOS + GIN + `layout(location=0)out vec2 o;uniform vec4 uCaps[48];uniform int uCN;
// Horizon-based visibility over two slices, plus analytic capsule occlusion for characters.
vec3 vp(vec2 u){float d=textureLod(uD,u,0.).r;vec4 p=vec4(u*2.-1.,d*2.-1.,1.);float z=linZ(d);return vec3(p.xy*z/vec2(uProj[0][0],uProj[1][1]),-z);}
float capAO(vec3 p,vec3 n,vec4 a,vec4 b){vec3 ab=b.xyz-a.xyz,pa=a.xyz-p;float t=sat(-dot(pa,ab)/max(dot(ab,ab),1e-4));vec3 v=pa+ab*t;float l=length(v),r=a.w;if(l>r*7.)return 1.;float c=dot(n,v/l),k=r/max(l,r);return 1.-sat(c*.7+.3)*k*k*.95*step(r*.6,l+.001);}
void main(){float d=textureLod(uD,vUV,0.).r;if(d>=1.){o=vec2(1);return;}vec3 P=vp(vUV),wn=octDec(textureLod(uG1,vUV,0.).xy),N=mat3(uView)*wn;float R=.9;float pr=min(R*uProj[1][1]*.5/-P.z,.22);float nz=ign(gl_FragCoord.xy,FRAMEN),nz2=fract(nz*7.31+.37);float occ=0.;vec3 V=normalize(-P);
 for(int s=0;s<2;s++){float a=(float(s)+nz)*PI*.5;vec2 dir=vec2(cos(a),sin(a))*vec2(uRes.y/uRes.x,1.);for(int g=0;g<2;g++){float hz=.08;vec2 sd=g==0?dir:-dir;for(int i=0;i<4;i++){float t=(float(i)+.3+nz2)/4.;vec3 q=vp(vUV+sd*pr*t*t)-P;float l=length(q);float c=dot(q/max(l,1e-4),N);float f=sat(1.-l*l/(R*R));hz=max(hz,mix(hz,c,f));}occ+=hz-.08;}}
 float ao=sat(1.-occ*.42);vec3 wp=worldPos(vUV,d);float ca=1.;for(int i=0;i<uCN;i++)ca*=capAO(wp,wn,uCaps[i*2],uCaps[i*2+1]);o=vec2(ao*ao*.5+ao*.5,ca);}`;
export const AOBLUR_FS = FRAME + LIB + WPOS + `uniform sampler2D uT,uD;uniform vec2 uDir;in vec2 vUV;out vec2 o;void main(){float z=linZ(textureLod(uD,vUV,0.).r);vec2 s=vec2(0);float w=0.;for(int i=-3;i<=3;i++){vec2 u=vUV+uDir*float(i);float zz=linZ(textureLod(uD,u,0.).r);float k=exp(-float(i*i)*.15-abs(zz-z)*8./max(z*.2,.3));s+=textureLod(uT,u,0.).rg*k;w+=k;}o=s/w;}`;

export const SSR_FS = FRAME + LIB + WPOS + SKY + VOLUME + PROBES + GIN + `uniform sampler2D uPrev;out vec4 o;
void main(){float d=textureLod(uD,vUV,0.).r;if(d>=1.){o=vec4(0);return;}vec4 g1=textureLod(uG1,vUV,0.);float r=g1.z;vec3 P=worldPos(vUV,d),N=octDec(g1.xy),V=normalize(uCam.xyz-P);
 vec3 R;if(r<.62){float a=r*r;vec2 e=vec2(ign(gl_FragCoord.xy,FRAMEN),ign(gl_FragCoord.yx+37.,FRAMEN));e.y*=.75;float ph=e.x*6.2831,ct=sqrt((1.-e.y)/(1.+(a*a-1.)*e.y)),st=sqrt(max(0.,1.-ct*ct));vec3 H=basis(N)*vec3(cos(ph)*st,sin(ph)*st,ct);R=reflect(-V,H);if(dot(R,N)<.02)R=reflect(-V,N);}
 else{R=reflect(-V,N);o=vec4(giAt(P+N*uProbe.w*.4,normalize(mix(R,N,r*r))),1.);return;}
 // 1: screen trace
 vec4 c0=uVP*vec4(P+N*.02,1.);float tl=min(28.,abs((uView*vec4(P,1.)).z)*1.2+4.);vec4 c1=uVP*vec4(P+N*.02+R*tl,1.);if(c1.w<.1){float k=(c0.w-.1)/max(c0.w-c1.w,1e-4);c1=mix(c0,c1,k*.98);}
 vec3 s0=vec3(c0.xy/c0.w,1./c0.w),s1=vec3(c1.xy/c1.w,1./c1.w);s0.xy=s0.xy*.5+.5;s1.xy=s1.xy*.5+.5;float j=ign(gl_FragCoord.xy+11.,FRAMEN);bool hit=false;vec2 hu=vec2(0);float pt=0.;
 const int S=22;for(int i=1;i<=S;i++){float t=(float(i)-1.+j)/float(S);t=t*t*.6+t*.4;vec3 q=mix(s0,s1,t);if(any(lessThan(q.xy,vec2(0)))||any(greaterThan(q.xy,vec2(1))))break;float z=1./q.z,sz=linZ(textureLod(uD,q.xy,0.).r);float th=max(.25,z*.05)+abs(z-1./mix(s0,s1,pt).z);if(z>sz+.02&&z<sz+th){float a=pt,b=t;for(int k=0;k<4;k++){float m=(a+b)*.5;vec3 w=mix(s0,s1,m);if(1./w.z>linZ(textureLod(uD,w.xy,0.).r)+.01)b=m;else a=m;}hu=mix(s0,s1,b).xy;hit=true;break;}pt=t;}
 vec3 col;float conf=0.;if(hit){vec3 hp=worldPos(hu,textureLod(uD,hu,0.).r);vec4 pc=uPrevVP*vec4(hp,1.);vec2 pu=pc.xy/pc.w*.5+.5;vec2 e=smoothstep(vec2(0),vec2(.06),pu)*smoothstep(vec2(1),vec2(.94),pu);conf=e.x*e.y;col=min(textureLod(uPrev,pu,0.).rgb,vec3(12.));}
 // 2: distance-field trace into lit voxels, 3: sky
 vec3 fb=vec3(0);if(conf<.99){bool left;vec3 q=P+N*uVol.w*1.5;float t=sdfTrace(q,R,uVol.w*.5,60.,26,left);if(t>=0.)fb=radAt(q+R*t);else{fb=skyFull(R);if(uMisc.x>.5&&uMisc.x<1.5&&uVol.w<.3)fb=giAt(P,R);else fb*=mix(.35,1.,smoothstep(0.,.3,R.y));}}
 o=vec4(mix(fb,col,conf),1.);}`;
export const TEMPORAL_FS = FRAME + LIB + WPOS + `uniform sampler2D uT,uH,uV,uD;uniform float uK;in vec2 vUV;out vec4 o;void main(){vec2 px=1./vec2(textureSize(uT,0));vec4 c=textureLod(uT,vUV,0.);vec4 m1=c,m2=c*c;for(int i=0;i<4;i++){vec2 k=vec2(i<2?float(i)*2.-1.:0.,i<2?0.:float(i)*2.-5.);vec4 s=textureLod(uT,vUV+k*px*1.5,0.);m1+=s;m2+=s*s;}m1/=5.;m2=sqrt(max(m2/5.-m1*m1,0.));vec2 v=textureLod(uV,vUV,0.).rg;if(textureLod(uD,vUV,0.).r>=1.)v=vec2(0);vec2 u=vUV-v;vec4 h=textureLod(uH,u,0.);bool off=any(lessThan(u,vec2(0)))||any(greaterThan(u,vec2(1)));h=clamp(h,m1-m2*1.6,m1+m2*1.6);o=off||any(isnan(h))?c:mix(h,c,uK);}`;

export const LIGHT_FS = FRAME + LIB + WPOS + SKY + VOLUME + PROBES + BRDF + SHADOWS + GIN + `uniform sampler2D uTop;float open(vec3 p){vec3 u=volUVW(p);if(!inVol(u))return 1.;ivec2 q=ivec2(u.xz*uVolN.xz);return texelFetch(uTop,q,0).r<p.y+uVol.w*1.2?1.:0.;}
uniform sampler2D uAO,uRef;out vec4 o;
void main(){float d=textureLod(uD,vUV,0.).r;vec3 P=worldPos(vUV,d);vec3 vd=normalize(P-uCam.xyz);if(d>=1.){o=vec4(skyFull(vd),1.);return;}
 vec4 a=textureLod(uG0,vUV,0.),b=textureLod(uG1,vUV,0.),c=textureLod(uG2,vUV,0.);Surf s;s.p=P;s.n=octDec(b.xy);s.v=-vd;s.alb=a.rgb*a.rgb;s.rough=b.z;s.metal=b.w;s.ao=a.a;s.id=int(c.g*16.);s.par=c.b;float em=c.r*c.r*32.;
 vec2 ao=textureLod(uAO,vUV,0.).rg;float occ=min(ao.x,s.ao)*ao.y;float vz=linZ(d);
 float sh=csm(P,s.n,vz,ign(gl_FragCoord.xy,FRAMEN));if(vz>uSplit.z*.85){float f=sdfShadow(P+s.n*uVol.w,uSunDir.xyz,40.,9.,16);sh=mix(sh,f,smoothstep(uSplit.z*.85,uSplit.z,vz));}
 vec3 col=bsdf(s,uSunDir.xyz,uSunCol.rgb,sh*mix(1.,ao.y,.5));
 float nv=max(dot(s.n,s.v),1e-3);vec3 f0=mix(vec3(.04),s.alb,s.metal);vec3 gp=P+s.n*uProbe.w*.45+s.v*uProbe.w*.2;vec3 ir=giAt(gp,s.n);vec3 dif=s.alb*(1.-s.metal);
 vec3 mb=max(vec3(occ),((occ*(2.04*s.alb-.33)+(-4.79*s.alb+.64))*occ+(2.76*s.alb+.69))*occ);vec3 amb=dif*ir*mb;
 if(s.id==3){amb+=dif*giAt(gp,-s.n)*s.par*.6;}if(s.id==1){amb+=dif*vec3(.25,.07,.04)*ir;}if(s.id==2){amb+=s.alb*ir*pow(1.-nv,3.)*.35*occ;}
 if(s.id==1||s.id==7||(s.par>.4&&(s.id==0||s.id==2))){float k=pow(1.-nv,2.5);amb+=giAt(gp,normalize(s.n*.6-s.v*.8))*(s.alb*.8+(s.id==7?.006:.05))*k*occ*1.5;amb+=min(uSkyB.rgb,vec3(.22))*(s.alb*1.4+(s.id==7?.015:.1))*pow(1.-nv,3.)*occ*(.55+.45*s.n.y)*3.*open(gp+vec3(0.,.5,0.));}
 vec3 rf=textureLod(uRef,vUV,0.).rgb;vec2 ab=envAB(s.rough,nv);float so=sat(pow(nv+occ,exp2(-16.*s.rough-1.))-1.+occ);vec3 spec=rf*(f0*ab.x+ab.y)*so*(1.+f0*(1./max(ab.x+ab.y,.1)-1.));
 if(s.id==4){float fc=(.04+.96*pow(1.-nv,5.))*s.par;spec+=rf*fc*.6;}
 if(s.id==5){float fr=.02+.98*pow(1.-nv,5.);amb=dif*ir*.9;spec=rf*fr;}
 if(s.id==2||s.id==7)spec*=.35;
 o=vec4(col+amb+spec+s.alb*em,1.);}`;

// Local lights: one screen-space quad per light, distance-field soft shadows, optional spot cone.
export const LVOL_VS = FRAME + `uniform vec4 uLP[64];uniform vec4 uLC[64];uniform vec4 uLD[64];flat out int vI;out vec2 vUV;
void main(){int i=gl_InstanceID;vI=i;vec2 q=vec2[6](vec2(-1,-1),vec2(1,-1),vec2(1,1),vec2(-1,-1),vec2(1,1),vec2(-1,1))[gl_VertexID];vec4 c=uView*vec4(uLP[i].xyz,1.);float r=uLP[i].w;vec2 mn=vec2(-1),mx=vec2(1);
 if(-c.z>r+.1){mn=vec2(9.);mx=vec2(-9.);for(int k=0;k<8;k++){vec3 o=vec3(k&1,(k>>1)&1,k>>2)*2.-1.;vec4 p=uProj*vec4(c.xyz+o*r,1.);p.xy/=p.w;mn=min(mn,p.xy);mx=max(mx,p.xy);}mn=clamp(mn,-1.,1.);mx=clamp(mx,-1.,1.);}else if(-c.z<-r){mn=mx=vec2(0);}
 vec2 p=mix(mn,mx,q*.5+.5);vUV=p*.5+.5;gl_Position=vec4(p,0.,1.);}`;
export const LVOL_FS = FRAME + LIB + WPOS + VOLUME + BRDF + GIN + `uniform vec4 uLP[64];uniform vec4 uLC[64];uniform vec4 uLD[64];uniform sampler2D uAO;flat in int vI;out vec4 o;
void main(){float d=textureLod(uD,vUV,0.).r;if(d>=1.)discard;vec3 P=worldPos(vUV,d);vec4 L=uLP[vI],C=uLC[vI],D=uLD[vI];vec3 v=L.xyz-P;float r=length(v);if(r>L.w)discard;v/=max(r,.01);float at=sq(sat(1.-sq(sq(r/L.w))))/(r*r+.06);if(D.w>-1.){at*=smoothstep(D.w,mix(D.w,1.,.45),dot(-v,D.xyz));}if(at<1e-4)discard;
 vec4 a=textureLod(uG0,vUV,0.),b=textureLod(uG1,vUV,0.),c=textureLod(uG2,vUV,0.);Surf s;s.p=P;s.n=octDec(b.xy);s.v=normalize(uCam.xyz-P);s.alb=a.rgb*a.rgb;s.rough=b.z;s.metal=b.w;s.ao=a.a;s.id=int(c.g*16.);s.par=c.b;
 if(s.id!=1&&s.id!=3&&dot(s.n,v)<=0.)discard;float sh=1.;if(C.w>.5)sh=sdfShadow(P+s.n*uVol.w*.8,v,r-.35,5.,12);vec2 ao=textureLod(uAO,vUV,0.).rg;o=vec4(bsdf(s,v,C.rgb*at,sh*mix(1.,ao.x*ao.y,.6)),0.);}`;

export const FOG_FS = FRAME + LIB + WPOS + SKY + PROBES + SHADOWS + `uniform sampler2D uD;uniform vec4 uLP[16];uniform vec4 uLC[16];uniform vec4 uLD[16];uniform int uLN;in vec2 vUV;out vec4 o;
float hg(float c,float g){float k=1.+g*g-2.*g*c;return (1.-g*g)/(4.*PI*k*sqrt(k));}
void main(){float d=textureLod(uD,vUV,0.).r;vec3 P=worldPos(vUV,d),ro=uCam.xyz,rd=P-ro;float T=min(length(rd),d>=1.?140.:200.);rd=normalize(rd);const int N=FSTEPS;float j=ign(gl_FragCoord.xy,FRAMEN);float tr=1.;vec3 L=vec3(0);float pt=0.;float ph=hg(dot(rd,uSunDir.xyz),uFog.w);
 for(int i=0;i<N;i++){float f=(float(i)+j)/float(N);float t=T*f*f;float dt=t-pt+1e-3;pt=t;vec3 p=ro+rd*t;float n=.65+.7*vnoise(p*.13+vec3(TIME*.12,TIME*-.03,0.));float den=uFog.x*exp(-max(p.y-uFog.z,0.)*uFog.y)*n;if(den<1e-5)continue;vec4 s=uShadow[t<uSplit.x?0:t<uSplit.y?1:2]*vec4(p,1.);vec3 u=s.xyz*.5+.5;float v=t<uSplit.z?texture(uSM,vec4(u.xy,float(t<uSplit.x?0:t<uSplit.y?1:2),u.z-.001)):.7;
  vec3 S=uSunCol.rgb*v*ph*1.6+giAt(p,vec3(0,1,0))*.28*uFogCol.rgb+uFogCol.rgb*uFogCol.a;for(int k=0;k<uLN;k++){vec3 q=uLP[k].xyz-p;float r=length(q);if(r>uLP[k].w)continue;float at=sq(sat(1.-sq(sq(r/uLP[k].w))))/(r*r+.4);if(uLD[k].w>-1.)at*=smoothstep(uLD[k].w,mix(uLD[k].w,1.,.45),dot(-q/r,uLD[k].xyz));S+=uLC[k].rgb*at*.11;}
  float a=exp(-den*dt);L+=tr*(1.-a)*S;tr*=a;}
 o=vec4(L,tr);}`;

// Composite: fog, brush-ink contours from depth/normal discontinuities, hatch in shadow.
export const COMP_FS = FRAME + LIB + WPOS + GIN + `uniform sampler2D uHDR,uFogT,uE;out vec4 o;
vec4 gn(vec2 u){return vec4(octDec(textureLod(uG1,u,0.).xy),linZ(textureLod(uD,u,0.).r));}
float inkAt(vec2 uv,float w){vec2 e=uRes.zw*w;vec4 c=gn(uv),l=gn(uv-vec2(e.x,0)),r=gn(uv+vec2(e.x,0)),t=gn(uv+vec2(0,e.y)),b=gn(uv-vec2(0,e.y));float dz=abs(l.w+r.w-2.*c.w)+abs(t.w+b.w-2.*c.w);float gz=abs(dot(c.xyz,normalize(uCam.xyz-worldPos(uv,textureLod(uD,uv,0.).r))));float de=smoothstep(.025,.09,dz/c.w*(.25+gz));vec4 q=vec4(dot(c.xyz,l.xyz),dot(c.xyz,r.xyz),dot(c.xyz,t.xyz),dot(c.xyz,b.xyz));float ne=smoothstep(.45,1.3,dot(1.-q,vec4(1.)));return max(de,ne*.75*(1.-smoothstep(12.,45.,c.w)));}
void main(){vec3 c=textureLod(uHDR,vUV,0.).rgb;float d=textureLod(uD,vUV,0.).r;vec3 P=worldPos(vUV,d);float z=linZ(d);
 if(d<1.&&uDim.w>0.){float w=1.+.7*vnoise(P*3.)*step(z,30.);float k=inkAt(vUV,w*uRes.y/1000.+.35)*(1.-smoothstep(25.,90.,z));
  if(uDim.z>.01){vec2 of=vec2(cos(uDim.y),sin(uDim.y)*.4)*uDim.z*.03;k=max(k,inkAt(vUV+of,w)*.7*sat(uDim.z*2.));}
  float l=lum(c);if(floor(textureLod(uG2,vUV,0.).g*16.)==7.)k*=mix(.8,.22,smoothstep(.15,.5,texture(uG0,vUV).g));c*=1.-k*uDim.w*.88;
  if(uMisc.w>0.&&z<40.){vec3 n=octDec(textureLod(uG1,vUV,0.).xy);vec3 an=abs(n);vec2 q=an.y>.6?P.xz:an.x>an.z?P.zy:P.xy;float hs=sin((q.x+q.y+vnoise(vec3(q*2.,1.))*.12)*120.);float id=floor(textureLod(uG2,vUV,0.).g*16.);float dark=(1.-smoothstep(.0,.03,l*.19/pow(max(texelFetch(uE,ivec2(0),0).r,.012),.72)))*(id==1.||id==7.||id==4.?0.:1.);float ln=smoothstep(.2,.7,hs)*dark*(1.-smoothstep(10.,28.,z));c*=1.-ln*uMisc.w;}}
 vec4 f=textureLod(uFogT,vUV,0.);c=c*f.a+f.rgb;o=vec4(max(c,0.),1.);}`;

export const TAA_FS = FRAME + LIB + WPOS + `uniform sampler2D uT,uH,uV,uD;in vec2 vUV;out vec4 o;
vec3 yc(vec3 c){return vec3(dot(c,vec3(.25,.5,.25)),dot(c,vec3(.5,0,-.5)),dot(c,vec3(-.25,.5,-.25)));}vec3 rg(vec3 c){float t=c.x-c.z;return vec3(t+c.y,c.x+c.z,t-c.y);}
vec3 tm(vec3 c){return c/(1.+max(c.r,max(c.g,c.b)));}vec3 it(vec3 c){return c/max(1.-max(c.r,max(c.g,c.b)),.002);}
vec3 bic(vec2 u){vec2 s=uRes.xy,p=u*s,c=floor(p-.5)+.5,f=p-c;vec2 w0=f*(-.5+f*(1.-.5*f)),w1=1.+f*f*(-2.5+1.5*f),w2=f*(.5+f*(2.-1.5*f)),w3=f*f*(-.5+.5*f),w12=w1+w2;vec2 a=(c-1.)/s,b=(c+w2/w12)/s,d=(c+2.)/s;vec4 r=vec4(0);
 r+=vec4(textureLod(uH,vec2(b.x,a.y),0.).rgb,1.)*w12.x*w0.y;r+=vec4(textureLod(uH,vec2(a.x,b.y),0.).rgb,1.)*w0.x*w12.y;r+=vec4(textureLod(uH,b,0.).rgb,1.)*w12.x*w12.y;r+=vec4(textureLod(uH,vec2(d.x,b.y),0.).rgb,1.)*w3.x*w12.y;r+=vec4(textureLod(uH,vec2(b.x,d.y),0.).rgb,1.)*w12.x*w3.y;return max(r.rgb/r.a,0.);}
void main(){vec2 px=uRes.zw;float bd=1.;vec2 bo=vec2(0);for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){float d=textureLod(uD,vUV+vec2(x,y)*px,0.).r;if(d<bd){bd=d;bo=vec2(x,y);}}
 vec2 v;if(bd>=1.){vec3 P=worldPos(vUV,1.);vec4 p=uPrevVP*vec4(P,1.);v=vUV-uJit.xy*.5-(p.xy/p.w*.5+.5-uJit.zw*.5);}else v=textureLod(uV,vUV+bo*px,0.).rg;
 vec3 c=yc(tm(textureLod(uT,vUV,0.).rgb)),m=c,s=c*c,mn=c,mx=c;for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){if(x==0&&y==0)continue;vec3 k=yc(tm(textureLod(uT,vUV+vec2(x,y)*px,0.).rgb));m+=k;s+=k*k;mn=min(mn,k);mx=max(mx,k);}m/=9.;s=sqrt(max(s/9.-m*m,0.));mn=max(mn,m-s*1.25);mx=min(mx,m+s*1.25);
 vec2 u=vUV-v;if(any(lessThan(u,vec2(0)))||any(greaterThan(u,vec2(1)))||uJit.w==9.){o=vec4(it(rg(c)),1.);return;}vec3 h=yc(tm(bic(u)));vec3 q=h-m,e=max(s*1.25,1e-4);h=clamp(h,mn,mx);float sp=length(v*uRes.xy);float a=mix(.07,.2,sat(sp*.03));o=vec4(max(it(rg(mix(h,c,a))),0.),1.);if(any(isnan(o)))o=vec4(it(rg(c)),1.);}`;

export const DOWN_FS = LIB + `uniform sampler2D uT;uniform vec4 uP;in vec2 vUV;out vec4 o;void main(){vec2 p=1./vec2(textureSize(uT,0));vec3 c=textureLod(uT,vUV,0.).rgb*4.;for(int i=0;i<4;i++)c+=textureLod(uT,vUV+(vec2(i&1,i>>1)*2.-1.)*p,0.).rgb;c/=8.;if(uP.x>0.){float l=max(c.r,max(c.g,c.b));c=min(c,vec3(30.));c*=max(l-uP.x,0.)/max(l,1e-4);}o=vec4(c,1.);}`;
export const UP_FS = `uniform sampler2D uT;uniform vec4 uP;in vec2 vUV;out vec4 o;void main(){vec2 p=1./vec2(textureSize(uT,0))*1.;vec3 c=vec3(0);for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++)c+=textureLod(uT,vUV+vec2(x,y)*p,0.).rgb*float((2-abs(x))*(2-abs(y)));o=vec4(c/16.*uP.x,1.);}`;
// r: what the eye settles on. g, b: the dark end and the light end of the picture, which is where the ink and the paper go.
export const LUM_FS = LIB + `uniform sampler2D uT,uH;uniform vec4 uP;out vec4 o;void main(){float s=0.,w=0.,q=0.,mn=1e3,mx=-1e3;for(int y=0;y<12;y++)for(int x=0;x<16;x++){vec2 u=(vec2(x,y)+.5)/vec2(16,12);float k=1.-.6*length(u-.5),l=log2(max(lum(textureLod(uT,u,0.).rgb),1e-4));s+=l*k;q+=l*l*k;w+=k;mn=min(mn,l);mx=max(mx,l);}s/=w;float d=sqrt(max(q/w-s*s,0.));vec3 t=exp2(vec3(s,max(mn,s-1.75*d),min(mx,s+2.1*d))),h=texelFetch(uH,ivec2(0),0).rgb;o=vec4(uP.y>.5||h.r<=0.||isnan(h.r)?t:mix(h,t,uP.x),1.);}`;
// Depth of field gather + motion blur in one half-cost pass, enabled only when needed.
export const LENS_FS = FRAME + LIB + WPOS + `uniform sampler2D uT,uD,uV;uniform vec4 uP;in vec2 vUV;out vec4 o; // uP: focus dist, aperture, motion amount, max coc
float coc(vec2 u){float z=linZ(textureLod(uD,u,0.).r);return clamp(abs(1./uP.x-1./z)*uP.y*.07-.0018,0.,uP.w);}
void main(){vec3 c=textureLod(uT,vUV,0.).rgb;float r=uP.y>0.?coc(vUV):0.;float j=ign(gl_FragCoord.xy,FRAMEN);if(uP.y>0.){vec3 s=c;float w=1.;for(int i=0;i<20;i++){float a=float(i)*2.39996+j*6.28,k=sqrt((float(i)+.5)/20.)*uP.w;vec2 u=vUV+vec2(cos(a)*uRes.y/uRes.x,sin(a))*k;float q=coc(u);float m=smoothstep(k-.002,k+.002,max(q,min(r,q+r*.5)));s+=textureLod(uT,u,0.).rgb*m;w+=m;}c=s/w;}
 if(uP.z>0.){vec2 v=textureLod(uV,vUV,0.).rg*uP.z;float l=length(v*uRes.xy);if(l>1.5){v*=min(1.,40./l);vec3 s=c;for(int i=1;i<7;i++)s+=textureLod(uT,vUV+v*((float(i)+j)/7.-.5),0.).rgb;c=s/7.;}}o=vec4(c,1.);}`;
export const FINAL_FS = FRAME + LIB + `uniform sampler2D uT,uB,uE;uniform vec4 uP,uGrade,uFx,uPr;uniform float uRed;in vec2 vUV;out vec4 o; // uRed: everything but red drains away; uP: exposure key, sat, contrast, vignette; uFx: hurt, flash, slow, letterbox; uGrade: tint rgb, warm shadows
vec3 agx(vec3 v){const mat3 M=mat3(.842479062253094,.0423282422610123,.0423756549057051,.0784335999999992,.878468636469772,.0784336,.0792237451477643,.0791661274605434,.879142973793104);v=M*v;v=clamp(log2(max(v,1e-10)),-12.47393,4.026069);v=(v+12.47393)/16.5;vec3 x=v,x2=x*x,x4=x2*x2;v=15.5*x4*x2-40.14*x4*x+31.96*x4-6.868*x2*x+.4298*x2+.1191*x-.00232;
 v=pow(max(v,0.),vec3(1.1));float l=lum(v);v=l+1.12*(v-l);const mat3 I=mat3(1.19687900512017,-.0528968517574562,-.0529716355144438,-.0980208811401368,1.15190312990417,-.0980434501171241,-.0990297440797205,-.0989611768448433,1.15107367264116);return sat(I*v);}
vec3 samp(vec2 u){vec2 p=uRes.zw;vec3 c=textureLod(uT,u,0.).rgb,a=textureLod(uT,u+vec2(p.x,0),0.).rgb,b=textureLod(uT,u-vec2(p.x,0),0.).rgb,d=textureLod(uT,u+vec2(0,p.y),0.).rgb,e=textureLod(uT,u-vec2(0,p.y),0.).rgb;vec3 mn=min(c,min(min(a,b),min(d,e))),mx=max(c,max(max(a,b),max(d,e)));vec3 w=sqrt(sat(min(mn,2.-mx)/max(mx,1e-4)))*-.13;w=vec3(w.g);return max((c+(a+b+d+e)*w)/(1.+4.*w),0.);}
void main(){vec2 u=vUV,q=u-.5;vec3 c;float ca=uDim.x*.004+uFx.x*.004+uFx.z*.0025;if(ca>.0002){float k=dot(q,q)*4.;c=vec3(textureLod(uT,u+q*ca*k,0.).r,textureLod(uT,u,0.).g,textureLod(uT,u-q*ca*k,0.).b);}else c=samp(u);
 if(uDim.z>.01){vec2 of=vec2(cos(uDim.y),sin(uDim.y)*.4)*uDim.z*.03;vec3 g=textureLod(uT,u+of,0.).rgb;c=mix(c,g,.32*sat(uDim.z*1.5));}
 vec3 b=textureLod(uB,u,0.).rgb;c=mix(c,b,.055)+b*.05;vec3 E3=texelFetch(uE,ivec2(0),0).rgb;float ex=uP.x/pow(max(E3.r,.012),.72)*exp2(uMisc.y);c*=ex;
 c*=1.-uP.w*smoothstep(.3,1.1,length(q*vec2(1.15,1.))*1.35);c=agx(c);float l=lum(c);c=mix(vec3(l),c,uP.y);c=mix(c,c*c*(3.-2.*c),uP.z);c=mix(c*uGrade.rgb,c,smoothstep(.0,.75,l));
 if(uPr.x>0.){ // Print. uPr: how much, splash panel, size of a dot in pixels. Fog eats the blacks; this puts them back, and gives every shadow an edge.
  float lo=min(.2,lum(agx(vec3(E3.g*ex))))*.8,hi=max(lum(agx(vec3(E3.b*ex))),lo+.42),st=min(1.6,.96/(hi-lo));vec3 k=max(c-lo,0.)*st;k*=pow(max(lum(k),.02),-.2)*.96;c=mix(c,k,sat(uPr.x));float m=max(lum(c),1e-4);
  float n6=m*6.,f=fract(n6),hd=mix(.3,.06,uPr.y),q=(floor(n6)+smoothstep(.5-hd,.5+hd,f))/6.,t=mix(m,q,min(.85,uPr.x*.34+uPr.y*.4));
  vec2 r=mat2(.7071,-.7071,.7071,.7071)*gl_FragCoord.xy/uPr.z*6.2832;float dt=(cos(r.x)+cos(r.y))*.25+.5;t*=1.-(uPr.x*.1+uPr.y*.2)*sat((dt-.3-t*.55)*4.)*smoothstep(.06,.14,t)*smoothstep(.62,.4,t);t*=mix(1.,smoothstep(.0,.07,t),.3*uPr.x);
  c*=t/m;float L=lum(c);float ch=(max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b)))/max(L,.02);c=max(mix(vec3(L),c,mix(1.04,.72,smoothstep(.9,2.6,ch)*uPr.x)+.1*uPr.y),0.);c=mix(c,c*vec3(.985,.965,.91)+vec3(.012,.01,.014),uPr.x*.55+uPr.y*.4);l=L;}
 c=mix(c,vec3(l)*vec3(1.04,.98,.9),uFx.z*.35);c=mix(c,vec3(.42,.06,.05),uFx.x*smoothstep(.25,.85,length(q))*.8);c=mix(c,vec3(.94,.9,.8),uFx.y);
 if(uRed>.003){float m=lum(c),S=(c.r-max(c.g,c.b))/max(c.r,.05),R=max(smoothstep(.56,.74,S),.3*smoothstep(.34,.56,S))*smoothstep(.04,.12,c.r);vec3 k=vec3(smoothstep(.03,.62,m*1.25));k=mix(k,vec3(floor(k.r*5.+.5)/5.),.45);k*=1.-smoothstep(.35,1.05,length(q)*1.5)*.5;c=mix(c,mix(k*vec3(1.,.97,.93),vec3(c.r*1.5+.06,c.g*.35,c.b*.3),R),uRed);}
 float g=hash12(gl_FragCoord.xy+mod(FRAMEN,97.)*3.1)-.5;c+=g*.028*(1.-l*.6);o=vec4(pow(sat(c),vec3(1./1.0)),1.);if(uFx.w>0.){float e=uFx.w*.105;if(u.y<e||u.y>1.-e)o.rgb=vec3(.03,.028,.027);}}`;

// ---------- forward ----------
export const RAIN_VS = FRAME + LIB + VOLUME.replace('uniform sampler3D uRad;', '').replace(/vec3 radAt[^\n]*\n/, '') + `uniform sampler2D uTop;uniform vec4 uR;out float vA;out vec2 vQ;float h1(float n){return fract(sin(n*127.1)*43758.5453);}
void main(){float i=float(gl_InstanceID);vec3 b=vec3(26.,16.,26.);vec3 s=vec3(h1(i),h1(i+.31),h1(i+.77));float sp=.8+.4*h1(i+.9);vec3 p=s*b;p.y-=uR.x*9.*sp;p.xz+=uR.x*vec2(.9,.4);p=mod(p-uCam.xyz+b*.5,b)-b*.5+uCam.xyz;vec2 q=vec2[6](vec2(-1,0),vec2(1,0),vec2(1,1),vec2(-1,0),vec2(1,1),vec2(-1,1))[gl_VertexID];vQ=q;
 vec3 dn=normalize(vec3(.1,-1.,.044));vec3 sd=normalize(cross(dn,p-uCam.xyz));float ln=mix(.55,.05,uR.y);vec3 w=p-dn*ln*q.y+sd*q.x*.0045*(1.+length(p-uCam.xyz)*.12);vA=.5*smoothstep(1.4,4.,length(p-uCam.xyz));vec3 u=volUVW(p);if(inVol(u)){if(texelFetch(uTop,ivec2(u.xz*uVolN.xz),0).r>p.y)vA=0.;}if(vA==0.)w=vec3(0,-999,0);gl_Position=uVP*vec4(w,1.);}`;
export const RAIN_FS = FRAME + LIB + `in float vA;in vec2 vQ;out vec4 o;uniform vec4 uRC;void main(){float a=(1.-abs(vQ.x))*vA*(1.-vQ.y*.6);o=vec4(uRC.rgb*a*uRC.a,0.);}`;
// Particles: instanced billboards. inst0: pos,size  inst1: rgb,alpha  inst2: vel xyz, kind (0 soft, 1 streak, 2 ink splat, 3 ring)
export const PART_VS = FRAME + `layout(location=0)in vec4 a0;layout(location=1)in vec4 a1;layout(location=2)in vec4 a2;out vec2 vQ;out vec4 vC;flat out float vK;out float vZ;flat out float vS;
void main(){vec2 q=vec2[6](vec2(-1,-1),vec2(1,-1),vec2(1,1),vec2(-1,-1),vec2(1,1),vec2(-1,1))[gl_VertexID];vQ=q;vC=a1;vK=a2.w;vS=fract(a0.x*3.7+a0.z*1.3+a2.x);vec3 R=vec3(uView[0][0],uView[1][0],uView[2][0]),U=vec3(uView[0][1],uView[1][1],uView[2][1]);vec3 p=a0.xyz;if(a2.w>.5&&a2.w<1.5){vec3 d=a2.xyz;float l=length(d);d/=max(l,.01);vec3 s=normalize(cross(d,p-uCam.xyz));p+=d*q.y*a0.w*(1.+l*.35)+s*q.x*a0.w*.35;}else if(a2.w>2.5&&a2.w<3.5){p+=vec3(q.x,0.,q.y)*a0.w;}else{float a=vS*6.28+a2.x*.1;q=mat2(cos(a),sin(a),-sin(a),cos(a))*q;p+=(R*q.x+U*q.y)*a0.w;}vec4 v=uView*vec4(p,1.);vZ=-v.z;gl_Position=uVP*vec4(p,1.);}`;
export const PART_FS = FRAME + LIB + WPOS + `uniform sampler2D uD;in vec2 vQ;in vec4 vC;flat in float vK;in float vZ;flat in float vS;out vec4 o;void main(){float r=length(vQ);float a;vec3 c=vC.rgb;if(vK<.5){float n=vnoise(vec3(vQ*2.2+vS*20.,vS*9.+TIME*.2));a=smoothstep(1.,.1,r+n*.45)*vC.a;}else if(vK<1.5){a=smoothstep(1.,0.,abs(vQ.x))*smoothstep(1.,.2,abs(vQ.y))*vC.a;}else if(vK<2.5){float n=vnoise(vec3(normalize(vQ+1e-4)*3.,vS*40.));a=step(r,.35+n*.6)*vC.a;}else if(vK>3.5){float an=atan(vQ.y,vQ.x)*(vK>4.5?1.2732:1.7507)+(vK>4.5?0.:vS*9.),sp=abs(fract(an)-.5)*2.,h=fract(sin(floor(an)*12.99+vS*78.)*43758.5);if(vK>4.5)h=.75;float e=mix(vK>4.5?.42:.34,.66+h*.32,pow(sp,1.5));a=step(r,e)*vC.a;c=mix(c,vec3(.015,.013,.012),step(e-.11,r));}else{a=smoothstep(.075,.035,abs(r-.9))*vC.a;}
 float d=linZ(texelFetch(uD,ivec2(gl_FragCoord.xy),0).r);float sf=sat((d-vZ)*(vK<.5?1.6:20.));if(d<vZ&&vK<2.5&&vK>.5)discard;a*=sf;if(a<.003)discard;o=vK>.5&&vK<1.5?vec4(c*a,0.):vec4(c*a,a);}`;
