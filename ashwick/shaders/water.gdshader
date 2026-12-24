shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Ray traced reflections for pools and puddles: the mirrored ray is walked through the scene until it meets something, then takes its colour.
#include "res://shaders/air.gdshaderinc"
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable; uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2DArray tex : source_color, repeat_enable, filter_linear_mipmap; uniform sampler2D noise : repeat_enable, filter_linear_mipmap; uniform sampler2D mask : repeat_disable, filter_linear, hint_default_black;
uniform vec3 sky : source_color = vec3(0.2, 0.25, 0.35); uniform float size = 260.0; uniform float path_tile = 0.24; uniform int steps = 14;
varying vec3 w; void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
void fragment() {
	vec3 m = texture(mask, w.xz / size + 0.5).rgb; if (max(m.r, max(m.g, m.b)) < 0.25) discard;
	float a = texture(noise, w.xz * 0.013).r; float b = texture(noise, w.xz * 0.09).r; float h = texture(tex, vec3(w.xz * path_tile + b * 0.02, 2.0)).a;
	float pool = smoothstep(0.5, 0.58, m.g + (b - 0.5) * 0.3); float pd = puddle(m, a, b, h); float k = max(pool, pd); if (k < 0.03) discard;
	vec2 f1 = w.xz * 0.11 + fx_time * vec2(0.012, 0.007); vec2 f2 = w.zx * 0.23 - fx_time * vec2(0.009, 0.015); vec2 rn = vec2(texture(noise, f1).r - texture(noise, f1 + vec2(0.02, 0.0)).r, texture(noise, f2).r - texture(noise, f2 + vec2(0.0, 0.02)).r) * mix(0.35, 0.9, pool);
	if (wet > 0.05) { vec2 c = floor(w.xz * 1.6); vec2 o = fract(w.xz * 1.6) - 0.5; float s = fract(sin(dot(c, vec2(12.99, 78.23))) * 43758.5); float t = fract(fx_time * 1.1 + s * 7.0); float q = length(o + (vec2(s, fract(s * 9.0)) - 0.5) * 0.4) * 2.0; rn += normalize(o + 0.001) * sin((q - t) * 26.0) * (1.0 - smoothstep(0.0, 0.16, abs(q - t))) * (1.0 - t) * 0.22 * wet; } // rain rings
	vec3 n = normalize((VIEW_MATRIX * vec4(rn.x, 1.0, rn.y, 0.0)).xyz); vec3 dir = reflect(-VIEW, n); vec3 p = VERTEX + n * 0.03; vec3 col = sky * (0.4 + 0.35 * a); float hit = 0.0; float j = ign(FRAGCOORD.xy); float st = 0.16;
	for (int i = 0; i < steps; i++) {
		p += dir * st * (0.6 + 0.8 * j); st *= 1.24; vec4 c = PROJECTION_MATRIX * vec4(p, 1.0); vec2 uv = c.xy / c.w * 0.5 + 0.5; if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) break;
		float d = max(texture(depth_tex, uv).r, 1e-6); float z = (INV_PROJECTION_MATRIX[2][2] * d + INV_PROJECTION_MATRIX[3][2]) / (INV_PROJECTION_MATRIX[2][3] * d + INV_PROJECTION_MATRIX[3][3]);
		if (z > p.z && z < p.z + st * 2.2 + 0.25) { vec2 e = smoothstep(vec2(0.0), vec2(0.08), uv) * smoothstep(vec2(1.0), vec2(0.92), uv); hit = e.x * e.y; col = mix(col, clamp(textureLod(screen_tex, uv, 0.0).rgb, vec3(0.0), vec3(2.0)), hit); break; }
	}
	float fr = 0.3 + 0.7 * pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0); ALBEDO = col; ALPHA = k * clamp(fr + hit * 0.45, 0.0, 0.85);
}
