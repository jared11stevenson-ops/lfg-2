shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Mist and light shafts that know what they touch: they thin out against trunks, walls and people instead of cutting through them in a line.
global uniform float fx_time; uniform vec4 col : source_color; uniform sampler2D noise : repeat_enable; uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable; varying vec3 w; uniform float shaft = 0.0;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, max(texture(depth_tex, SCREEN_UV).r, 1e-6), 1.0); float gap = VERTEX.z - q.z / q.w; ALBEDO = col.rgb;
	if (shaft > 0.5) { float s = texture(noise, vec2(UV.x * 0.35 + w.x * 0.01, fx_time * 0.008)).r; ALPHA = col.a * smoothstep(0.0, 0.35, UV.x) * (1.0 - smoothstep(0.65, 1.0, UV.x)) * (1.0 - smoothstep(0.45, 1.0, UV.y)) * smoothstep(0.0, 2.2, gap) * smoothstep(3.0, 9.0, -VERTEX.z) * (0.35 + 1.5 * smoothstep(0.35, 0.65, s)); }
	else { float n = texture(noise, w.xz * 0.012 + fx_time * vec2(0.006, 0.003)).r * texture(noise, w.xz * 0.03 - fx_time * vec2(0.004, 0.007)).r; ALPHA = col.a * smoothstep(0.14, 0.5, n) * smoothstep(0.0, 1.3, gap) * 1.25; }
}
