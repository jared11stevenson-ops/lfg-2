shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
// v0.95 Ashen: thin brown-black ink line (inverted hull). Skin (zone 0 in UV.x) gets a finer line so
// face planes (nose, brow) do not draw scratch-like contour marks.
// v1.0.2: the hull is pushed a little away from the camera (more on skin), so it only shows at real silhouettes and
// never dots through concave folds (cheek / nose creases at 3/4 view).
uniform float width = 0.011;
uniform float skin_width = 0.25;
uniform float push = 0.004;
uniform float skin_push = 0.012;
uniform vec4 ink : source_color = vec4(0.04, 0.026, 0.02, 1.0);
void vertex() {
	bool sk = UV.x < 0.125;
	vec3 v = VERTEX + NORMAL * width * (sk ? skin_width : 1.0);
	vec4 vp = MODELVIEW_MATRIX * vec4(v, 1.0);
	vp.z -= sk ? skin_push : push;
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	ALBEDO = ink.rgb;
}
