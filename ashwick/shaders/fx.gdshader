shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Flat pooled effects, laid on like brush strokes: ALBEDO adds light, ALPHA covers what is underneath, so a stroke can be bright and dark at once.
// INSTANCE_CUSTOM = (birth, duration, kind, arc half-angle)
// kinds: 0 slash, 1 shock ring, 2 circle warning, 3 line warning, 4 glow, 5 pool, 6 cone warning, 7 thrust
global uniform float fx_time; varying flat vec4 cu; varying flat vec4 co; varying float size;
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(12.99, 78.23)), dot(i + vec2(1, 0), vec2(12.99, 78.23)), dot(i + vec2(0, 1), vec2(12.99, 78.23)), dot(i + vec2(1, 1), vec2(12.99, 78.23)))) * 43758.5); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
void vertex() { cu = INSTANCE_CUSTOM; co = COLOR; size = clamp(length(MODEL_MATRIX[0].xyz) / 1.9, 1.0, 7.0); }
float etch(float edge, float w) { return 1.0 - smoothstep(0.0, w, abs(edge)); }
void fragment() {
	float t = clamp((fx_time - cu.x) / max(cu.y, 0.001), 0.0, 1.0); if (t >= 1.0 || fx_time < cu.x) discard;
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float a0 = atan(p.x, p.y); float an = abs(a0); float a = 0.0; float dark = 0.0; vec3 c = co.rgb; float sd = fract(cu.x * 7.31);
	if (cu.z < 0.5) { // one stroke of a wide dry brush: hot along the cutting edge, breaking into bristles behind
		float u = a0 / max(cu.w, 0.01) * 0.5 + 0.5; if (u < 0.0 || u > 1.0) discard; float lead = smoothstep(0.0, 0.4, t) * 1.25; float back = lead - 0.95 + smoothstep(0.35, 1.0, t) * 0.6; float along = smoothstep(back, lead - 0.05, u) * step(u, lead);
		float belly = pow(max(0.0, sin(u * 3.14159)), 0.6); float inner = 0.97 - 0.50 * belly; float v = (r - inner) / max(0.97 - inner, 0.02); if (v < 0.0 || r > 0.985) discard;
		float hair = vn(vec2(r * 46.0 + sd * 9.0, u * 2.6 + sd * 5.0)) * 0.65 + vn(vec2(r * 15.0, u * 1.4 + sd * 3.0)) * 0.45; float dry = smoothstep(0.28 + 0.62 * t, 0.55 + 0.62 * t, hair + v * 0.42 + along * 0.18); float hot = smoothstep(0.80, 0.97, v) * (1.0 - smoothstep(0.96, 0.985, r));
		a = along * (dry * (0.18 + 0.62 * v * v) + hot * 0.95) * (1.0 - t * t); c = mix(c, vec3(1.0, 0.97, 0.90), hot * 0.65); dark = along * dry * 0.34 * (1.0 - t);
	} else if (cu.z < 1.5) { // a shove in the air, torn at the rim
		float q = 1.0 - pow(1.0 - t, 2.6); float w = 0.05 + 0.20 * (1.0 - t); float rag = (vn(vec2(a0 * 5.0 + sd * 40.0, t * 3.0)) - 0.5) * 0.12 + (vn(vec2(a0 * 17.0, sd * 30.0)) - 0.5) * 0.05; float e = q * 0.95 + rag * q; float body = smoothstep(e - w, e, r) * step(r, e);
		a = (body * (0.25 + 0.6 * vn(vec2(a0 * 22.0, r * 5.0 - t * 4.0))) + etch(r - e + 0.012, 0.014) * 0.9) * (1.0 - t) * (1.0 - t * 0.4) * step(r, 1.0); dark = body * 0.22 * (1.0 - t);
	} else if (cu.z < 4.0 || (cu.z > 5.5 && cu.z < 6.5)) { // warnings: scratched into the ground, and filling with blood. The middle stays clear so the fight can be read
		float d; float fill; float q; float ang = a0;
		if (cu.z < 2.5) { d = 1.0 - r; fill = step(r, t); q = r; }
		else if (cu.z < 4.0) { d = (1.0 - abs(p.x)) * 0.5; fill = step(UV.y, t); d = min(d, min(UV.y, 1.0 - UV.y) * 3.0); q = UV.y; ang = p.x * 3.0; }
		else { d = min(1.0 - r, (cu.w - an) * max(r, 0.05)); fill = step(r, t); q = r; }
		if (d < 0.0) discard; float rough = vn(vec2(ang * 9.0, q * 9.0) + sd * 20.0); float line = (1.0 - smoothstep(0.012, 0.03 + rough * 0.02, d)); float hatch = smoothstep(0.55, 0.75, vn(vec2(ang * 14.0 + sd * 7.0, q * 4.0))) ; float front = etch(q - t, 0.035) * step(0.02, t); float late = smoothstep(0.72, 1.0, t); float beat = 0.75 + 0.25 * sin(fx_time * (10.0 + 14.0 * late));
		a = line * 0.95 * beat + fill * (0.07 + 0.13 * hatch) + front * 0.45 + late * 0.16; dark = max(line * 0.3, fill * 0.22 + 0.07);
	} else if (cu.z < 4.5) { a = pow(max(0.0, 1.0 - r), 2.4) * (1.0 - t) * (1.0 - t) * 1.6; }
	else if (cu.z < 5.5) {
		vec2 s = p * 3.0 * size + vec2(fx_time * 0.35, -fx_time * 0.2); float q = vn(s + vn(s * 1.7) * 1.2) * 0.65 + vn(p * 7.0 * size - vec2(fx_time * 0.5, 0.0)) * 0.35; float e = 1.0 - smoothstep(0.86, 0.98, r + (q - 0.5) * 0.2); float rim = smoothstep(0.74, 0.90, r + (q - 0.5) * 0.2) * e; float vein = etch(q - 0.5, 0.05) * mix(1.0, 0.55, smoothstep(1.0, 4.0, size)); float life = smoothstep(0.0, 0.1, t) * (1.0 - smoothstep(0.8, 1.0, t));
		c /= max(1.0, dot(c, vec3(0.3, 0.6, 0.1)) * 2.4); a = (e * 0.20 * smoothstep(0.55, 0.85, q) + rim * 0.50 + vein * e * 0.42 * (0.4 + 0.6 * r)) * life; dark = e * 0.34 * life;
	} else { float hair = 0.3 + 0.4 * vn(vec2(p.x * 7.0 + sd * 9.0, UV.y * 3.0)); float w = 1.0 - abs(p.x) / max(0.05, sin(min(1.0, UV.y * 1.05) * 3.14159) * 0.9 + 0.1); if (w < 0.0) discard; float tip = 1.0 - pow(1.0 - t, 3.0); float along = smoothstep(tip * 1.3 - 0.95, tip * 1.15, UV.y) * step(UV.y, tip * 1.15); a = along * (pow(w, 1.6) * smoothstep(t * 0.8, 0.4 + t * 0.8, hair + w * 0.6) + pow(w, 9.0) * 0.8) * (1.0 - t); c = mix(c, vec3(1.0), pow(w, 8.0) * 0.6); dark = a * 0.08; }
	ALBEDO = min(c, vec3(1.6)) * a * co.a; ALPHA = clamp(dark * co.a, 0.0, 0.85);
}
