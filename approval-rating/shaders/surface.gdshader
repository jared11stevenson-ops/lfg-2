shader_type spatial;
// World-space surface used by all architecture: panels, dirt, wetness, puddles with rain ripples, road paint.
uniform vec3 color : source_color = vec3(.3);
uniform float rough = .7; uniform float metal = 0.;
uniform float panel = 0.; uniform float seam = .012;
uniform float dirt = .5; uniform float wet = 0.; uniform float puddle = 0.; uniform float road = 0.;
uniform float grit = 1.; uniform float stripes = 0.; uniform vec3 stripe_color : source_color = vec3(.9,.6,.05);
uniform sampler2D ntex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nnorm : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 wp; varying vec3 wn;
float h2(vec2 p){ return fract(sin(dot(p,vec2(41.3,289.1)))*45758.5); }
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; wn=normalize(mat3(MODEL_MATRIX)*NORMAL); }
vec2 ripple(vec2 p,float t){ vec2 o=vec2(0.); for(int k=0;k<2;k++){ vec2 q=p*(1.6+float(k)*.9)+float(k)*7.3; vec2 i=floor(q),f=fract(q)-.5; float r=h2(i); float tt=fract(t*.9+r); vec2 c=(vec2(h2(i+3.),h2(i+9.))-.5)*.5; vec2 d=f-c; float l=length(d); float w=sin((l-tt*.45)*70.)*smoothstep(.07,0.,abs(l-tt*.45))*(1.-tt); o+=d/max(l,.001)*w; } return o; }
void fragment(){
	vec3 a=abs(wn); vec2 uv=a.y>.5?wp.xz:(a.x>a.z?wp.zy:wp.xy);
	float big=texture(ntex,uv*.045).r, mid=texture(ntex,uv*.31).r, fine=texture(ntex,uv*2.1).r;
	vec3 c=color*(1.-dirt*.55*smoothstep(.35,.75,big*.6+mid*.4))*(1.+grit*(fine-.5)*.7);
	float r=rough+(mid-.5)*.28*dirt+(fine-.5)*.1; float m=metal; vec3 nn=texture(nnorm,uv*1.3).xyz*2.-1.; vec2 nxy=nn.xy*.5*grit;
	if(panel>0.){ vec2 q=uv/panel; vec2 g=abs(fract(q)-.5); vec2 fw=fwidth(q)+.0005; vec2 s=smoothstep(.5-seam-fw,vec2(.5-seam*.5),g); float l=max(s.x,s.y); c*=1.-.75*l; r=mix(r,.95,l); float pid=h2(floor(q)); c*=.9+.2*pid; r+=(pid-.5)*.12; }
	if(stripes>0.){ float s=step(.5,fract((uv.x+uv.y)*stripes)); c=mix(c,stripe_color*(.6+.6*mid),s); }
	if(road>0.&&a.y>.5){
		float w=smoothstep(.3,.62,mid*.7+fine*.45); float ln=step(abs(wp.x),.32)*step(.09,abs(wp.x));
		float dash=step(abs(abs(wp.x)-4.),.07)*step(fract(wp.z/7.),.45);
		float cw=step(fract(wp.x*.8),.5)*step(abs(wp.x),8.)*step(abs(mod(wp.z+22.,44.)-22.),1.6);
		c=mix(c,vec3(.62,.44,.09),ln*(1.-w*.7)*(1.-step(abs(mod(wp.z+22.,44.)-22.),2.6))); c=mix(c,vec3(.55),max(dash*(1.-step(abs(mod(wp.z+22.,44.)-22.),2.6)),cw)*(1.-w*.75));
		float crack=smoothstep(.018,.0,abs(texture(ntex,uv*.11+.3).r-.5))*.6; c*=1.-crack;
	}
	float p=0.;
	if(wet>0.){ c*=mix(1.,.55,wet); r=mix(r,r*.42,wet); if(a.y>.5&&puddle>0.){ p=smoothstep(.62-puddle*.3,.70-puddle*.3,big*.8+mid*.2); r=mix(r,.03,p); c=mix(c,c*.5,p); nxy=mix(nxy,ripple(uv,TIME)*.22,p); } }
	ALBEDO=c; ROUGHNESS=clamp(r,.03,1.); METALLIC=m; SPECULAR=mix(.5,.65,p);
	vec3 T=a.y>.5?vec3(1,0,0):(a.x>a.z?vec3(0,0,1):vec3(1,0,0)); vec3 B=a.y>.5?vec3(0,0,1):vec3(0,1,0);
	vec3 N=normalize(wn+(T*nxy.x+B*nxy.y)*.55); NORMAL=normalize((VIEW_MATRIX*vec4(N,0.)).xyz);
}
