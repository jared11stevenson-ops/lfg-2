shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear, repeat_disable;
uniform float hurt = 0.; uniform float low = 0.; uniform float focus = 0.; uniform float glitch = 0.;
float h(vec2 p){ return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453); }
void fragment(){
	vec2 uv=SCREEN_UV, c=uv-.5; float r=dot(c,c); float row=floor(uv.y*40.); uv.x+=(h(vec2(row,floor(TIME*24.)))-.5)*.08*glitch*step(.6,h(vec2(row,floor(TIME*15.))));
	float ca=.0012+.006*hurt+.005*focus+.02*glitch; vec2 o=c*ca*(.4+r*4.);
	vec3 k=vec3(texture(scr,uv+o).r,texture(scr,uv).g,texture(scr,uv-o).b);
	float l=dot(k,vec3(.3,.59,.11)); k=mix(k,vec3(l)*vec3(.75,.95,1.12),focus*.55); k=mix(k,vec3(l),low*.6);
	k*=1.-r*(.45+.8*focus); k=mix(k,vec3(.5,.01,.005),smoothstep(.12,.55,r)*(hurt*.8+low*.35*(.7+.3*sin(TIME*6.))));
	k+=(h(uv*900.+fract(TIME))-.5)*.022; COLOR=vec4(k,1.);
}
