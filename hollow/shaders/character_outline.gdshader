shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
// v0.95 Ashen: thin brown-black ink line (inverted hull). Skin (zone 0 in UV.x) gets a finer line so
// face planes (nose, brow) do not draw scratch-like contour marks.
uniform float width = 0.011;
uniform float skin_width = 0.25;
uniform vec4 ink : source_color = vec4(0.04, 0.026, 0.02, 1.0);
void vertex() {
	float k = (UV.x < 0.125) ? skin_width : 1.0;
	VERTEX += NORMAL * width * k;
}
void fragment() {
	ALBEDO = ink.rgb;
}
