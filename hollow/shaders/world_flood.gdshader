// v0.8 Drowned Mill flood: one translucent sheet over the whole map at the water level. Scrolling ripples,
// broken foam against the walls (read from the dungeon's floor mask), a darker green-black body that thins
// to a glassy film when the water is only ankle deep.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/world_common.gdshaderinc"
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask_tex : hint_default_white, filter_linear;
uniform vec4 mask_rect = vec4(0.0, 0.0, 100.0, 100.0);
uniform vec4 deep_col : source_color = vec4(0.03, 0.06, 0.055, 1.0);
uniform vec4 shallow_col : source_color = vec4(0.12, 0.15, 0.12, 1.0);
uniform vec4 foam_col : source_color = vec4(0.62, 0.66, 0.6, 1.0);
uniform float depth = 0.5;
uniform vec2 flow = vec2(0.05, 0.02);
uniform float churn = 0.0;   // 0..1: the wheel is turning hard / the room is flooding
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	vec2 uv = (p - mask_rect.xy) / mask_rect.zw;
	vec2 px = vec2(0.8) / vec2(textureSize(mask_tex, 0));
	float m = texture(mask_tex, uv).r;
	m = min(m, min(min(texture(mask_tex, uv + vec2(px.x, 0.0)).r, texture(mask_tex, uv - vec2(px.x, 0.0)).r),
	               min(texture(mask_tex, uv + vec2(0.0, px.y)).r, texture(mask_tex, uv - vec2(0.0, px.y)).r)));
	float sp = 1.0 + churn * 2.5;
	float n1 = texture(noise_tex, p * 0.09 + flow * TIME * sp).b;
	float n2 = texture(noise_tex, p * 0.23 - flow.yx * TIME * 1.7 * sp).g;
	float n3 = texture(noise_tex, p * 0.6 + vec2(TIME * 0.03, -TIME * 0.02) * sp).r;
	float h = n1 * 0.5 + n2 * 0.35 + n3 * 0.15;
	float wall = 1.0 - m;
	float foam = smoothstep(0.35, 0.8, wall + (n2 - 0.5) * 0.5) * smoothstep(0.3, 0.7, n3 + n1 * 0.4);
	foam += smoothstep(0.78, 0.92, h) * (0.15 + churn * 0.6);   // whitecaps when it churns
	foam = clamp(foam, 0.0, 1.0);
	float shallow = 1.0 - smoothstep(0.08, 0.6, depth);
	vec3 body = mix(deep_col.rgb, shallow_col.rgb, shallow * 0.6 + (n1 - 0.5) * 0.2);
	ALBEDO = mix(body, foam_col.rgb, foam);
	ROUGHNESS = mix(0.04, 0.6, foam);
	SPECULAR = 0.7;
	NORMAL = bump_from_height(VERTEX, NORMAL, h, 0.05 + churn * 0.05 + shallow * 0.05);
	ALPHA = clamp(mix(0.95, 0.62, shallow) + foam * 0.5, 0.0, 1.0);
	RIM = 0.2;
}
