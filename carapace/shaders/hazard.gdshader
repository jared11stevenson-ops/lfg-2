shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
// Arena hazard pad: a filling warning ring, then sinkhole swirl (kind 1) or spore pool (kind 2).
uniform vec4 col : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform float warn = 0.0;
uniform float live = 0.0;
uniform float kind = 0.0;
uniform float lane = 0.0;    // a strip instead of a disc: fills along its length
uniform float inner = 0.0;   // a band is safe inside this share of its radius
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); if (lane > 0.5) r = max(abs(p.x), abs(p.y)); if (r > 1.0) discard; float a = atan(p.y, p.x);
	float rim = smoothstep(0.90, 0.95, r) * smoothstep(1.0, 0.975, r); float fill = smoothstep(warn, warn - 0.06, r); float beat = 0.5 + 0.5 * sin(TIME * (8.0 + warn * 16.0));
	if (lane > 0.5) { fill = smoothstep(warn, warn - 0.04, UV.y); rim = max(smoothstep(0.86, 0.92, abs(p.x)), smoothstep(0.975, 0.985, abs(p.y))); fill *= 0.7 + 0.8 * step(0.5, fract(UV.y * 9.0 - TIME * 2.5 + abs(p.x) * 0.6)); }
	if (inner > 0.0) { float s = smoothstep(inner - 0.02, inner, r); fill = s * smoothstep(warn, warn - 0.06, (r - inner) / (1.0 - inner)); rim = max(rim, smoothstep(0.018, 0.0, abs(r - inner))); if (r < inner - 0.02) discard; }
	float al = rim * (0.75 + 0.25 * beat) + fill * (0.14 + 0.12 * beat) * (1.0 - live); vec3 c = col.rgb * (1.0 + rim);
	if (live > 0.5) {
		float sw = sin(a * 3.0 + log(r + 0.05) * 7.0 + TIME * 4.0) * 0.5 + 0.5;
		if (kind < 1.5) { c = mix(vec3(0.05, 0.03, 0.02), col.rgb * 0.45, sw * r); al = mix(0.82, 0.35, r) * smoothstep(1.0, 0.85, r) + rim * 0.5; }
		else { c = mix(col.rgb * 0.25, col.rgb, sw * 0.6); al = 0.42 * smoothstep(1.0, 0.7, r) + rim * 0.6; }
	}
	ALBEDO = c; ALPHA = clamp(al, 0.0, 0.95);
}
