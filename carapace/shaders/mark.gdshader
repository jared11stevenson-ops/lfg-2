shader_type spatial;
// Hunt tile marks: a bright frame with corner ticks and a breath of fill, so the ground still reads underneath.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(0.6, 0.85, 1.0, 1.0);
uniform float strong = 0.0;   // 1: this one wants a tap
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0; float m = max(q.x, q.y); float corner = step(0.62, min(q.x, q.y));
	float line = smoothstep(0.84, 0.90, m) * (1.0 - smoothstep(0.96, 1.0, m)); float inner = smoothstep(0.35, 0.95, m);
	float pulse = 0.75 + 0.25 * sin(TIME * 4.0) * strong;
	ALBEDO = col.rgb * (1.0 + 0.6 * line);
	ALPHA = clamp(col.a * ((0.10 + 0.10 * strong) + inner * (0.16 + 0.16 * strong) + line * (0.35 + 0.65 * max(corner, strong))) * pulse, 0.0, 1.0);
}
