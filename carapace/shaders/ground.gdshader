shader_type spatial;
uniform sampler2D g_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D g_mask : filter_linear_mipmap, repeat_enable;
uniform vec3 col_a : source_color = vec3(0.3, 0.2, 0.1);
uniform vec3 col_b : source_color = vec3(0.6, 0.5, 0.3);
uniform vec3 stain : source_color = vec3(0.12, 0.05, 0.03);
uniform float ring = 13.0;
uniform float kind = -1.0;   // arena floors: 0 moss and leaf litter, 1 wind-ribbed sand, 2 wet stone, 3 paving set in resin
uniform vec3 accent : source_color = vec3(0.5, 0.6, 0.2);
uniform vec3 seam : source_color = vec3(1.0, 0.6, 0.15);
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
	float rough = mix(0.95, 0.45, w); vec3 em = vec3(0.0); float met = 0.0;
	if (kind > -0.5 && tile == 0.0) {
		if (kind < 0.5) {   // moss creeps in from the wall, thin where bugs have fought
			float ms = smoothstep(0.42, 0.72, m2.r * 0.7 + m.g * 0.35 + smoothstep(4.0, 13.0, r) * 0.42 - 0.12); a = mix(a, accent * (0.22 + m.g * 0.62), ms * 0.78);
		} else if (kind < 1.5) {   // ripples, scuffed flat in the middle
			float wv = sin(u.x * 3.1 + u.y * 1.2 + m2.r * 7.0 + sin(u.y * 0.7) * 1.6); float keep = smoothstep(2.0, 8.0, r); a *= 1.0 + 0.20 * wv * keep; a = mix(a, col_b * 1.25, smoothstep(0.55, 1.0, wv) * 0.35 * keep);
		} else if (kind < 2.5) {   // puddles that hold the light, spores glowing at their edge
			float pd = smoothstep(0.50, 0.58, m2.g * 0.75 + m.r * 0.30); a = mix(a, a * 0.32, pd); rough = mix(rough, 0.08, pd); met = 0.25 * pd;
			float rimw = smoothstep(0.46, 0.53, m2.g * 0.75 + m.r * 0.30) * (1.0 - smoothstep(0.55, 0.62, m2.g * 0.75 + m.r * 0.30)); em = seam * rimw * 0.12 * smoothstep(3.0, 9.0, r);
		} else {   // ring-laid slabs with poured resin between them
			float band = floor(r / 2.1); float n = max(6.0, floor(5.2 * (band + 0.5))); float an = atan(u.y, u.x) / 6.2832 * n + mod(band, 2.0) * 0.5;
			vec2 q = vec2(abs(fract(an) - 0.5) * 2.0, abs(fract(r / 2.1) - 0.5) * 2.0); float wd = 0.036; float far = 1.0 - smoothstep(9.0, 26.0, length(VERTEX)); float s1 = smoothstep(1.0 - wd * n / max(r, 0.8) * 0.32 - 0.02, 1.0, q.x); float s2 = smoothstep(0.93, 0.985, q.y); float sm = max(s1, s2) * step(r, ring + 0.4);
			float id = fract(sin(band * 37.1 + floor(an) * 12.7) * 4375.5); a *= 0.80 + 0.42 * id; a = mix(a, seam * 0.45, sm); sm *= mix(0.35, 1.0, far); em = seam * sm * (0.08 + 0.34 * m.r * m2.r); rough = mix(0.62 - 0.22 * id, 0.18, sm);
		}
	}
	ALBEDO = a; ROUGHNESS = rough; METALLIC = met; EMISSION = em; SPECULAR = 0.3; NORMAL_MAP = texture(g_nrm, u * 0.16).rgb; NORMAL_MAP_DEPTH = 1.1;
}
