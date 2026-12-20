// shared helpers for world_* shaders (surface-gradient bump: no tangents/UVs needed)
vec3 bump_from_height(vec3 vtx, vec3 nrm, float h, float strength) {
	vec3 dpdx = dFdx(vtx);
	vec3 dpdy = dFdy(vtx);
	float dhx = dFdx(h);
	float dhy = dFdy(h);
	vec3 r1 = cross(dpdy, nrm);
	vec3 r2 = cross(nrm, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * nrm - grad * strength);
}
vec4 triplanar(sampler2D t, vec3 p, vec3 bw) {
	return texture(t, p.zy) * bw.x + texture(t, p.xz) * bw.y + texture(t, p.xy) * bw.z;
}
vec3 tri_weights(vec3 n) {
	vec3 b = pow(abs(n), vec3(4.0));
	return b / (b.x + b.y + b.z);
}
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// v0.8 Drowned Mill: below the flood line surfaces go dark and glossy; a pale scum line rides the waterline and a
// darker tide band marks the highest the water has been (flood = vec4(level, high mark, on, time-free)).
vec3 flood_wet(vec3 col, float wy, vec4 flood, float n, inout float rough) {
	if (flood.z < 0.5) return col;
	float under = 1.0 - smoothstep(flood.x - 0.03, flood.x + 0.03, wy + (n - 0.5) * 0.06);
	float mark = (1.0 - smoothstep(flood.y - 0.02, flood.y + 0.08, wy + (n - 0.5) * 0.12)) * (1.0 - under);
	float scum = (1.0 - smoothstep(0.0, 0.05, abs(wy - flood.x - 0.025 + (n - 0.5) * 0.04)));
	col *= mix(1.0, 0.5, under);
	col = mix(col, col * vec3(0.62, 0.68, 0.6), mark * 0.8);
	col = mix(col, vec3(0.34, 0.36, 0.3), scum * 0.55);
	rough = mix(rough, 0.1, max(under, mark * 0.5));
	return col;
}
