// Still black water: mirror-dark, slow ripples, soft shoreline fade (radial on a disc/quad).
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/world_common.gdshaderinc"
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 deep_col : source_color = vec4(0.01, 0.02, 0.02, 1.0);
uniform vec4 shore_col : source_color = vec4(0.06, 0.07, 0.05, 1.0);
uniform float ripple = 1.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	float r = length(UV - 0.5) * 2.0;
	float edge_n = texture(noise_tex, p * 0.15).g;
	float shore = smoothstep(0.62, 1.0, r + (edge_n - 0.5) * 0.35);
	float h = texture(noise_tex, p * 0.35 + vec2(TIME * 0.015, TIME * 0.01)).b * 0.6 + texture(noise_tex, p * 0.9 - vec2(TIME * 0.02, 0.0)).g * 0.4;
	ALBEDO = mix(deep_col.rgb, shore_col.rgb, shore);
	ROUGHNESS = mix(0.06, 0.5, shore);
	SPECULAR = 0.8;
	NORMAL = bump_from_height(VERTEX, NORMAL, h, 0.03 * ripple);
	ALPHA = 1.0 - smoothstep(0.85, 1.0, r + (edge_n - 0.5) * 0.35);
}
