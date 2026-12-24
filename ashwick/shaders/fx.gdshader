shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// flat pooled effects. INSTANCE_CUSTOM=(birth, duration, kind, arc half-angle)
// kinds: 0 slash arc, 1 shock ring, 2 filled telegraph circle, 3 telegraph line, 4 glow, 5 persistent pool, 6 telegraph cone
global uniform float fx_time; varying vec4 cu; varying vec4 co;
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1, 0), vec2(12.99, 78.23)), dot(i + vec2(0, 1), vec2(12.99, 78.23)), dot(i + vec2(1, 1), vec2(12.99, 78.23)))) * 43758.5); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
float n2(vec2 p) { return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.5); }
void vertex() { cu = INSTANCE_CUSTOM; co = COLOR; }
void fragment() {
	float t = clamp((fx_time - cu.x) / max(cu.y, 0.001), 0.0, 1.0); if (t >= 1.0 || fx_time < cu.x) discard;
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float an = abs(atan(p.x, p.y)); float a = 0.0; vec3 c = co.rgb;
	if (cu.z < 0.5) { float sw = (atan(p.x, p.y) / cu.w * 0.5 + 0.5); float lead = smoothstep(0.0, 0.35, t) * 1.3; float trail = smoothstep(lead - 0.7, lead, sw) * step(sw, lead); float band = pow(smoothstep(0.42, 0.95, r), 1.6) * step(r, 0.98); float g = 0.45 + 0.55 * n2(vec2(r * 26.0, 3.0)) + 0.35 * n2(vec2(r * 9.0, 7.0)); float edge = smoothstep(0.86, 0.95, r) * step(r, 0.98); a = trail * (band * g * 0.72 + edge * 0.9) * smoothstep(0.0, 0.12, sw) * step(an, cu.w) * (1.0 - t * t) * 0.62; c = mix(c, vec3(1.0), edge * trail * 0.4); }
	else if (cu.z < 1.5) { float q = sqrt(t); a = pow(smoothstep(q - 0.24, q, r), 1.7) * step(r, q) * (1.0 - t) * 1.1 * (0.7 + 0.3 * sin(an * 40.0)); a += smoothstep(q - 0.035, q - 0.01, r) * step(r, q) * (1.0 - t) * 0.8; }
	else if (cu.z < 2.5) { a = step(r, 1.0) * (0.22 + 0.5 * step(r, t)) + smoothstep(0.93, 0.97, r) * step(r, 1.0); a *= 0.7; }
	else if (cu.z < 3.5) { a = 0.2 + 0.45 * step(UV.y, t) + step(0.92, abs(p.x)); a *= 0.7; }
	else if (cu.z < 4.5) { a = pow(max(0.0, 1.0 - r), 2.0) * (1.0 - t) * 2.0; }
	else if (cu.z < 5.5) { float q = vn(p * 3.0 + vec2(fx_time * 0.35, -fx_time * 0.2)) * 0.65 + vn(p * 7.0 - vec2(fx_time * 0.5, 0.0)) * 0.35; float e = 1.0 - smoothstep(0.86, 0.98, r + (q - 0.5) * 0.12); float rim = smoothstep(0.78, 0.92, r + (q - 0.5) * 0.12) * e; a = (e * (0.1 + 0.75 * smoothstep(0.42, 0.72, q)) + rim * 0.9) * smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.8, 1.0, t)); }
	else if (cu.z > 6.5) { float w = 1.0 - abs(p.x); float tip = smoothstep(0.0, 0.3, t) * 1.25; a = pow(w, 2.2) * smoothstep(tip - 0.75, tip, UV.y) * (1.0 - smoothstep(tip - 0.22, tip, UV.y)) * (1.0 - t) * 2.2; c = mix(c, vec3(1.0), pow(w, 8.0) * 0.6); }
	else { a = step(an, cu.w) * step(r, 1.0) * (0.22 + 0.5 * step(r, t)); }
	ALBEDO = c * a * co.a * (cu.z > 4.5 && cu.z < 5.5 ? 0.32 : 0.7); ALPHA = 1.0;
}
