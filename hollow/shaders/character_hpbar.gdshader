shader_type spatial;
// Enemy overhead health bar: one billboarded quad, drawn entirely here (gold rim, dark backing, blood fill, white lag bar).
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled, blend_mix;
instance uniform float fill = 1.0;
instance uniform float lag = 1.0;
instance uniform float elite = 0.0;
uniform float aspect = 7.7;

float sd_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);          // y: +down
	float aa = max(fwidth(p.y), 0.002) * 1.2;
	float d_out = sd_box(p, vec2(aspect * 0.5 - 0.03, 0.47), 0.24);
	float d_in = sd_box(p, vec2(aspect * 0.5 - 0.17, 0.31), 0.12);
	vec3 gold = mix(vec3(0.5, 0.36, 0.17), vec3(0.98, 0.78, 0.32), elite);
	gold *= 0.75 + 0.55 * smoothstep(0.45, -0.45, p.y);   // bevel: lit from above
	float a = 1.0 - smoothstep(-aa, aa, d_out);
	float inner = 1.0 - smoothstep(-aa, aa, d_in);
	float x01 = clamp((p.x + aspect * 0.5 - 0.17) / (aspect - 0.34), 0.0, 1.0);
	vec3 c = vec3(0.035, 0.025, 0.03) + vec3(0.03, 0.0, 0.0) * smoothstep(0.3, -0.3, p.y);
	float aw = fwidth(x01) * 1.5;
	float in_lag = 1.0 - smoothstep(lag - aw, lag + aw, x01);
	c = mix(c, vec3(0.95, 0.9, 0.82), in_lag);
	vec3 blood = mix(vec3(0.9, 0.2, 0.12), vec3(0.38, 0.02, 0.03), smoothstep(-0.32, 0.3, p.y));
	blood += vec3(0.35, 0.12, 0.08) * (1.0 - smoothstep(-0.3, -0.18, p.y));   // glossy top edge
	float in_fill = 1.0 - smoothstep(fill - aw, fill + aw, x01);
	c = mix(c, blood, in_fill);
	float tick = smoothstep(0.93, 0.97, fract(x01 * 4.0)) * (1.0 - step(0.99, x01));
	c *= 1.0 - tick * 0.45;
	ALBEDO = mix(gold, c, inner);
	ALPHA = a * 0.96;
}
