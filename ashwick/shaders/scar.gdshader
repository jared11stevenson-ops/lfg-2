shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// What a fight leaves on the ground. INSTANCE_CUSTOM=(birth, duration, kind, seed). 0 blood, 1 scorch, 2 dust, 3 footprint, 4 water ring
global uniform float fx_time; varying flat vec4 cu; varying flat vec4 co;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { cu = INSTANCE_CUSTOM; co = COLOR; }
void fragment() {
	float t = clamp((fx_time - cu.x) / max(cu.y, 0.001), 0.0, 1.0); if (t >= 1.0 || fx_time < cu.x) discard;
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float k = n(p * 3.0 + cu.w); float k2 = n(p * 8.0 + cu.w * 3.0); float a;
	if (cu.z < 0.5) a = (1.0 - smoothstep(0.5, 0.62, r + (k - 0.5) * 0.9 + (k2 - 0.5) * 0.25)) * 0.8 * (1.0 - smoothstep(0.7, 1.0, t));
	else if (cu.z < 1.5) a = (1.0 - smoothstep(0.15, 1.0, r + (k - 0.5) * 0.5)) * (0.25 + 0.75 * k2) * 0.62 * (1.0 - smoothstep(0.6, 1.0, t));
	else if (cu.z < 2.5) a = (1.0 - smoothstep(0.0, 0.35 + 0.65 * sqrt(t), r)) * k * (1.0 - t) * 0.55;
	else if (cu.z < 3.5) a = (1.0 - smoothstep(0.55, 1.0, length(p * vec2(1.7, 1.0)))) * 0.42 * (1.0 - smoothstep(0.5, 1.0, t));
	else { float q = sqrt(t); a = smoothstep(q - 0.2, q, r) * step(r, q) * (1.0 - t) * 0.5; }
	ALBEDO = co.rgb; ALPHA = a * co.a;
}
