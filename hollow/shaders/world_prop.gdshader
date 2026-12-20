// Vertex-coloured Blender props: world-space grime detail, biome moss on top faces, wetness, wind, emission.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://shaders/world_common.gdshaderinc"

global uniform vec4 world_moss;
global uniform float world_wet;
global uniform vec4 world_flood;
global uniform vec4 world_wind;

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness_v = 0.88;
uniform float metallic_v = 0.0;
uniform float emission_v = 0.0;
uniform vec4 emission_col : source_color = vec4(1.0);
uniform float moss_mul = 1.0;
uniform float wind_mul = 0.0;
uniform float detail = 1.0;
uniform float detail_scale = 0.6;
uniform float bump = 0.6;
uniform float wet_gloss = 0.0;
uniform float pulse = 0.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	if (wind_mul > 0.0) {
		float h = max(VERTEX.y, 0.0);
		float ph = dot(MODEL_MATRIX[3].xyz, vec3(0.37, 0.0, 0.53));
		float s = sin(TIME * world_wind.w + ph + VERTEX.y * 0.25) * 0.65 + sin(TIME * world_wind.w * 2.7 + ph * 1.9 + VERTEX.x) * 0.35;
		VERTEX.xz += world_wind.xy * s * world_wind.z * wind_mul * h * h * 0.004;
	}
	if (pulse > 0.0) {
		VERTEX += NORMAL * sin(TIME * 2.2 + dot(MODEL_MATRIX[3].xyz, vec3(1.3, 0.0, 0.7)) + VERTEX.y * 3.0) * pulse;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 bw = tri_weights(wnrm);
	vec4 n = triplanar(noise_tex, wpos * detail_scale, bw);
	vec4 n2 = triplanar(noise_tex, wpos * detail_scale * 4.1, bw);
	vec3 base = COLOR.rgb * tint.rgb;
	float grime = mix(1.0, 0.62 + 0.55 * n.g + 0.25 * (n2.b - 0.5), detail);
	base *= grime;
	float up = smoothstep(0.3, 0.85, wnrm.y + (n.r - 0.5) * 0.7);
	float moss = clamp(up * world_moss.a * moss_mul * smoothstep(0.25, 0.65, n.g + 0.25 * n2.b), 0.0, 1.0);
	base = mix(base, world_moss.rgb * (0.65 + 0.7 * n2.b), moss);
	float wet = clamp(world_wet * (1.0 - up * 0.5) + wet_gloss, 0.0, 1.0);
	float rgh = mix(roughness_v, 0.18, wet * (1.0 - moss) * 0.8);
	base = flood_wet(base, wpos.y, world_flood, n.g, rgh);
	ALBEDO = base;
	ROUGHNESS = rgh;
	METALLIC = metallic_v;
	SPECULAR = 0.4 + wet * 0.3;
	float hgt = n2.g * 0.35 + n.g * 0.65 + moss * 0.5;
	NORMAL = bump_from_height(VERTEX, NORMAL, hgt, bump * 0.025);
	// torch/brazier rim so props keep a readable edge against the dark on a phone screen
	RIM = 0.35; RIM_TINT = 0.5;
	if (emission_v > 0.0) {
		EMISSION = COLOR.rgb * emission_col.rgb * emission_v * (0.85 + 0.15 * sin(TIME * 7.0 + wpos.x * 3.0));
	}
	if (pulse > 0.0) {
		EMISSION += vec3(0.5, 0.05, 0.04) * smoothstep(0.62, 0.8, n2.a) * (0.6 + 0.4 * sin(TIME * 2.2)) * 0.8;
	}
}
