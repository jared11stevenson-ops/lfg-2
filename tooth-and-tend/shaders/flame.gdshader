shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float seed = 0.;
void vertex() { MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], vec4(0., 1., 0., 0.), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); }
void fragment() {
	vec2 p = vec2(UV.x * 2. - 1., 1. - UV.y); float n = texture(noise_tex, vec2(p.x * .22 + seed, p.y * .24 - TIME * .24)).r, m = texture(noise_tex, vec2(p.x * .5 - seed, p.y * .5 - TIME * .42)).r; n = n * .65 + m * .35;
	float w = mix(.62, .06, pow(p.y, .8)), f = smoothstep(w, w * .15, abs(p.x + (n - .5) * 1.2 * p.y) + (n - .45) * .6) * smoothstep(1., .55, p.y + n * .3) * smoothstep(0., .08, p.y);
	ALBEDO = mix(vec3(1.7, .32, .04), vec3(2., 1.4, .45), f * smoothstep(.75, .1, p.y)) * f;
}
