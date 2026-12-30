shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A column struck down out of the dark: white heart, torn sides, sparks running up it
global uniform float fx_time; varying flat vec4 cu; varying flat vec4 co; varying float nv;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { cu = INSTANCE_CUSTOM; co = COLOR; float t = clamp((fx_time - cu.x) / max(cu.y, 0.001), 0.0, 1.0); VERTEX.xz *= (0.55 + 0.6 * sqrt(t)) * (1.0 + 0.5 * smoothstep(0.25, -0.5, VERTEX.y) * t); }
void fragment() {
	float t = (fx_time - cu.x) / max(cu.y, 0.001); if (t >= 1.0 || t < 0.0) discard; float face = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0); float y = 1.0 - UV.y;
	float s = n(vec2(UV.x * 18.0, y * 2.2 - fx_time * 5.0)) * 0.6 + n(vec2(UV.x * 44.0, y * 5.0 - fx_time * 9.0)) * 0.4; float side = smoothstep(0.05, 0.75, face + (s - 0.5) * 0.7); float lick = 0.45 + 0.75 * y * y; float torn = smoothstep(t * 0.7 + lick - 0.30, t * 0.7 + lick + 0.22, s + face * 0.55) * side * smoothstep(0.0, 0.55, face); float core = pow(face, 7.0) * (1.0 - smoothstep(0.1, 0.9, y));
	ALBEDO = (co.rgb * torn * (0.25 + 0.75 * face) * (0.25 + 0.75 * s * s) * 0.75 + vec3(1.0, 0.96, 0.88) * core * 0.4 * (1.0 - t)) * (1.0 - t) * (1.0 - smoothstep(0.3, 1.0, y)) * smoothstep(0.0, 0.16, y + (s - 0.5) * 0.12); ALPHA = 1.0;
}
