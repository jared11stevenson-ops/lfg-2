shader_type spatial;
instance uniform float flash = 0.0;
instance uniform float glow = 1.0;
instance uniform float gold = 0.0;
instance uniform float wet = 0.0;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform float holo = 0.0;
varying vec3 rp;
float h(vec3 p){ p=fract(p*.3183+.1); p*=17.; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
float n(vec3 x){ vec3 i=floor(x),f=fract(x); f=f*f*(3.-2.*f);
 return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z);}
void vertex(){ rp=CUSTOM0.xyz; }
void fragment(){
	float weave=UV2.y, fine=n(rp*vec3(260.,420.,260.)), broad=n(rp*14.), mid=n(rp*55.);
	vec3 c=COLOR.rgb*tint.rgb;
	c*=mix(1.,.72+.5*fine,weave)*(.82+.3*broad);
	float r=UV.x, m=UV.y;
	r=clamp(r+(mid-.5)*.22+(broad-.5)*.12,.05,1.);
	float scuff=smoothstep(.68,.8,n(rp*vec3(38.,9.,38.))*.6+broad*.45)*(1.-weave)*step(.1,m+step(r,.45)*.2)*step(UV2.x,.01);
	c=mix(c,c*.35,scuff*.5);
	vec3 g=vec3(.78,.50,.17)*(.75+.35*broad);
	c=mix(c,g,gold); r=mix(r,.28+.2*mid,gold); m=mix(m,1.,gold);
	r=mix(r,r*.45,wet*(.6+.4*broad)); c*=mix(1.,.78,wet*weave);
	ALBEDO=c; ROUGHNESS=r; METALLIC=m; SPECULAR=.5;
	float fr=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
	EMISSION=COLOR.rgb*UV2.x*glow*(1.-gold)+vec3(1.,.25,.12)*flash*(.35+fr);
	RIM=.25*weave; RIM_TINT=.4;
	if(holo>0.){ float s=.5+.5*sin(FRAGCOORD.y*1.4+TIME*30.); EMISSION+=vec3(1.,.62,.2)*(fr*2.+.12*s)*holo; if(fract(sin(dot(floor(FRAGCOORD.xy),vec2(12.99,78.2)))*43758.5)<holo*.55) discard; }
}
