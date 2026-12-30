shader_type spatial;
// The thing that walks at night: a hole in the shape of a person, cold at the edges
render_mode unshaded, cull_back, shadows_disabled;
void fragment() {
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0); f = f * f * f;
	ALBEDO = mix(vec3(0.004, 0.005, 0.009), vec3(0.42, 0.56, 0.78), f * 0.75);
}
