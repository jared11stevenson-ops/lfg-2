// Light shaft: Y-axis billboard leaning along the moonlight, additive, streaked and softly faded.
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 ray_col : source_color = vec4(0.55, 0.62, 0.8, 1.0);
uniform float intensity = 0.12;
uniform vec3 lean_dir = vec3(0.35, 0.0, 0.84);
uniform float lean = 0.45;
uniform float near_fade = 6.0;
varying float vfade;
void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 to = cam - org; to.y = 0.0; to = normalize(to + vec3(0.0001));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 wp = org + right * VERTEX.x * sx + vec3(0.0, VERTEX.y * sy, 0.0) - normalize(lean_dir) * VERTEX.y * sy * lean;
	vec4 vp = VIEW_MATRIX * vec4(wp, 1.0);
	vfade = smoothstep(near_fade * 0.5, near_fade, -vp.z);
	POSITION = PROJECTION_MATRIX * vp;
}
void fragment() {
	vec2 uv = UV;
	float side = smoothstep(0.0, 0.35, uv.x) * smoothstep(1.0, 0.65, uv.x);
	float len = smoothstep(0.0, 0.25, uv.y) * (1.0 - smoothstep(0.55, 1.0, uv.y));   // uv.y 0 = top
	float streak = texture(noise_tex, vec2(uv.x * 0.6 + TIME * 0.004, 0.2)).g;
	float dust = texture(noise_tex, uv * vec2(1.5, 3.0) + vec2(0.0, TIME * 0.01)).b;
	float a = side * len * (0.5 + 0.8 * streak) * (0.75 + 0.5 * dust) * intensity * vfade;
	ALBEDO = ray_col.rgb * a;
	ALPHA = 1.0;
}
