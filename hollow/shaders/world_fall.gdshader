// v0.8: falling water (flume spill, wheel sheets): a quad of fast streaks that thins at the edges.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 col : source_color = vec4(0.55, 0.62, 0.6, 1.0);
uniform float speed = 1.6;
uniform float alpha_mul = 0.7;
void fragment() {
	float s = texture(noise_tex, vec2(UV.x * 0.6, UV.y * 0.25 - TIME * speed)).g;
	float s2 = texture(noise_tex, vec2(UV.x * 1.7 + 0.3, UV.y * 0.5 - TIME * speed * 1.4)).b;
	float edge = smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
	float streak = smoothstep(0.35, 0.8, s * 0.6 + s2 * 0.5);
	ALBEDO = col.rgb * (0.7 + streak * 0.6);
	ALPHA = clamp((0.25 + streak * 0.7) * edge * alpha_mul * smoothstep(1.0, 0.85, UV.y), 0.0, 1.0);
}
