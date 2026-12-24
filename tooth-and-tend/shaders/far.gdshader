shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 tint = vec3(1.);
varying vec3 c;
void vertex() { c = pow(COLOR.rgb, vec3(2.2)) * tint; }
void fragment() { ALBEDO = c; }
