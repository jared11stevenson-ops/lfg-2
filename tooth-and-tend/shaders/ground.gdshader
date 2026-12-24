shader_type spatial;
render_mode diffuse_lambert, specular_disabled, ambient_light_disabled;
global uniform vec3 hemi_sky;
global uniform vec3 hemi_ground;
global uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float lava = 0.;
varying vec3 c; varying vec3 w; varying float up;
void vertex() { c = pow(COLOR.rgb, vec3(2.2)); w = VERTEX; up = NORMAL.y * .5 + .5; }
void fragment() {
	float a = texture(noise_tex, w.xz * .11).r, b = texture(noise_tex, w.zx * .43 + .3).r;
	vec3 k = c * (.62 + .5 * a + .3 * b);
	k *= .9 + .2 * texture(noise_tex, w.xz * 1.7).r;
	ALBEDO = k; ROUGHNESS = 1.; EMISSION = k * mix(hemi_ground, hemi_sky, up);
	if (lava > 0.) {
		float n = abs(texture(noise_tex, w.xz * .021 + .13).r - .5) + .05 * a, side = smoothstep(1.6, 4.2, abs(w.z));
		EMISSION += (vec3(2.2, .5, .06) * smoothstep(.040, .014, n) * (.75 + .3 * sin(TIME * 1.4 + w.x)) + vec3(.4, .05, .01) * smoothstep(.10, .03, n)) * side;
	}
}
