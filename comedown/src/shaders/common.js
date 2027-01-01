export const FRAME = `
layout(std140) uniform Frame{
 mat4 uVP,uInvVP,uPrevVP,uView,uProj;mat4 uShadow[3];
 vec4 uCam,uSunDir,uSunCol,uRes,uVol,uVolN,uProbe,uProbeN,uFog,uFogCol,uSkyA,uSkyB,uSkyC,uWet,uDim,uSplit,uMisc,uJit;
};
#define TIME uCam.w
#define FRAMEN uSunDir.w
`;
// uVol: origin, voxel size. uVolN: dims, far-ambient scale. uProbe: C0 origin, spacing. uProbeN: dims, gi strength.
// uFog: density, falloff, base, g. uWet: wetness, rain, puddles, underwater. uDim: dimming, seed, doubling, ink. uMisc: skyMode, exposureBias, fovTan, hatch.
export const LIB = `
#define PI 3.14159265359
#define sat(x) clamp(x,0.,1.)
float sq(float x){return x*x;}
float lum(vec3 c){return dot(c,vec3(.2126,.7152,.0722));}
vec2 octWrap(vec2 v){return (1.-abs(v.yx))*vec2(v.x>=0.?1.:-1.,v.y>=0.?1.:-1.);}
vec2 octEnc(vec3 n){n/=abs(n.x)+abs(n.y)+abs(n.z);return n.z>=0.?n.xy:octWrap(n.xy);}
vec3 octDec(vec2 e){vec3 n=vec3(e,1.-abs(e.x)-abs(e.y));if(n.z<0.)n.xy=octWrap(n.xy);return normalize(n);}
float hash12(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float hash13(vec3 p){p=fract(p*.1031);p+=dot(p,p.zyx+31.32);return fract((p.x+p.y)*p.z);}
vec2 hash22(vec2 p){vec3 q=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));q+=dot(q,q.yzx+33.33);return fract((q.xx+q.yz)*q.zy);}
float ign(vec2 p,float f){p+=5.588238*mod(f,64.);return fract(52.9829189*fract(dot(p,vec2(.06711056,.00583715))));}
float vnoise(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(mix(hash13(i),hash13(i+vec3(1,0,0)),f.x),mix(hash13(i+vec3(0,1,0)),hash13(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(hash13(i+vec3(0,0,1)),hash13(i+vec3(1,0,1)),f.x),mix(hash13(i+vec3(0,1,1)),hash13(i+vec3(1,1,1)),f.x),f.y),f.z);}
mat3 basis(vec3 n){float s=n.z>=0.?1.:-1.;float a=-1./(s+n.z),b=n.x*n.y*a;return mat3(1.+s*n.x*n.x*a,s*b,-s*n.x,b,s+n.y*n.y*a,-n.y,n);}
`;
export const WPOS = `
vec3 worldPos(vec2 uv,float d){vec4 p=uInvVP*vec4(vec3(uv,d)*2.-1.,1.);return p.xyz/p.w;}
float linZ(float d){float a=uProj[2][2],b=uProj[3][2];return b/((d*2.-1.)+a);}
`;
export const SKY = `
// Radiance arriving from direction d. Mode 0: Providence storm. Mode 1: Bellwether overcast. Mode 2: Providence day.
float cloudN(vec2 p){float s=0.,a=.5;for(int i=0;i<4;i++){s+=a*vnoise(vec3(p,TIME*.02+float(i)*7.));p=mat2(1.6,1.2,-1.2,1.6)*p;a*=.5;}return s;}
vec3 skyBase(vec3 d){float h=sat(d.y);vec3 c=mix(uSkyB.rgb,uSkyA.rgb,pow(h,.45));c=mix(c,uSkyC.rgb,smoothstep(0.02,-.2,d.y));
 float s=sat(dot(d,uSunDir.xyz));c+=uSunCol.rgb*(pow(s,6.)*.05+pow(s,64.)*.12);return c;}
vec3 skyFull(vec3 d){vec3 c=skyBase(d);if(d.y>.01){vec2 p=d.xz/(d.y+.12)*1.3;float n=cloudN(p+TIME*.01),m=cloudN(p*2.3-TIME*.013+4.);
 float k=smoothstep(.35,.75,n*.75+m*.3);float edge=smoothstep(.3,.5,n)-smoothstep(.5,.75,n);
 vec3 dark=c*mix(.28,.8,step(.5,uMisc.x)*.6);c=mix(c,dark,k*sat(d.y*6.)*uSkyA.a);c+=uSkyB.rgb*edge*.35*sat(d.y*4.)*uSkyA.a;}
 return c;}
`;
export const VOLUME = `
uniform sampler3D uSdf;uniform sampler3D uRad;
#define BAND 10.
vec3 volUVW(vec3 p){return (p-uVol.xyz)/(uVolN.xyz*uVol.w);}
bool inVol(vec3 u){return all(greaterThan(u,vec3(.004)))&&all(lessThan(u,vec3(.996)));}
float sdfAt(vec3 p){vec3 u=volUVW(p);if(!inVol(u))return BAND*uVol.w;return (textureLod(uSdf,u.xzy,0.).r*2.-1.)*BAND*uVol.w;}
vec3 sdfN(vec3 p){float e=uVol.w*1.;return normalize(vec3(sdfAt(p+vec3(e,0,0))-sdfAt(p-vec3(e,0,0)),sdfAt(p+vec3(0,e,0))-sdfAt(p-vec3(0,e,0)),sdfAt(p+vec3(0,0,e))-sdfAt(p-vec3(0,0,e)))+1e-5);}
// Sphere trace. Returns hit distance or -1. tm caps length.
float sdfTrace(vec3 o,vec3 d,float t0,float tm,int n,out bool left){float t=t0;left=false;for(int i=0;i<n;i++){vec3 p=o+d*t;vec3 u=volUVW(p);if(!inVol(u)){left=true;return -1.;}
 float s=(textureLod(uSdf,u.xzy,0.).r*2.-1.)*BAND*uVol.w;if(s<uVol.w*.35)return t;t+=max(s*.95,uVol.w*.5);if(t>tm)return -1.;}return -1.;}
float sdfShadow(vec3 o,vec3 d,float tm,float k,int n){float t=uVol.w*1.2,r=1.;for(int i=0;i<n;i++){float s=sdfAt(o+d*t);r=min(r,(s+uVol.w*.1)*k/t);if(r<.02||t>tm)break;t+=clamp(s,uVol.w*.5,uVol.w*8.);if(t>tm)break;}return smoothstep(0.,1.,sat(r));}
vec3 radAt(vec3 p){vec4 r=textureLod(uRad,volUVW(p).xzy,0.);return r.a>.02?r.rgb/r.a:vec3(0);}
`;
export const PROBES = `
uniform sampler3D uShR;uniform sampler3D uShG;uniform sampler3D uShB;
// L1 SH irradiance (already divided by PI), with a geomerics-style non-linear reconstruction.
float shE(vec4 s,vec3 n){float r0=s.x;if(r0<=1e-6)return 0.;vec3 r1=s.yzw*.5;float l=length(r1);if(l<1e-6)return r0;float q=.5*(1.+dot(r1/l,n)),p=1.+2.*l/r0,a=(1.-l/r0)/(1.+l/r0);a=max(a,0.);return r0*(a+(1.-a)*(p+1.)*pow(q,p));}
vec3 farAmb(vec3 n){return (mix(uSkyC.rgb,mix(uSkyB.rgb,uSkyA.rgb,.5),n.y*.5+.5))*uVolN.w;}
vec3 giAt(vec3 p,vec3 n){vec3 u=(p-uProbe.xyz)/uProbe.w/uProbeN.xyz;vec3 e=abs(u-.5)*2.;float f=1.-smoothstep(.82,.98,max(e.x,max(e.y,e.z)));vec3 far=farAmb(n);if(f<=0.)return far;
 vec4 r=textureLod(uShR,u.xzy,0.),g=textureLod(uShG,u.xzy,0.),b=textureLod(uShB,u.xzy,0.);
 vec3 c=vec3(shE(r,n),shE(g,n),shE(b,n));return mix(far,max(c,0.)*uProbeN.w,f);}
`;
export const BRDF = `
float dGGX(float nh,float a){float a2=a*a,d=(nh*a2-nh)*nh+1.;return a2/(PI*d*d+1e-7);}
float vSmith(float nv,float nl,float a){float a2=a*a;return .5/(nl*sqrt(nv*nv*(1.-a2)+a2)+nv*sqrt(nl*nl*(1.-a2)+a2)+1e-5);}
vec3 fSchlick(vec3 f0,float c){float k=pow(1.-c,5.);return f0+(max(vec3(1.-0.),f0)-f0)*k*sat(dot(f0,vec3(16.5)));}
vec2 envAB(float r,float nv){vec4 c=r*vec4(-1.,-.0275,-.572,.022)+vec4(1.,.0425,1.04,-.04);float a=min(c.x*c.x,exp2(-9.28*nv))*c.x+c.y;return vec2(-1.04,1.04)*a+c.zw;}
float dCharlie(float nh,float r){float i=1./max(r,.07),s=sqrt(max(1.-nh*nh,.0001));return (2.+i)*pow(s,i)/(2.*PI);}
float burley(float nv,float nl,float lh,float r){float f=.5+2.*lh*lh*r;return (1.+(f-1.)*pow(1.-nl,5.))*(1.+(f-1.)*pow(1.-nv,5.))/PI*mix(1.,1./1.51,r);}
struct Surf{vec3 p,n,v,alb;float rough,metal,ao,par;int id;};
// Full surface response for one light: reflection BRDF plus transmission BTDF for thin and skin materials.
vec3 bsdf(Surf s,vec3 l,vec3 rad,float shadow){
 vec3 h=normalize(l+s.v);float nl=dot(s.n,l),nv=max(dot(s.n,s.v),1e-3),nh=sat(dot(s.n,h)),lh=sat(dot(l,h)),a=max(s.rough*s.rough,.02);float NL=sat(nl);
 vec3 f0=mix(vec3(.04),s.alb,s.metal),dif=s.alb*(1.-s.metal);vec3 o=vec3(0);
 vec2 ab=envAB(s.rough,nv);vec3 ms=1.+f0*(1./max(ab.x+ab.y,.1)-1.);
 if(s.id==2){ // cloth: Burley base with Charlie sheen
  o=dif*burley(nv,NL,lh,s.rough)*NL;float d=dCharlie(nh,.45);o+=mix(vec3(.05),s.alb,.6)*d*NL/(4.*(NL+nv-NL*nv)+.05)*.9;o+=f0*.25*dGGX(nh,.55)*vSmith(nv,NL,.55)*NL;return o*rad*shadow;}
 if(s.id==7){ // hair: dual-lobe anisotropic along the strand axis carried in par
  vec3 t=normalize(cross(s.n,vec3(s.par*2.-1.,0.,1.))+s.n*.1);float th=dot(t,h),sn=sqrt(max(0.,1.-th*th));o=dif*(.35+.65*NL)*sat(nl*.5+.5)/PI+vec3(.022)*pow(sn,70.)*sat(nl+.3)+s.alb*.35*pow(sn,14.)*sat(nl+.3);return o*rad*shadow;}
 o=(1.-fSchlick(f0,lh))*dif*burley(nv,NL,lh,s.rough)*NL;
 if(s.id==1){float a1=max(a*1.35,.17),a2=max(a*.6,.075);o+=vec3(.028)*(1.+2.*pow(1.-lh,5.)*6.)*(dGGX(nh,a1)*vSmith(nv,NL,a1)*.72+dGGX(nh,a2)*vSmith(nv,NL,a2)*.2)*NL;} // two lobes: broad sheen, faint oil
 else o+=fSchlick(f0,lh)*dGGX(nh,a)*vSmith(nv,NL,a)*ms*NL;o*=shadow;
 if(s.id==1){ // skin: wrapped subsurface with red bleed plus back transmission
  vec3 w=vec3(.45,.18,.1);vec3 wr=sat((vec3(nl)+w)/((1.+w)*(1.+w)));o+=dif*(wr-NL)*.9/PI*mix(shadow,1.,.15);o+=dif*vec3(1.,.25,.12)*pow(sat(dot(s.v,-normalize(l+s.n*.35))),5.)*.05*s.par*shadow;}
 if(s.id==3){ // thin translucent sheet: diffuse BTDF plus forward-scatter lobe
  o+=dif*s.par*(sat(-nl)*.8+pow(sat(dot(s.v,-l)),6.)*1.2)/PI*mix(shadow,1.,.2);}
 if(s.id==4){ // clear coat
  float fc=(.04+.96*pow(1.-lh,5.))*s.par;o=o*(1.-fc)+shadow*fc*dGGX(nh,.012)*vSmith(nv,NL,.05)*NL;}
 return o*rad;}
`;
export const SHADOWS = `
uniform sampler2DArrayShadow uSM;
const vec2 PD[8]=vec2[8](vec2(-.94,-.4),vec2(.94,-.77),vec2(-.09,-.93),vec2(.34,.29),vec2(-.91,.46),vec2(-.38,.28),vec2(.45,.98),vec2(-.27,-.42));
float csm(vec3 p,vec3 n,float vz,float rot){int c=vz<uSplit.x?0:vz<uSplit.y?1:2;if(vz>uSplit.z)return 1.;
 float tx=float(c+1)*(c==2?3.:1.)*.012;vec3 q=p+n*tx*(1.+2.*(1.-sat(dot(n,uSunDir.xyz))));vec4 s=uShadow[c]*vec4(q,1.);vec3 u=s.xyz*.5+.5;if(any(lessThan(u.xy,vec2(0)))||any(greaterThan(u.xy,vec2(1))))return 1.;
 float a=rot*6.283,sn=sin(a),cs=cos(a);mat2 m=mat2(cs,sn,-sn,cs);float r=0.;float rad=uSplit.w*(c==0?2.2:c==1?1.4:1.);
 for(int i=0;i<8;i++)r+=texture(uSM,vec4(u.xy+m*PD[i]*rad,float(c),u.z-.0004*float(c+1)));return r/8.;}
`;
