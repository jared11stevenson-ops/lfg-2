shader_type spatial;
// Light grass for the hunting field: a handful of bent blades per tuft, moved by one travelling wind.
render_mode cull_disabled, diffuse_burley;
uniform vec3 root_col : source_color = vec3(0.12, 0.16, 0.05);
uniform vec3 tip_col : source_color = vec3(0.55, 0.70, 0.25);
uniform float wind = 0.10;
varying float h; varying float v;
void vertex() {
	h = UV.y; v = UV2.x; vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float g = sin(TIME * 1.7 + w.x * 0.55 + w.z * 0.35) + 0.45 * sin(TIME * 3.9 + w.x * 1.7 + v * 6.0);
	vec3 push = vec3(0.8, 0.0, 0.45) * g * wind * h * h; VERTEX += (inverse(mat3(MODEL_MATRIX)) * push);
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.55));
}
void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	float rib = 1.0 - 0.22 * smoothstep(0.12, 0.0, abs(UV.x - 0.5));
	ALBEDO = mix(root_col, tip_col * (0.80 + 0.35 * v), smoothstep(0.0, 1.0, h)) * rib; ROUGHNESS = 0.62; SPECULAR = 0.25; BACKLIGHT = tip_col * 0.35 * h; AO = mix(0.35, 1.0, h);
}
