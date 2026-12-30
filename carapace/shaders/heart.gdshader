shader_type spatial;
render_mode unshaded, cull_back;
// The heart of a titan: veins over a beating light.
uniform vec4 col : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform float beat = 0.0;
varying vec3 p;
void vertex() { p = normalize(VERTEX); float w = sin(p.x * 7.0 + p.y * 3.0) * sin(p.y * 9.0 - p.z * 4.0) * sin(p.z * 8.0); VERTEX += NORMAL * (w * 0.012 + beat * 0.016); }
void fragment() {
	float v = abs(sin(p.x * 9.0 + 2.0 * sin(p.y * 7.0 + p.z * 5.0))) * abs(sin(p.z * 8.0 + 2.0 * sin(p.x * 6.0)));
	float vein = smoothstep(0.16, 0.0, v); float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(col.rgb * (1.1 + 1.3 * beat), vec3(0.12, 0.01, 0.01), vein * 0.75) + vec3(1.0, 0.9, 0.7) * pow(f, 3.0) * 0.9;
}
