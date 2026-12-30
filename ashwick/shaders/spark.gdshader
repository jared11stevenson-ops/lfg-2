shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// analytic particles: INSTANCE_CUSTOM=(birth, life, seed, speed); no CPU cost after spawn
global uniform float fx_time; varying float al; varying vec3 cc;
float r(float s) { return fract(sin(s * 91.17) * 43758.5); }
void vertex() {
	float t = fx_time - INSTANCE_CUSTOM.x; float l = INSTANCE_CUSTOM.y; float s = INSTANCE_CUSTOM.z; float v = INSTANCE_CUSTOM.w; float live = step(0.0, t) * step(t, l);
	float a = r(s) * 6.283; float e = r(s + 1.3) * 1.4 + 0.1; vec3 d = vec3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * v * (0.4 + r(s + 2.7));
	vec3 c = MODEL_MATRIX[3].xyz + d * t * (1.0 - 0.35 * t / l) - vec3(0.0, 7.0 * t * t * step(0.0, v), 0.0); c.y = max(c.y, 0.05); vec3 vel = normalize(d - vec3(0.0, 12.0 * t, 0.0) + 0.001);
	vec3 vv = (VIEW_MATRIX * vec4(vel, 0.0)).xyz; vec2 ax = normalize(vv.xy + 0.0001); vec2 q = ax * VERTEX.y * (0.16 + v * 0.022) * (1.0 - 0.5 * t / l) * smoothstep(-0.02, 0.09, t) + vec2(-ax.y, ax.x) * VERTEX.x * 0.024 * (0.6 + 0.4 * VERTEX.y);
	al = (1.0 - t / l) * live; vec4 vp = VIEW_MATRIX * vec4(c, 1.0); vp.xy += q * live * COLOR.a; POSITION = PROJECTION_MATRIX * vp; cc = COLOR.rgb;
}
void fragment() { float k = 1.0 - abs(UV.x - 0.5) * 2.0; float head = 1.0 - UV.y; ALBEDO = (cc * k * 1.7 + vec3(k * k * k) * head * al * 0.6) * al * (0.25 + 0.75 * head); ALPHA = 1.0; }
