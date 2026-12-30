// Shared surface detail. Vertex colour says what colour a thing is; the material number says what it is made of.
// Layers: 0 skin 1 cloth 2 leather 3 metal 4 fur 5 wood 6 blocks 7 slate 8 plaster 9 bark 10 rock 11 bone
uniform sampler2DArray detail : repeat_enable, filter_linear_mipmap;
#include "res://shaders/air.gdshaderinc"
global uniform vec3 player_pos;
const float TILE[12] = { 1.4, 1.3, 1.7, 1.5, 1.9, 0.55, 0.3, 0.34, 0.33, 0.55, 0.6, 1.6 };
const float DEEP[12] = { 0.012, 0.026, 0.018, 0.008, 0.018, 0.03, 0.07, 0.05, 0.02, 0.07, 0.06, 0.02 };
const float GAIN[12] = { 0.7, 0.62, 0.9, 0.6, 0.85, 1.25, 1.75, 1.5, 1.2, 1.4, 1.35, 0.8 };
vec3 surf(vec3 p, vec3 n, int id, int ori) { // box projection from the dominant axis, one sample. ori: 0 grain along y, 1 along x, 2 along z
	n = abs(n); vec2 q;
	if (n.y > n.x && n.y > n.z) q = ori == 1 ? p.zx : p.xz;
	else if (n.x > n.z) q = ori == 2 ? p.yz : p.zy;
	else q = ori == 1 ? p.yx : p.xy;
	return texture(detail, vec3(q * TILE[id] * vec2(1.0, -1.0), float(id))).rgb;
}
vec3 bump(vec3 view_pos, vec3 n, float h) { // surface tilt from screen-space height change, no tangents needed
	vec3 sx = dFdx(view_pos); vec3 sy = dFdy(view_pos); vec3 r1 = cross(sy, n); vec3 r2 = cross(n, sx); float det = dot(sx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2); vec3 o = abs(det) * n - clamp(g, -abs(det) * 1.2, abs(det) * 1.2); float l = dot(o, o); return l > 1e-20 ? o * inversesqrt(l) : n; // a sliver of a triangle has no slope to measure
}
bool hidden_by_hero(vec3 wp, vec3 cam, vec2 frag, float r0, float r1) { // dither away whatever stands between the camera and the hero
	vec3 d = player_pos + vec3(0.0, 1.0, 0.0) - cam; float t = dot(wp - cam, d) / dot(d, d); if (t > 0.97) return false;
	float a = smoothstep(r0, r1, length(wp - (cam + d * t)) + max(0.0, t - 0.75) * 9.0); vec3 q = wp * 5.0; float n = 0.5 + 0.22 * sin(q.x * 1.3 + sin(q.y * 1.7) * 1.4) + 0.18 * sin(q.z * 1.9 + q.y * 0.8 + sin(q.x * 2.3)) + 0.10 * sin((q.x + q.y + q.z) * 3.1); return a < clamp(n, 0.06, 0.94); // a torn edge fixed to the thing itself: nothing crawls, nothing stipples
}
vec3 sheen(vec3 n, vec3 v, mat4 inv_view, float rough) { // stand-in for a reflected sky: cold above, warm at the horizon
	vec3 r = normalize((inv_view * vec4(reflect(-v, n), 0.0)).xyz + vec3(0.0, 1e-5, 0.0)); float up = smoothstep(-0.15, 0.9, r.y); return mix(vec3(0.05, 0.045, 0.05), vec3(0.62, 0.72, 0.95), up * up) * (1.0 - rough) + vec3(0.8, 0.5, 0.25) * pow(clamp(1.0 - abs(r.y), 0.0, 1.0), 6.0) * 0.18;
}

// A sharp fold can leave the smoothed normal pointing away from a face we are looking at, which draws a black line down the cloth. Bring it back to the edge.
vec3 face_us(vec3 n, vec3 v) { n = normalize(n); return normalize(n + v * max(0.0, 0.12 - dot(n, v))); }
