// One shell of fur. Beast.gd chains several of these with next_pass, so the mesh is skinned only once.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled;
#include "coat.gdshaderinc"
uniform float shell = .5;
void vertex() {
	v_col = coat(COLOR, CUSTOM1); v_rest = CUSTOM0; v_mouth = CUSTOM1.r; v_up = normalize(mat3(MODEL_MATRIX) * NORMAL).y * .5 + .5; float L = CUSTOM0.w;
	float w = sin(TIME * 2.3 + CUSTOM0.x * 5. + CUSTOM0.z * 4.) * .10; VERTEX += NORMAL * (L * shell + .001) + (TANGENT * .62 + vec3(w, 0., w)) * L * shell * shell;
}
void fragment() {
	if (v_rest.w < .004) discard;
	if (fade > 0. && fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.99, 78.23))) * 43758.5) < fade) discard;
	float sf = smoothstep(.012, .06, v_rest.w); vec3 g = v_rest.xyz * mix(140., 92., smoothstep(.02, .07, v_rest.w)), id = floor(g), h = fract(id * vec3(.1031, .1030, .0973));
	h += dot(h, h.yxz + 33.33); h = fract((h.xxy + h.yxx) * h.zyx); float len = mix(.8, .45, sf) + mix(.2, .55, sf) * h.x, d = length(fract(g) - .5 - (h - .5) * .35);
	if (shell > len || d > .62 * (1. - shell / len)) discard;
	vec3 c = v_col * mix(mix(.9, .58, sf), 1.12, pow(shell, .8)) * (1. + (h.x - .5) * mix(.10, .34, sf)); float f = pow(1. - clamp(dot(normalize(NORMAL), VIEW), 0., 1.), 3.);
	ALBEDO = c; ROUGHNESS = 1.; EMISSION = c * mix(hemi_ground, hemi_sky, v_up) + rim * f * c * .7 + (c * 1.4 + vec3(.4, .24, .12) * (.35 + f)) * flash;
}
