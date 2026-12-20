// Double-sided foliage: wind sway weighted by height, cheap translucency, darker interior.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/world_common.gdshaderinc"

global uniform vec4 world_wind;
global uniform vec4 world_moss;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float wind_mul = 1.0;
uniform float sway_height = 10.0;
uniform float backlight = 0.35;
uniform float roughness_v = 0.8;
uniform float emission_v = 0.0;
uniform float near_fade = 3.2;
uniform float fill = 0.35;        // faint sky fill: boughs in shadow stay green, not black paper   // screen-door fade of boughs that come between the camera and the player

varying vec3 wpos;

void vertex() {
	float h = clamp(VERTEX.y / sway_height, 0.0, 1.5);
	vec3 org = MODEL_MATRIX[3].xyz;
	float ph = dot(org, vec3(0.37, 0.0, 0.53));
	float big = sin(TIME * world_wind.w + ph) * 0.7 + sin(TIME * world_wind.w * 0.43 + ph * 2.1) * 0.3;
	float flutter = sin(TIME * world_wind.w * 5.0 + dot(VERTEX, vec3(3.1, 1.7, 2.3))) * 0.08;
	float amp = world_wind.z * wind_mul;
	VERTEX.xz += world_wind.xy * (big * h * h * 0.35 + flutter * h) * amp;
	VERTEX.y -= abs(big) * h * h * 0.05 * amp;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float cd = length(VERTEX);
	if (cd < near_fade && hash12(floor(FRAGCOORD.xy)) > smoothstep(near_fade * 0.35, near_fade, cd)) discard;
	vec4 n = texture(noise_tex, wpos.xz * 0.21 + wpos.y * 0.07);
	vec4 n2 = texture(noise_tex, wpos.xz * 1.7 + wpos.y * 0.9);
	vec3 c = COLOR.rgb * tint.rgb * (0.7 + 0.6 * n.g) * (0.85 + 0.3 * n2.b);
	if (!FRONT_FACING) c *= 0.6;
	ALBEDO = c;
	ROUGHNESS = roughness_v;
	SPECULAR = 0.3;
	BACKLIGHT = c * backlight;
	NORMAL = bump_from_height(VERTEX, NORMAL, n2.b, 0.02);
	EMISSION = c * (emission_v + fill * vec3(0.55, 0.7, 0.75) * (FRONT_FACING ? 1.0 : 0.6));
}
