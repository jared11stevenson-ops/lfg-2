shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
global uniform float fx_time; uniform vec4 col : source_color; uniform sampler2D noise : repeat_enable; varying vec3 w; uniform float shaft = 0.0;
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (shaft > 0.5) { ALBEDO = col.rgb; ALPHA = col.a * smoothstep(0.0, 0.3, UV.x) * (1.0 - smoothstep(0.7, 1.0, UV.x)) * (1.0 - smoothstep(0.5, 1.0, UV.y)) * (0.7 + 0.3 * sin(fx_time * 0.6 + w.x)); }
	else { float n = texture(noise, w.xz * 0.012 + fx_time * vec2(0.006, 0.003)).r * texture(noise, w.xz * 0.03 - fx_time * vec2(0.004, 0.007)).r; ALBEDO = col.rgb; ALPHA = col.a * smoothstep(0.16, 0.5, n); }
}
