shader_type sky;
uniform vec3 top : source_color = vec3(.01,.014,.03); uniform vec3 horizon : source_color = vec3(.12,.07,.10); uniform vec3 cloud : source_color = vec3(.10,.07,.10); uniform vec3 sun_col : source_color = vec3(1.,.4,.15);
uniform vec3 sun_dir = vec3(0.,.08,-1.); uniform float sun = 0.; uniform float cover = .5; uniform float stars = 0.;
float h(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float n(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
float fbm(vec2 p){ float a=.5,s=0.; for(int i=0;i<5;i++){ s+=a*n(p); p=p*2.03+7.1; a*=.5; } return s; }
void sky(){
	vec3 d=EYEDIR; float y=max(d.y,0.); vec3 c=mix(horizon,top,pow(smoothstep(0.,.75,y),.55)); vec3 sd=normalize(sun_dir); float s=max(dot(d,sd),0.);
	c+=sun_col*sun*(pow(s,900.)*14.+pow(s,24.)*.5+pow(s,4.)*.22);
	if(d.y>.01){ vec2 uv=d.xz/(d.y+.12); vec2 st=floor(d.xz/(d.y+.3)*260.); c+=stars*step(.9975,h(st))*h(st+1.)*smoothstep(.1,.5,d.y); float f=fbm(uv*1.1+TIME*.006); float k=smoothstep(1.-cover,1.35-cover,f+.18); float e=smoothstep(1.-cover,1.35-cover,fbm(uv*1.1+sd.xz*.12+TIME*.006)+.18); c=mix(c,cloud+sun_col*sun*(k-e+.35)*(.3+pow(s,3.)*1.6),k*smoothstep(.01,.16,d.y)*.9); }
	if(d.y<0.) c=mix(horizon,horizon*.35,smoothstep(0.,-.25,d.y)); COLOR=c;
}
