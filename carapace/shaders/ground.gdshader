shader_type spatial;
uniform sampler2D g_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D g_mask : filter_linear_mipmap, repeat_enable;
uniform vec3 col_a : source_color = vec3(0.3, 0.2, 0.1);
uniform vec3 col_b : source_color = vec3(0.6, 0.5, 0.3);
uniform vec3 stain : source_color = vec3(0.12, 0.05, 0.03);
uniform float ring = 13.0;
uniform float tile = 0.0;   // hunt board: tile size, for bevelled edges and height shading
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = wp.xz; float r = length(u); vec3 fn = normalize(cross(dFdx(wp), dFdy(wp))); if (abs(fn.y) < 0.5) u = vec2(wp.x + wp.z, wp.y * 1.4); vec3 m = texture(g_mask, u * 0.11).rgb, m2 = texture(g_mask, u * 0.031 + 0.3).rgb;
	float k = clamp(m.r * 0.55 + m2.r * 0.6 - 0.1, 0.0, 1.0); vec3 a = mix(col_a, col_b, k) * (0.55 + m.g * 0.85);
	a = mix(a, col_a * 0.35, m.b * 0.6);
	float w = smoothstep(0.62, 0.86, m2.g + m.r * 0.18) * smoothstep(ring, 2.0, r); a = mix(a, stain, w * 0.75);
	float edge = smoothstep(ring - 0.6, ring + 0.6, r); a *= mix(1.0, 0.5, edge);
	float line = smoothstep(0.10, 0.04, abs(r - 5.0 + (m.r - 0.5) * 0.12)) * (0.4 + m.g); a = mix(a, col_b * 1.7, line * 0.55 * step(ring, 40.0));
	if (tile > 0.0) {
		float lv = clamp(wp.y / 1.1, 0.0, 1.0); a *= 0.72 + lv * 0.62; a = mix(a, a * vec3(1.12, 1.04, 0.82), lv);
		if (abs(fn.y) < 0.5) a *= 0.42;
		else { vec2 q = abs(fract(vec2(wp.x / tile, wp.z / tile) + vec2(0.5)) - 0.5) * 2.0; float ed = smoothstep(0.86, 0.95, max(q.x, q.y)); a = mix(a, a * 1.7 + 0.02, ed * (0.35 + 0.4 * lv)); }
	}
	ALBEDO = a; ROUGHNESS = mix(0.95, 0.45, w); SPECULAR = 0.3; NORMAL_MAP = texture(g_nrm, u * 0.16).rgb; NORMAL_MAP_DEPTH = 1.1;
}
