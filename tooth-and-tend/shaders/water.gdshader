shader_type spatial;
render_mode specular_schlick_ggx, ambient_light_disabled;
global uniform vec3 hemi_sky;
global uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 w;
void vertex() { w = VERTEX; }
void fragment() { float n = texture(noise_tex, w.xz * .5 + TIME * .03).r - texture(noise_tex, w.xz * .5 + .01 + TIME * .03).r; ALBEDO = vec3(.05, .22, .30); ROUGHNESS = .12; NORMAL = normalize(NORMAL + vec3(n, 0., n) * 1.5); EMISSION = vec3(.10, .28, .34) * hemi_sky; }
