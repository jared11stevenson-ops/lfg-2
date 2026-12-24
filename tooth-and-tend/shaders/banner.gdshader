shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled, ambient_light_disabled;
global uniform vec3 hemi_sky;
uniform vec3 col : source_color;
varying vec2 b;
void vertex() { b = VERTEX.xy; float w = VERTEX.x * .9 - VERTEX.y * .3; VERTEX.z += sin(TIME * 3.2 - VERTEX.x * 3. + VERTEX.y * 2.) * .13 * w; }
void fragment() {
	if (b.y < -2.3 + abs(b.x - .5) * .9) discard;
	vec3 c = col; float x = b.x - .24, y = b.y + 1.1;
	for (int i = 0; i < 4; i++) { float d = abs(x - float(i) * .17 - y * .22); c = mix(c, vec3(.82, .68, .42), smoothstep(.045, .03, d) * step(abs(y), .42 - .06 * abs(float(i) - 1.5))); }
	ALBEDO = c; ROUGHNESS = 1.; EMISSION = c * hemi_sky;
}
