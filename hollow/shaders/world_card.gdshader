// Far-forest impostor: a Y-axis billboard of a baked tree (art/props/tex/tree_cards.png, 4 columns).
// MultiMesh instance basis carries the card size; INSTANCE_CUSTOM.r picks the column, .g a tint jitter.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_disabled, skip_vertex_transform;

global uniform vec4 world_wind;

uniform sampler2D card_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float columns = 4.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float backlight = 0.3;

varying float shade;

void vertex() {
	vec3 org = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 r = INV_VIEW_MATRIX[0].xyz; r.y = 0.0; r = normalize(r);
	float h = VERTEX.y;
	vec3 wp = org + r * VERTEX.x * sx + vec3(0.0, h * sy, 0.0);
	float ph = dot(org, vec3(0.37, 0.0, 0.53));
	wp.xz += world_wind.xy * sin(TIME * world_wind.w * 0.6 + ph) * h * h * 0.25 * world_wind.z;
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	vec3 to_cam = INV_VIEW_MATRIX[3].xyz - org; to_cam.y = 0.0;
	vec3 nw = normalize(normalize(to_cam) + vec3(0.0, 0.8, 0.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	float col = floor(INSTANCE_CUSTOM.r * columns + 0.5);
	UV = vec2((UV.x + col) / columns, UV.y);
	shade = 0.8 + 0.4 * INSTANCE_CUSTOM.g;
}

void fragment() {
	vec4 t = texture(card_tex, UV);
	if (t.a < 0.45) discard;
	ALBEDO = t.rgb * tint.rgb * shade;
	ROUGHNESS = 0.9;
	BACKLIGHT = ALBEDO * backlight;
}
