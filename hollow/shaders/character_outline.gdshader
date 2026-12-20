shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
uniform float width = 0.014;
uniform vec4 ink : source_color = vec4(0.012, 0.01, 0.014, 1.0);
void vertex() {
	VERTEX += NORMAL * width;
}
void fragment() {
	ALBEDO = ink.rgb;
}
