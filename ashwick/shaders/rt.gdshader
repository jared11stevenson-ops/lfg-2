shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Ray traced shading. For every pixel, short rays are walked through the depth of the scene: a fan of them for the light corners lose, and one toward the sun for contact shadows.
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 sun = vec3(0.4, 0.8, 0.4); uniform int rays = 5; uniform int walk = 4; uniform int reach = 9; uniform float strength = 1.0; uniform vec3 shade : source_color = vec3(0.01, 0.012, 0.03);
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
vec3 at(vec2 uv, mat4 ip) { vec4 p = ip * vec4(uv * 2.0 - 1.0, max(texture(depth_tex, uv).r, 1e-6), 1.0); return p.xyz / p.w; }
float deep(vec2 uv, mat4 ip) { float d = max(texture(depth_tex, uv).r, 1e-6); return (ip[2][2] * d + ip[3][2]) / (ip[2][3] * d + ip[3][3]); } // distance only: a fraction of the work
vec2 spot(vec3 q, mat4 pm) { return vec2(pm[0][0] * q.x + pm[2][0] * q.z, pm[1][1] * q.y + pm[2][1] * q.z) / max(-q.z, 0.01) * 0.5 + 0.5; }
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
void fragment() {
	vec3 p = at(SCREEN_UV, INV_PROJECTION_MATRIX); if (-p.z > 46.0) discard;
	vec2 px = 1.0 / VIEWPORT_SIZE; vec3 r = at(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX) - p; vec3 l = p - at(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX); vec3 u = at(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX) - p; vec3 d = p - at(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	if (min(abs(r.z), abs(l.z)) > 0.35 && min(abs(u.z), abs(d.z)) > 0.35) discard; // a lone pixel seen through a fading branch
	vec3 dx = abs(r.z) < abs(l.z) ? r : l; vec3 dy = abs(u.z) < abs(d.z) ? u : d; vec3 n = cross(dx, dy); float nl = dot(n, n); if (nl < 1e-16) discard; n *= inversesqrt(nl); if (dot(n, p) > 0.0) n = -n;
	float j = ign(FRAGCOORD.xy); vec3 t = normalize(abs(n.y) < 0.9 ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0))); vec3 b = cross(n, t); vec3 o = p + n * 0.03; float occ = 0.0;
	for (int i = 0; i < rays; i++) {
		float a = (float(i) + j) * 2.39996; float e = sqrt((float(i) + 0.5) / float(rays)) * 0.92; vec3 dir = normalize((t * cos(a) + b * sin(a)) * e + n * sqrt(1.0 - e * e));
		for (int s = 1; s <= walk; s++) {
			float k = (float(s) - 0.5 * j) * (1.04 / float(walk)); k *= 0.5 + k * 0.6; vec3 q = o + dir * k; float z = deep(spot(q, PROJECTION_MATRIX), INV_PROJECTION_MATRIX);
			if (z > q.z + 0.02 && z < q.z + 0.55) { occ += 1.0 - k * 0.55; break; }
		}
	}
	occ = clamp(occ / float(rays), 0.0, 1.0);
	vec3 sd = normalize((VIEW_MATRIX * vec4(sun, 0.0)).xyz); float con = 0.0; float facing = dot(n, sd);
	if (facing > 0.05) for (int s = 1; s <= reach; s++) {
		float k = (float(s) - j) * (0.675 / float(reach)) + 0.05; vec3 q = o + sd * k; float z = deep(spot(q, PROJECTION_MATRIX), INV_PROJECTION_MATRIX);
		if (z > q.z + 0.015 && z < q.z + 0.2) { con = 1.0 - k * 1.1; break; }
	}
	float v = occ * 0.85 + con * 0.34; ivec2 g = ivec2(FRAGCOORD.xy) % 2; v -= clamp(dFdx(v) * (float(g.x) - 0.5) + dFdy(v) * (float(g.y) - 0.5), -0.3, 0.3); // share each answer across a 2x2 block
	ALBEDO = shade; ALPHA = clamp(v, 0.0, 0.66) * strength * (1.0 - smoothstep(32.0, 46.0, -p.z));
}
