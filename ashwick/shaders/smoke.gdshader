shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Painted puffs: round, lit from above, eaten away from the inside. INSTANCE_CUSTOM = (birth, life, seed, speed)
global uniform float fx_time; varying flat float t; varying flat float sd; varying flat vec4 co;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float rn(float s) { return fract(sin(s * 91.17) * 43758.5); }
void vertex() {
	co = COLOR; sd = INSTANCE_CUSTOM.z; t = (fx_time - INSTANCE_CUSTOM.x) / max(INSTANCE_CUSTOM.y, 0.001); float live = step(0.0, t) * step(t, 1.0); float a = rn(sd) * 6.283; float go = 1.0 - pow(1.0 - clamp(t, 0.0, 1.0), 3.0); float v = INSTANCE_CUSTOM.w;
	vec3 c = MODEL_MATRIX[3].xyz + vec3(cos(a), 0.0, sin(a)) * go * v * (0.5 + rn(sd + 2.0)) + vec3(0.0, go * (0.35 + rn(sd + 4.0) * 0.7) + t * 0.4, 0.0); float s = COLOR.a * (0.35 + 0.65 * go) * (0.7 + 0.6 * rn(sd + 1.0));
	float w = rn(sd + 3.0) * 6.283 + t * 0.8; vec2 q = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))) * VERTEX.xy; vec4 vp = VIEW_MATRIX * vec4(c, 1.0); vp.xy += q * s * live; POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float k = n(p * 2.2 + sd) * 0.65 + n(p * 5.5 - sd) * 0.35; float e = r + (k - 0.5) * 0.7; float hole = smoothstep(t * 1.05 - 0.15, t * 1.05 + 0.05, k + 0.25 * (1.0 - r)); float a = (1.0 - smoothstep(0.62, 0.74, e)) * hole; if (a < 0.02) discard;
	ALBEDO = co.rgb * (0.65 + 0.75 * smoothstep(0.3, 0.8, k + 0.25 * (1.0 - r))); ALPHA = a * 0.42 * (1.0 - t * t);
}
