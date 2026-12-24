// COLOR: palette weights B, C, D and eye-rim darkening. CUSTOM0: rest position, fur length. CUSTOM1: mouth, shade, dirt noise, scar.
global uniform vec3 hemi_sky;
global uniform vec3 hemi_ground;
uniform vec3 col_a : source_color; uniform vec3 col_b : source_color; uniform vec3 col_c : source_color; uniform vec3 col_d : source_color; uniform vec3 rim : source_color;
uniform float dirt = 0.; uniform float wound = 0.; uniform float flash = 0.; uniform float fade = 0.; uniform float dead = 0.;
varying vec3 v_col; varying vec4 v_rest; varying float v_mouth; varying float v_up;
vec3 coat(vec4 w, vec4 x) {
	vec3 c = col_a * max(0., 1. - w.r - w.g - w.b) + col_b * w.r + col_c * w.g + col_d * w.b; c = mix(c, col_d * .35, w.a) * x.g * 2.;
	c = mix(c, vec3(.30, .035, .04) * x.r, step(.3, x.r)); float dn = x.b * 1.6, m = smoothstep(1.05 - dirt * .95, 1.25 - dirt * .95, dn); c = mix(c, vec3(.085, .055, .032) * (.6 + dn), m * .92);
	return mix(c, vec3(.32, .02, .015), x.a * wound * .8);
}
