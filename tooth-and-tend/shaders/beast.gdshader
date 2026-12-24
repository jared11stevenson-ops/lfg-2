shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, ambient_light_disabled;
#include "coat.gdshaderinc"
global uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float skin = 0.; // hide detail for the rhino and bare skin
void vertex() { v_col = coat(COLOR, CUSTOM1); v_rest = CUSTOM0; v_mouth = CUSTOM1.r; v_up = normalize(mat3(MODEL_MATRIX) * NORMAL).y * .5 + .5; }
void fragment() {
	vec3 c = v_col;
	if (fade > 0. && fract(sin(dot(floor(FRAGCOORD.xy), vec2(12.99, 78.23))) * 43758.5) < fade) discard;
	if (skin > 0.) { float a = abs(texture(noise_tex, v_rest.zy * .9).r - .5), b = texture(noise_tex, v_rest.yx * 2.3 + v_rest.z).r; float k = smoothstep(.0, .05, a); c *= mix(1., mix(.6, 1., k) * (.75 + .5 * b), skin); NORMAL = normalize(NORMAL + (b - .5) * .35 * skin * vec3(1., 1., 0.)); }
	else c *= mix(1., .66, smoothstep(.02, .07, v_rest.w));
	float f = pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 3.);
	ALBEDO = c; ROUGHNESS = mix(.8, .55, skin); SPECULAR = .25;
	EMISSION = c * mix(hemi_ground, hemi_sky, v_up) + rim * f * (c * 1.6 + .04) * step(v_mouth, .2) + (c * 1.4 + vec3(.4, .24, .12) * (.35 + f)) * flash;
}
