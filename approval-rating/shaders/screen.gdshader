shader_type spatial;
render_mode unshaded, cull_disabled;
// LED billboard; `hack` crossfades from the sponsored image to the leaked claim file.
uniform sampler2D ad : source_color, filter_linear_mipmap; uniform sampler2D leak : source_color, filter_linear_mipmap;
uniform float hack = 0.; uniform float power = 1.7; uniform vec2 leds = vec2(320.,180.);
float h(vec2 p){ return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453); }
void fragment(){
	vec2 uv=UV; float g=hack*(1.-hack)*4.; float amb=step(.985,h(vec2(floor(TIME*3.),1.)))*.25; float gl=max(g,amb);
	float row=floor(uv.y*24.); uv.x+=(h(vec2(row,floor(TIME*18.)))-.5)*.35*gl*step(.5,h(vec2(row,floor(TIME*11.)+3.)));
	float sel=step(h(vec2(row,2.)),hack*1.02-.01);
	vec2 s=vec2(.004+.03*gl,0.); vec3 A=vec3(texture(ad,uv+s).r,texture(ad,uv).g,texture(ad,uv-s).b), L=vec3(texture(leak,uv+s).r,texture(leak,uv).g,texture(leak,uv-s).b);
	vec3 c=mix(A,L,sel); vec2 px=UV*leds; float fw=max(fwidth(px.x),fwidth(px.y)); vec2 d=fract(px)-.5; float dot_=smoothstep(.55,.3,length(d))*1.55;
	c*=mix(dot_,1.,smoothstep(.25,.7,fw)); c*=.93+.07*sin(UV.y*30.-TIME*4.); ALBEDO=c*power;
}
