shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform sampler2DArray tex : source_color, repeat_enable, filter_linear_mipmap; // open ground, undergrowth, path. A = height
uniform sampler2DArray ntex : repeat_enable, filter_linear_mipmap; uniform bool fine = true; // the scans' own bumps, and in B how open each point is
uniform sampler2D noise : repeat_enable, filter_linear_mipmap; uniform sampler2D mask : repeat_disable, filter_linear, hint_default_black; // r path, g water, b clearing
uniform vec3 c0 : source_color; uniform vec3 c1 : source_color; uniform vec3 path : source_color; uniform vec3 water : source_color; uniform float ember = 0.0; uniform float size = 260.0; uniform float path_tile = 0.24;
#include "res://shaders/air.gdshaderinc"
varying vec3 w; varying vec3 lay_; // where the floor climbs the hill: r shade under a wall, 1 - g broken rock at its foot
void vertex() { lay_ = COLOR.rgb; w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float lum(vec3 c) { return dot(c, vec3(0.3, 0.55, 0.15)); }
void fragment() {
	float a = texture(noise, w.xz * 0.013).r; float b = texture(noise, w.xz * 0.09).r; vec3 m = texture(mask, w.xz / size + 0.5).rgb;
	vec4 t0 = texture(tex, vec3(w.xz * 0.21, 0.0)); vec4 t1 = texture(tex, vec3(w.zx * 0.17 + 0.3, 1.0)); vec4 t2 = texture(tex, vec3(w.xz * path_tile + b * 0.02, 2.0));
	// blend by height, so leaves lie in the hollows and stones stand proud of the mud
	float u = smoothstep(-0.12, 0.12, (a * 0.6 + b * 0.4 - 0.5) * 1.6 + (t1.a - t0.a) * 0.45); vec4 g = mix(t0, t1, u); vec3 c = g.rgb / 0.2 * mix(lum(c1) * 1.15, lum(c0) * 1.5, u);
	float p = smoothstep(-0.1, 0.1, (max(m.r, (1.0 - lay_.g) * 1.05) - 0.5) * 1.3 + (b - 0.5) * 0.7 + (t2.a - g.a) * 0.4); c = mix(c, t2.rgb / 0.2 * lum(path) * 1.05, p); float h = mix(g.a, t2.a, p);
	c *= 0.72 + 0.56 * a; c = mix(vec3(lum(c)), c, 0.72);
	float edge = m.g + (b - 0.5) * 0.3; float wt = smoothstep(0.47, 0.55, edge + (0.5 - h) * 0.12); float pd = puddle(m, a, b, t2.a); float damp = max(smoothstep(0.2, 0.5, edge), max(max(wet * 0.55, smoothstep(0.3, 1.0, 1.0 - lay_.b) * 0.7), smoothstep(0.0, 0.6, pd) * 0.9)); c *= mix(1.0, 0.45, damp);
	vec2 f1 = w.xz * 0.11 + fx_time * vec2(0.012, 0.007); vec2 f2 = w.zx * 0.17 - fx_time * vec2(0.009, 0.015); float r0 = texture(noise, f1).r + texture(noise, f2).r; vec2 rn = vec2(texture(noise, f1 + vec2(0.012, 0.0)).r + texture(noise, f2 + vec2(0.0, 0.012)).r, texture(noise, f1 + vec2(0.0, 0.012)).r + texture(noise, f2 + vec2(0.012, 0.0)).r) - r0;
	vec3 sx = dFdx(VERTEX); vec3 sy = dFdy(VERTEX); vec3 r1 = cross(sy, NORMAL); vec3 r2 = cross(NORMAL, sx); float det = dot(sx, r1); float hh = h * 0.09 * (1.0 - max(wt, pd)); vec3 gr = sign(det) * (dFdx(hh) * r1 + dFdy(hh) * r2);
	float open = 1.0;
	if (fine) { // u and v of the second layer are swapped, so its bumps are too
		vec3 n0 = texture(ntex, vec3(w.xz * 0.21, 0.0)).rgb; vec3 n1 = texture(ntex, vec3(w.zx * 0.17 + 0.3, 1.0)).rgb; vec3 n2 = texture(ntex, vec3(w.xz * path_tile + b * 0.02, 2.0)).rgb;
		vec2 q0 = n0.rg * 2.0 - 1.0; vec2 q1 = n1.rg * 2.0 - 1.0; vec2 q2 = n2.rg * 2.0 - 1.0; vec2 q = mix(mix(vec2(q0.x, -q0.y), vec2(-q1.y, q1.x), u), vec2(q2.x, -q2.y), p) * (1.0 - max(wt, pd));
		open = mix(mix(mix(n0.b, n1.b, u), n2.b, p), 1.0, max(wt, pd)); NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(q.x, 0.0, q.y, 0.0)).xyz * 1.15); gr = vec3(0.0); c *= mix(0.7, 1.08, open);
	}
	NORMAL = normalize(abs(det) * NORMAL - clamp(gr, -abs(det), abs(det)) - (VIEW_MATRIX * vec4(rn.x, 0.0, rn.y, 0.0)).xyz * wt * 2.5 * abs(det) + NORMAL * 1e-8);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0); float foam = smoothstep(0.45, 0.5, edge) * (1.0 - smoothstep(0.52, 0.62, edge)) * smoothstep(0.95, 1.1, r0);
	c = mix(c, water * (0.45 + r0 * 0.5) + foam * 0.12, wt); c = mix(c, water * (0.3 + r0 * 0.2) + c * 0.3, pd * 0.75); ALBEDO = c * lay_.r * cloud_shade(w.xz); ROUGHNESS = mix(mix(0.95, 0.42, damp), 0.08, max(wt, pd)); SPECULAR = mix(mix(0.1, 0.45, damp), 0.7, max(wt, pd)); vec3 dn = fwidth(NORMAL); ROUGHNESS = min(1.0, sqrt(ROUGHNESS * ROUGHNESS + min(dot(dn, dn) * 1.5, 0.5))); // no single bright pixels where the shore is steeper than a pixel is wide
	AO = open * lay_.r; AO_LIGHT_AFFECT = 0.15; EMISSION = ember * vec3(1.0, 0.25, 0.04) * smoothstep(0.47, 0.5, b) * (1.0 - smoothstep(0.5, 0.53, b)) * smoothstep(0.5, 0.62, a) * (1.0 - h) * 1.5 * (0.7 + 0.5 * sin(fx_time * 1.7 + a * 30.0)) * (1.0 - p) + max(wt, pd * 0.7) * (water * 0.12 + vec3(0.25, 0.32, 0.42) * fr * 0.5);
}
