shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float fx_time; varying float sd;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { sd = MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z; vec4 c = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(0.0, 0.35, 0.0)); float s = length(MODEL_MATRIX[0].xyz); c.xyz += vec3(1.0, 0.0, 0.0) * VERTEX.x * s + up * (VERTEX.y + 0.5) * s; POSITION = PROJECTION_MATRIX * c; }
void fragment() {
	float y = 1.0 - UV.y; vec2 p = vec2(UV.x * 2.0 - 1.0, y); float t = fx_time * 2.6 + sd;
	p.x += (n(vec2(p.x * 2.0 + sd, y * 3.0 - t)) - 0.5) * 0.9 * y; float w = 0.62 * pow(1.0 - y, 0.75) * smoothstep(-0.12, 0.16, y) + 0.02;
	float k = n(vec2(p.x * 5.0 + sd, y * 5.0 - t * 1.7)); float a = (1.0 - smoothstep(0.25, 1.0, abs(p.x) / w + (k - 0.35) * 1.1 * (0.35 + y))); a *= (1.0 - smoothstep(0.7, 1.0, y));
	ALBEDO = (mix(vec3(0.85, 0.14, 0.02), vec3(1.0, 0.62, 0.16), smoothstep(0.15, 0.8, a)) + vec3(0.5, 0.45, 0.3) * smoothstep(0.7, 1.0, a) * (1.0 - y)) * a * 1.3; ALPHA = 1.0;
}
