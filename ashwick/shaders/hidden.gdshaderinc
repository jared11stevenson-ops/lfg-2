bool hidden_by_hero(vec3 wp, vec3 cam, vec2 frag, float r0, float r1) { // dither away whatever stands between the camera and the hero
	vec3 d = player_pos + vec3(0.0, 1.0, 0.0) - cam; float t = dot(wp - cam, d) / dot(d, d); if (t > 0.97) return false;
	float a = smoothstep(r0, r1, length(wp - (cam + d * t)) + max(0.0, t - 0.75) * 9.0); vec3 q = wp * 5.0; float n = 0.5 + 0.22 * sin(q.x * 1.3 + sin(q.y * 1.7) * 1.4) + 0.18 * sin(q.z * 1.9 + q.y * 0.8 + sin(q.x * 2.3)) + 0.10 * sin((q.x + q.y + q.z) * 3.1); return a < clamp(n, 0.06, 0.94); // a torn edge fixed to the thing itself: nothing crawls, nothing stipples
}
