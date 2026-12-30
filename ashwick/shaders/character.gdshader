shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
// Skinned heroes, elites, bosses. COLOR.rgb = painted colour * AO, 1-COLOR.a = glow. UV.xy + UV2.x = rest position, UV2.y = material.
#include "res://shaders/surface.gdshaderinc"
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform float ghost = 0.0;
instance uniform float dissolve = 0.0;
uniform vec3 rim : source_color = vec3(0.35, 0.45, 0.7);
uniform float rim_power = 3.6;
uniform float rim_str = 0.4;
uniform float glow = 2.2;
varying vec3 rp; varying vec2 wq; varying flat int id;
float h(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.7))) * 43758.5); }
void vertex() { rp = vec3(UV, UV2.x); wq = MODEL_MATRIX[3].xz; id = clamp(int(round(UV2.y)), 0, 11); }
void fragment() {
	float n = h(rp * 24.0); if (n < dissolve) discard;
	vec3 s = surf(rp, cross(dFdx(rp), dFdy(rp)), id, 0); float em = clamp(1.0 - COLOR.a, 0.0, 1.0); float metal = id == 3 ? 1.0 - em : 0.0;
	vec3 nn = em > 0.5 ? NORMAL : bump(VERTEX, NORMAL, s.g * DEEP[id]); float f = smoothstep(0.0, 0.16, dot(normalize(NORMAL), VIEW)) * pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), rim_power); NORMAL = nn;
	float k = 1.0 + (s.r - 0.5) * 2.0 * GAIN[id]; float mud = (1.0 - smoothstep(0.0, 0.55, rp.y + (s.r - 0.5) * 0.7)) * 0.38; // road dirt climbs the hems
	vec3 c = COLOR.rgb * 1.3 * mix(k, 1.0, em); c = mix(c, vec3(0.055, 0.045, 0.036) * k, mud * (1.0 - em));
	ALBEDO = c * mix(tint.rgb, vec3(1.0), em) * mix(1.0, cloud_shade(wq), 0.7) * (1.0 - 0.18 * wet * (1.0 - em)); ROUGHNESS = mix(mix(s.b, 0.4, metal * 0.3), 0.35, wet * 0.45); BACKLIGHT = id <= 1 ? c * vec3(0.38, 0.2, 0.15) : vec3(0.0); SPECULAR = id == 0 ? 0.35 : (id == 2 ? 0.4 : (metal > 0.5 ? 0.9 : 0.15));
	EMISSION = COLOR.rgb * em * glow + rim * f * rim_str + flash.rgb * flash.a * (0.05 + pow(1.0 - clamp(dot(nn, VIEW), 0.0, 1.0), 2.8) * 0.9) + metal * sheen(nn, VIEW, INV_VIEW_MATRIX, s.b) * (0.10 + COLOR.rgb * 1.5) * k * tint.rgb;
	EMISSION += (n < dissolve + 0.12 && dissolve > 0.0) ? vec3(1.6, 0.5, 0.1) : vec3(0.0);
	EMISSION = clamp(EMISSION, vec3(0.0), vec3(8.0));
	EMISSION += tint.rgb * (0.05 + f * 1.6) * ghost; // half here: solid, with the light catching its edge. Fuller ghosts wear ghost.gdshader
}
