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
