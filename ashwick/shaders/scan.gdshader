shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx, cull_disabled;
// Scanned props with their own photographed bumps. Kept apart from prop.gdshader on purpose: one more texture there and lamps start to drop out.
#include "res://shaders/air.gdshaderinc"
global uniform vec3 player_pos;
uniform sampler2D scan : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D scann : hint_normal, filter_linear_mipmap;
instance uniform vec4 tint : source_color = vec4(1.0);
uniform vec3 hue : source_color = vec3(1.0); uniform float dull = 0.0; uniform float occlude = 0.0; uniform float stump = 1.2; uniform float moss = 0.0;
#include "res://shaders/hidden.gdshaderinc"
varying vec3 wp; varying float up;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; up = normalize(mat3(MODEL_MATRIX) * NORMAL).y; }
void fragment() {
	if (occlude > 0.5 && wp.y > stump && (stump < 1.0 || distance(wp, player_pos) > 2.0) && hidden_by_hero(wp, CAMERA_POSITION_WORLD, FRAGCOORD.xy, 2.7, 3.7)) discard;
	vec3 c = texture(scan, UV).rgb * COLOR.rgb; float l = dot(c, vec3(0.33)); vec3 nn = NORMAL;
	vec2 q = texture(scann, UV).xy * 2.0 - 1.0; vec3 p1 = dFdx(VERTEX); vec3 p2 = dFdy(VERTEX); vec2 u1 = dFdx(UV); vec2 u2 = dFdy(UV); vec3 a2 = cross(p2, nn); vec3 a1 = cross(nn, p1); vec3 T = a2 * u1.x + a1 * u2.x; vec3 B = a2 * u1.y + a1 * u2.y; float mx = max(dot(T, T), dot(B, B));
	if (mx > 1e-12) nn = normalize(mat3(T * inversesqrt(mx), -B * inversesqrt(mx), nn) * vec3(q * 1.2, max(0.25, sqrt(max(0.0, 1.0 - dot(q, q))))));
	c = mix(c, vec3(0.16, 0.2, 0.09) * (0.3 + l * 2.2), moss * smoothstep(0.45, 0.8, up + l * 0.4)); c *= mix(0.62, 1.0, smoothstep(-0.05, 0.5, wp.y + (l - 0.2) * 0.4)); // earth and damp climb whatever stands in them
	c = mix(c, vec3(dot(c, vec3(0.4, 0.45, 0.15))), dull) * tint.rgb * hue; float soak = wet * smoothstep(0.1, 0.9, up); c *= 1.0 - 0.12 * soak;
	NORMAL = nn; ALBEDO = c * cloud_shade(wp.xz); ROUGHNESS = mix(0.86, 0.55, soak * 0.7); SPECULAR = mix(0.2, 0.35, soak);
}
