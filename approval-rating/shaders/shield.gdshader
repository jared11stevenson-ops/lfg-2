shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec3 color : source_color = vec3(1.,.7,.2); uniform float amount = 1.; uniform float hit = 0.;
vec2 hexc(vec2 p){ const vec2 s=vec2(1.,1.732); vec4 c=floor(vec4(p,p-vec2(.5,1.))/s.xyxy)+.5; vec4 q=vec4(p-c.xy*s,p-(c.zw+.5)*s); vec2 r=dot(q.xy,q.xy)<dot(q.zw,q.zw)?q.xy:q.zw; r=abs(r); return vec2(.5-max(dot(r,s*.5),r.x),0.); }
void fragment(){ float f=pow(1.-abs(dot(NORMAL,VIEW)),2.5); float e=hexc(UV*vec2(26.,22.)).x; float l=smoothstep(.07,.0,e); float w=.5+.5*sin(UV.y*20.-TIME*5.); ALBEDO=color*(f*1.1+l*(.10+.25*w*f)+hit*(.25+l))*amount; }
