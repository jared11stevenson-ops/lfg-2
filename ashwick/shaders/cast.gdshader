shader_type spatial;
render_mode specular_disabled;
// Baked characters. a.rgb = painted colour, a.a = 1 - glow. b = normal.xy, roughness, metal.
#include "res://shaders/surface.gdshaderinc"
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
instance uniform float ghost = 0.0;
instance uniform float dissolve = 0.0;
uniform sampler2D a_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D b_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
global uniform vec3 moon; // the colour that catches on the edge of everything alive
uniform float rim_str = 0.4;
uniform float glow = 2.6;
uniform float lift = 1.15;
varying vec2 wq; varying vec3 rp; varying vec3 tt; varying vec3 tb;
float h(vec3 p) { return fract(sin(dot(floor(p), vec3(12.99, 78.23, 37.7))) * 43758.5); }
void vertex() { wq = MODEL_MATRIX[3].xz; rp = VERTEX; tt = TANGENT; tb = BINORMAL; }
void fragment() {
	float n = h(rp * 24.0); if (n < dissolve) discard;
	vec4 a = texture(a_tex, UV); vec4 b = texture(b_tex, UV); float em = 1.0 - a.a;
	float raw = dot(normalize(NORMAL), VIEW); NORMAL = face_us(NORMAL, VIEW); vec2 q = (b.xy * 2.0 - 1.0) * smoothstep(0.5, 0.85, min(length(tt), length(tb))); NORMAL_MAP = vec3(q * 0.5 + 0.5, 0.5 + 0.5 * sqrt(max(0.0, 1.0 - dot(q, q)))); NORMAL_MAP_DEPTH = 1.25;
	vec3 bn = normalize(NORMAL); vec3 nn = normalize(TANGENT * q.x + BINORMAL * q.y + bn * sqrt(max(0.05, 1.0 - dot(q, q)))); float nv = clamp(dot(nn, VIEW), 0.0, 1.0);
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz); float sky = 0.35 + 0.65 * clamp(dot(nn, up) * 0.5 + 0.6, 0.0, 1.0); float f = smoothstep(0.08, 0.35, raw) * pow(1.0 - nv, 3.0) * sky;
	vec3 c = a.rgb * lift; c = mix(c, c * mix(vec3(1.0), tint.rgb, 1.0), 1.0 - em);
	ALBEDO = c * mix(1.0, cloud_shade(wq), 0.7) * (1.0 - 0.2 * wet * (1.0 - em)); METALLIC = 0.0; ROUGHNESS = clamp(b.z * (1.0 - 0.45 * wet), 0.08, 1.0);
	float skin = smoothstep(0.02, 0.2, a.r - a.g * 1.15) * (1.0 - b.a); BACKLIGHT = c * vec3(0.35, 0.12, 0.08) * skin;
	EMISSION = a.rgb * em * glow + moon * (f * rim_str * 0.6 + smoothstep(0.35, 0.95, dot(nn, normalize(vec3(-0.55, 0.62, -0.30)))) * pow(1.0 - nv, 2.4) * smoothstep(0.0, 0.3, raw) * 0.13) * mix(vec3(1.0), c * 2.5 + 0.35, 0.6) + flash.rgb * flash.a * (0.05 + pow(1.0 - clamp(dot(nn, VIEW), 0.0, 1.0), 2.8) * 0.9) + b.a * sheen(nn, VIEW, INV_VIEW_MATRIX, b.z) * (0.08 + c * 1.6);
	EMISSION += (n < dissolve + 0.12 && dissolve > 0.0) ? vec3(1.6, 0.5, 0.1) : vec3(0.0); EMISSION = clamp(EMISSION, vec3(0.0), vec3(8.0));
	EMISSION += tint.rgb * (0.05 + f * 1.6) * ghost; // half here: solid, with the light catching its edge. Fuller ghosts wear ghost.gdshader
}
void light() { // light wraps round a form and turns warm where it ends, the way paint does
	float d = dot(NORMAL, LIGHT); float w = clamp((d + 0.35) / 1.35, 0.0, 1.0); float t = smoothstep(0.0, 1.0, w); vec3 edge = mix(vec3(1.0, 0.55, 0.42), vec3(1.0), smoothstep(0.0, 0.45, w));
	DIFFUSE_LIGHT += min(LIGHT_COLOR * ATTENUATION, vec3(4.2)) * t * edge / PI + BACKLIGHT * min(LIGHT_COLOR * ATTENUATION, vec3(4.2)) * (1.0 - t) * 0.5 / PI;
	vec3 hv = normalize(LIGHT + VIEW); float r = max(0.3, ROUGHNESS); float p = 2.0 / (r * r * r * r) - 1.0; SPECULAR_LIGHT += min(LIGHT_COLOR * ATTENUATION, vec3(4.2)) * clamp(d, 0.0, 1.0) * pow(clamp(dot(NORMAL, hv), 0.0, 1.0), max(1.0, p)) * (p + 2.0) / 25.0 * 0.045;
}
