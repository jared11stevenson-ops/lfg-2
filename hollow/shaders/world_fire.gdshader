// Flame tongues: additive, licking upward with scrolling noise, hotter core, fading tips.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float intensity = 2.6;
varying vec3 lp;
void vertex() {
	lp = VERTEX;
	vec3 org = MODEL_MATRIX[3].xyz;
	float h = clamp(VERTEX.y / 1.2, 0.0, 1.0);
	vec2 n = texture(noise_tex, vec2(org.x * 0.1 + VERTEX.y * 0.4 - TIME * 0.6, org.z * 0.1 + TIME * 0.13)).rg - 0.5;
	VERTEX.xz += n * h * 0.35;
	VERTEX.xz *= 1.0 - h * 0.25;
}
void fragment() {
	float h = clamp(lp.y / 1.3, 0.0, 1.0);
	float n = texture(noise_tex, vec2(lp.x * 0.7 + lp.z * 0.5, lp.y * 0.6 - TIME * 1.1)).g;
	float a = smoothstep(1.0, 0.2, h + (n - 0.5) * 0.6) * (0.55 + 0.6 * n);
	vec3 hot = vec3(1.0, 0.85, 0.55);
	vec3 mid = vec3(1.0, 0.42, 0.1);
	vec3 cool = vec3(0.6, 0.12, 0.03);
	vec3 c = mix(hot, mid, smoothstep(0.0, 0.45, h));
	c = mix(c, cool, smoothstep(0.45, 1.0, h));
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = c * a * intensity * (1.0 - rim * 0.6);
}
